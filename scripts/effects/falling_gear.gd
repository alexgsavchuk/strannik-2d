class_name FallingGear
extends Node2D
## What a dying NPC held (sword, shield): let go of, it flies off, falls, bounces on the
## ground (a puff of dust and a thud each time it lands hard), comes to rest and fades out
## soon after. A pool of [member max_count] sprites, made up front; when all are in use the
## oldest is reused. Drawn at the depth it was held at.

## Dust and thuds on landing (optional).
@export var dust: DustPuffs
@export var sounds: FootstepAudio
@export var max_count: int = 12
@export var gravity: float = 2200.0
## Share of the landing speed it bounces back up with, and of its sideways speed and spin
## it keeps per bounce.
@export_range(0.0, 1.0) var bounce: float = 0.38
@export_range(0.0, 1.0) var bounce_keep: float = 0.55
## Landing slower than this (px/s) it stops.
@export var rest_speed: float = 110.0
## Gap (px) kept between its lowest point and the ground (it lies on it, not in it).
@export var lie_height: float = 1.0
## How fast (1/s) a resting item tips over to lie flat (its long side down).
@export var tip_rate: float = 9.0
## It starts fading fade_delay s after its first bounce (or life s after the drop, if it
## never lands), over fade_time s.
@export var fade_delay: float = 0.05
@export var life: float = 1.2
@export var fade_time: float = 0.3
## A landing this hard (px/s) or harder is a full-strength puff and thud.
@export var full_impact_speed: float = 900.0
@export var impact_volume_db: float = -6.0

var _items: Array[Dictionary] = []  # {sprite, velocity, spin, age, resting, ground_y}
var _free: Array[Sprite2D] = []


func _ready() -> void:
	for i: int in max_count:
		var sprite := Sprite2D.new()
		sprite.visible = false
		add_child(sprite)
		_free.append(sprite)


## Lets go of an item: [param texture] at [param xform] (global, as it was held), drawn at
## [param draw_z], thrown with [param velocity] (px/s) and [param spin] (rad/s).
func drop(texture: Texture2D, xform: Transform2D, draw_z: int, velocity: Vector2, spin: float) -> void:
	var sprite: Sprite2D
	if not _free.is_empty():
		sprite = _free.pop_back()
	else:
		var oldest: Dictionary = _items.pop_front()
		sprite = oldest.sprite
	sprite.texture = texture
	sprite.global_transform = xform
	sprite.z_index = draw_z
	sprite.modulate = Color.WHITE
	sprite.visible = true
	_items.append({"sprite": sprite, "velocity": velocity, "spin": spin, "age": 0.0, "resting": false,
		"ground_y": INF, "fade_at": life})


func _physics_process(delta: float) -> void:
	if _items.is_empty():
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var done: Array[Dictionary] = []
	for item: Dictionary in _items:
		var sprite: Sprite2D = item.sprite
		item.age = float(item.age) + delta
		if not item.resting:
			_fall(item, sprite, space, delta)
		else:
			_tip_over(item, sprite, delta)
		var fade: float = (float(item.age) - float(item.fade_at)) / maxf(fade_time, 0.01)
		if fade >= 1.0:
			done.append(item)
		elif fade > 0.0:
			sprite.modulate.a = 1.0 - fade
	for item: Dictionary in done:
		_items.erase(item)
		var sprite: Sprite2D = item.sprite
		sprite.visible = false
		_free.append(sprite)


func _fall(item: Dictionary, sprite: Sprite2D, space: PhysicsDirectSpaceState2D, delta: float) -> void:
	var velocity: Vector2 = item.velocity
	velocity.y += gravity * delta
	var from: Vector2 = sprite.global_position
	var to: Vector2 = from + velocity * delta
	# Walls: it glances off them.
	if absf(velocity.x) > 1.0:
		var wall := PhysicsRayQueryParameters2D.create(from, Vector2(to.x + signf(velocity.x) * 6.0, from.y),
			GroundProbe.GROUND_MASK)
		var wall_hit: Dictionary = space.intersect_ray(wall)
		if not wall_hit.is_empty() and absf((wall_hit.normal as Vector2).x) > 0.5:
			velocity.x = -velocity.x * bounce_keep
			to.x = from.x
	var ground: Dictionary = GroundProbe.below(space, from + Vector2(0.0, -24.0), 4000.0)
	if not ground.is_empty():
		item.ground_y = (ground.position as Vector2).y
		var floor_y: float = float(item.ground_y) - lie_height - _half_height(sprite)
		if to.y >= floor_y and velocity.y > 0.0:
			to.y = floor_y
			var impact: float = velocity.y
			item.fade_at = minf(float(item.fade_at), float(item.age) + fade_delay)
			_landed(Vector2(to.x, (ground.position as Vector2).y), impact, int(ground.stand_z), sprite.z_index)
			if impact > rest_speed:
				velocity = Vector2(velocity.x * bounce_keep, -impact * bounce)
				item.spin = -float(item.spin) * bounce_keep
			else:
				velocity = Vector2.ZERO
				item.spin = 0.0
				item.resting = true
	item.velocity = velocity
	sprite.global_position = to
	sprite.rotation += float(item.spin) * delta


## A resting item tips over until its long side lies on the ground.
func _tip_over(item: Dictionary, sprite: Sprite2D, delta: float) -> void:
	if sprite.texture == null or is_inf(float(item.ground_y)):
		return
	var size: Vector2 = sprite.texture.get_size()
	var flat: float = 0.0 if size.x >= size.y else PI * 0.5
	var goal: float = flat + roundf((sprite.rotation - flat) / PI) * PI
	sprite.rotation = lerp_angle(sprite.rotation, goal, 1.0 - exp(-tip_rate * delta))
	sprite.global_position.y = float(item.ground_y) - lie_height - _half_height(sprite)


## Half its height on screen as it is turned now (px).
func _half_height(sprite: Sprite2D) -> float:
	if sprite.texture == null:
		return 0.0
	var half: Vector2 = sprite.texture.get_size() * 0.5
	var xform: Transform2D = sprite.global_transform
	return absf(xform.x.y) * half.x + absf(xform.y.y) * half.y


func _landed(at: Vector2, speed: float, _stand_z: int, draw_z: int) -> void:
	if speed < rest_speed:
		return
	var strength: float = clampf(speed / full_impact_speed, 0.15, 1.0)
	if dust != null:
		dust.puff_impact(at, Vector2.UP, strength * 0.7, draw_z)
	if sounds != null:
		sounds.play_impact(at, strength, impact_volume_db)
