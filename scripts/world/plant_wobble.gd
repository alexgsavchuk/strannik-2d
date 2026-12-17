class_name PlantWobble
extends Node
## Makes bushes wobble when a character moves through them (the player and awake NPCs, the
## "npcs" group) and when the player's sword sweeps through them: each bush is a damped
## spring shown as a skew around its base (on top of the wind sway). Running in hits
## harder than walking, a fast blade harder than a slow one. Only bushes near the player
## are handled (the endless world has many).

@export var world: GeneratedWorld
## Further worlds (segments of the endless world) whose bushes wobble too; see [method add_world].
var _worlds: Array[GeneratedWorld] = []
## The character pushing through (needs a velocity, like CharacterBody2D).
@export var body: CharacterBody2D
## Horizontal reach (share of a bush's drawn width) and height (px) within which the body
## touches it.
@export_range(0.1, 1.0) var touch_width: float = 0.38
@export var touch_height: float = 60.0
## How hard moving through pushes (rad/s per px/s of speed) on entry, and while inside.
@export var entry_kick: float = 0.016
@export var push: float = 0.025
## Spring stiffness (1/s²), damping ratio, and the largest lean (rad).
@export var stiffness: float = 140.0
@export_range(0.05, 1.0) var damping: float = 0.22
@export var max_lean: float = 0.45
## Push (rad/s per px/s of blade tip speed) when the sword sweeps through a bush, and the
## most one tick of it can add (rad/s).
@export var blade_push: float = 0.0035
@export var blade_max_kick: float = 3.0
## A bullet passing through a bush kicks it along the shot (rad/s, random in this range).
@export var bullet_kick: Vector2 = Vector2(0.9, 1.6)
## Bushes farther than this (px along x) from the player are left alone.
@export var active_distance: float = 2400.0

var _bushes: Array[Sprite2D] = []
var _lean: PackedFloat32Array
var _lean_speed: PackedFloat32Array
var _inside: PackedByteArray


func _ready() -> void:
	if world != null:
		add_world(world)
	var combat: PlayerCombat = body.get_node_or_null(^"Combat") as PlayerCombat if body != null else null
	if combat != null:
		combat.blade_swept.connect(_on_blade_swept)


## Makes [param other]'s bushes wobble too (now and whenever it is rebuilt).
func add_world(other: GeneratedWorld) -> void:
	if _worlds.has(other):
		return
	_worlds.append(other)
	other.generated.connect(func(_layout: WorldLayout) -> void: _collect.call_deferred())
	other.tree_exited.connect(func() -> void:
		_worlds.erase(other)
		_collect.call_deferred())
	_collect.call_deferred()


## Stops wobbling [param other]'s bushes now (it is about to be freed bit by bit).
func remove_world(other: GeneratedWorld) -> void:
	_worlds.erase(other)
	_collect()


func _collect() -> void:
	_bushes.clear()
	for each: GeneratedWorld in _worlds:
		if is_instance_valid(each) and each.is_inside_tree():
			_bushes.append_array(each.get_bushes())
	_lean = PackedFloat32Array(); _lean.resize(_bushes.size())
	_lean_speed = PackedFloat32Array(); _lean_speed.resize(_bushes.size())
	_inside = PackedByteArray(); _inside.resize(_bushes.size())


func _physics_process(delta: float) -> void:
	if body == null:
		return
	var center: float = body.global_position.x
	# Who can push: the player and the awake NPCs near him.
	var pushers: Array[CharacterBody2D] = [body]
	for node: Node in get_tree().get_nodes_in_group(&"npcs"):
		var npc: CharacterBody2D = node as CharacterBody2D
		if npc != null and npc.process_mode != Node.PROCESS_MODE_DISABLED 				and absf(npc.global_position.x - center) < active_distance:
			pushers.append(npc)
	var damp: float = 2.0 * damping * sqrt(stiffness)
	for i: int in _bushes.size():
		# Checked untyped first: a freed bush can't be assigned to a Sprite2D variable.
		var entry: Variant = _bushes[i]
		if not is_instance_valid(entry):
			continue
		var bush: Sprite2D = entry
		var at: Vector2 = bush.global_position
		if absf(at.x - center) > active_distance and _lean[i] == 0.0:
			continue
		var half: float = bush.texture.get_width() * bush.global_scale.x * touch_width
		var touching: bool = false
		var speed: float = 0.0
		for pusher: CharacterBody2D in pushers:
			var feet: Vector2 = pusher.global_position
			if absf(feet.x - at.x) < half and absf(feet.y - at.y) < touch_height:
				touching = true
				if absf(pusher.velocity.x) > absf(speed):
					speed = pusher.velocity.x
		if touching and absf(speed) > 20.0:
			# Positive skew leans the top right: pushed along with the motion.
			if _inside[i] == 0:
				_lean_speed[i] += speed * entry_kick
			_lean_speed[i] += speed * push * delta
		_inside[i] = 1 if touching else 0
		if _lean[i] == 0.0 and _lean_speed[i] == 0.0:
			continue
		_lean_speed[i] += (-stiffness * _lean[i] - damp * _lean_speed[i]) * delta
		_lean[i] = clampf(_lean[i] + _lean_speed[i] * delta, -max_lean, max_lean)
		if absf(_lean[i]) < 0.001 and absf(_lean_speed[i]) < 0.01:
			_lean[i] = 0.0
			_lean_speed[i] = 0.0
		bush.skew = _lean[i]


## A jolt through the ground at [param at] (a stomp): bushes within [param radius] px
## sideways and [param height] px up or down get a kick of [param kick] rad/s (less the
## farther they are), leaning away from it.
func shake(at: Vector2, radius: float, height: float, kick: float) -> void:
	for i: int in _bushes.size():
		var entry: Variant = _bushes[i]
		if not is_instance_valid(entry):
			continue
		var bush: Sprite2D = entry
		var offset: Vector2 = bush.global_position - at
		if absf(offset.x) > radius or absf(offset.y) > height:
			continue
		var near: float = 1.0 - absf(offset.x) / maxf(radius, 1.0)
		var side: float = signf(offset.x) if absf(offset.x) > 8.0 else (1.0 if randf() < 0.5 else -1.0)
		_lean_speed[i] += side * kick * near * randf_range(0.8, 1.2)


## A bullet flew from [param from] to [param to] (global): every ground bush whose box
## (as the sword's) it crosses gets a kick along the shot (bullet_kick). Returns the middle
## of each passage through a bush (where dust comes out).
func shot_through(from: Vector2, to: Vector2) -> Array[Vector2]:
	var passages: Array[Vector2] = []
	var side: float = signf(to.x - from.x)
	var low: float = minf(from.x, to.x)
	var high: float = maxf(from.x, to.x)
	for i: int in _bushes.size():
		var entry: Variant = _bushes[i]
		if not is_instance_valid(entry):
			continue
		var bush: Sprite2D = entry
		# Only bushes at the play depth: a mesa's are far behind the shot.
		if bush.get_parent().name != &"GroundBushes":
			continue
		var at: Vector2 = bush.global_position
		var size: Vector2 = bush.texture.get_size() * bush.global_scale.abs()
		if at.x + size.x * 0.4 < low or at.x - size.x * 0.4 > high:
			continue
		var box := Rect2(at.x - size.x * 0.4, at.y - size.y * 0.9, size.x * 0.8, size.y * 0.9)
		var span: Vector2 = _clip_segment(from, to, box)
		if span.x > span.y:
			continue
		passages.append(from.lerp(to, (span.x + span.y) * 0.5))
		_lean_speed[i] += side * randf_range(bullet_kick.x, bullet_kick.y)
	return passages


## The part of the segment [param from]–[param to] inside [param box], as (enter, exit)
## shares along it; enter > exit if it misses.
static func _clip_segment(from: Vector2, to: Vector2, box: Rect2) -> Vector2:
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = to - from
	for axis: int in 2:
		var start: float = from[axis]
		var step: float = d[axis]
		var lo: float = box.position[axis]
		var hi: float = box.end[axis]
		if absf(step) < 0.0001:
			if start < lo or start > hi:
				return Vector2(1.0, 0.0)
			continue
		var a: float = (lo - start) / step
		var b: float = (hi - start) / step
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	return Vector2(t0, t1)


## The sword swept from its last tick to [param grip]–[param tip]: bushes it passes
## through get a push along the tip's motion.
func _on_blade_swept(grip: Vector2, tip: Vector2, tip_motion: Vector2) -> void:
	var dt: float = get_physics_process_delta_time()
	var tip_speed: float = tip_motion.x / maxf(dt, 0.0001)
	var samples: Array[Vector2] = [grip, grip.lerp(tip, 0.5), tip, tip - tip_motion * 0.5]
	for i: int in _bushes.size():
		var entry: Variant = _bushes[i]
		if not is_instance_valid(entry):
			continue
		var bush: Sprite2D = entry
		var at: Vector2 = bush.global_position
		if absf(at.x - grip.x) > 400.0:
			continue
		var size: Vector2 = bush.texture.get_size() * bush.global_scale.abs()
		var box := Rect2(at.x - size.x * 0.4, at.y - size.y * 0.9, size.x * 0.8, size.y * 0.9)
		for point: Vector2 in samples:
			if box.has_point(point):
				_lean_speed[i] += clampf(tip_speed * blade_push, -blade_max_kick, blade_max_kick)
				break
