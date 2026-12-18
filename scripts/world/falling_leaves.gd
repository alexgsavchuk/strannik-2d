class_name FallingLeaves
extends Node2D
## Leaves now and then come off the trees on screen (GeneratedWorld puts them in the
## "trees" group) and drift slowly to the ground: swaying side to side, tumbling, pushed by
## the wind. One lands, lies a moment and fades. Each starts inside its tree's crown and
## draws just over that tree (so a far mesa's leaves stay behind nearer things). A pool.

@export var leaf_texture: Texture2D = preload("res://assets/effects/leaf.png")
## How many leaves a tree on screen drops a minute, on average, in still air; a gale makes
## that 1 + wind_rate_boost times as many.
@export var leaves_per_tree_minute: float = 3.0
@export var wind_rate_boost: float = 2.0
## The leaf's size (texture scale, times its tree's) and how much lighter or darker it is.
@export var leaf_scale: Vector2 = Vector2(0.8, 1.15)
@export var shade: Vector2 = Vector2(0.8, 1.0)
## Where in the tree's picture (0..1, from its top) a leaf starts: across its middle
## (crown_width of its width) and crown_depth down.
@export var crown_width: float = 0.55
@export var crown_depth: Vector2 = Vector2(0.12, 0.45)
## Falling: speed (px/s), side-to-side sway (px) and how fast it sways (turns a second),
## how far it tumbles (rad) and how far the wind (Wind.get_force, signed) pushes it (px/s).
@export var fall_speed: Vector2 = Vector2(26.0, 45.0)
@export var sway: Vector2 = Vector2(14.0, 34.0)
@export var sway_rate: Vector2 = Vector2(0.35, 0.7)
@export var tumble: float = 0.9
@export var wind_push: float = 70.0
## Landed: it lies this long (s), then fades over fade_time.
@export var lie_time: Vector2 = Vector2(1.5, 3.5)
@export var fade_time: float = 1.0
## Gone if it falls this far (px) below where it started without landing.
@export var max_fall: float = 1600.0
@export var max_leaves: int = 60
## Trees this far (px) off screen drop leaves too, so they drift into view.
@export var drop_margin: Vector2 = Vector2(700.0, 400.0)
## A tree coming within reach (or every tree, when the world starts) already has the
## leaves it would have dropped over the last prewarm_time s in the air (or lying).
@export var prewarm_time: float = 12.0

## The wind (its force pushes them, and makes more fall). Optional.
var wind: Wind
## Off: no new leaves (those falling finish).
var enabled: bool = true

var _leaves: Array[Dictionary] = []
var _next: int = 0
var _near: Dictionary = {}  # trees within reach last frame -> true
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	top_level = true
	for i: int in max_leaves:
		var sprite := Sprite2D.new()
		sprite.texture = leaf_texture
		sprite.visible = false
		sprite.z_as_relative = false
		add_child(sprite)
		_leaves.append({"sprite": sprite, "alive": false})


func _process(delta: float) -> void:
	if enabled:
		_drop_some(delta)
	else:
		_near.clear()  # (back on: the trees around are prewarmed)
	var force: float = wind.get_force() if wind != null else 0.0
	for leaf: Dictionary in _leaves:
		if leaf.alive:
			_move(leaf, delta, force)


## Each tree on screen has its own small chance this frame.
func _drop_some(delta: float) -> void:
	var force: float = wind.get_force() if wind != null else 0.0
	var chance: float = leaves_per_tree_minute / 60.0 * (1.0 + wind_rate_boost * absf(force)) * delta
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	view = view.grow_individual(drop_margin.x, drop_margin.y, drop_margin.x, drop_margin.y)
	var near: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"trees"):
		var tree := node as Sprite2D
		if tree == null or not tree.is_visible_in_tree() or not view.has_point(tree.global_position + Vector2(0.0, -150.0)):
			continue
		near[tree] = true
		if not _near.has(tree):
			_prewarm(tree, chance / delta, force)
		elif _rng.randf() < chance:
			_drop(tree)
	_near = near


## [param tree] just came within reach: the leaves it would have dropped over the last
## prewarm_time s ([param per_second] on average), each already that far along its fall.
func _prewarm(tree: Sprite2D, per_second: float, force: float) -> void:
	var expected: float = per_second * prewarm_time
	var count: int = floori(expected) + (1 if _rng.randf() < expected - floorf(expected) else 0)
	const STEP: float = 1.0 / 20.0
	for i: int in count:
		var leaf: Dictionary = _drop(tree)
		var age: float = _rng.randf() * prewarm_time
		while age > 0.0 and bool(leaf.alive):
			_move(leaf, STEP, force)
			age -= STEP


func _drop(tree: Sprite2D) -> Dictionary:
	var leaf: Dictionary = _leaves[_next]
	_next = (_next + 1) % _leaves.size()
	var rect: Rect2 = tree.get_rect()
	var local := Vector2(rect.get_center().x + rect.size.x * crown_width * _rng.randf_range(-0.5, 0.5),
		rect.position.y + rect.size.y * _rng.randf_range(crown_depth.x, crown_depth.y))
	var from: Vector2 = tree.to_global(local)
	var sprite: Sprite2D = leaf.sprite
	sprite.visible = true
	sprite.z_index = _draw_z(tree) + 1
	var size: float = _rng.randf_range(leaf_scale.x, leaf_scale.y) * absf(tree.global_scale.y)
	var tone: float = _rng.randf_range(shade.x, shade.y)
	sprite.modulate = Color(tone, tone, tone, 1.0)
	leaf.alive = true
	leaf.x = from.x
	leaf.y = from.y
	leaf.from_y = from.y
	leaf.size = size
	leaf.speed = _rng.randf_range(fall_speed.x, fall_speed.y)
	leaf.sway = _rng.randf_range(sway.x, sway.y)
	leaf.rate = _rng.randf_range(sway_rate.x, sway_rate.y) * TAU
	leaf.phase = _rng.randf() * TAU
	leaf.spin = _rng.randf() * TAU
	leaf.side = 1.0 if _rng.randf() < 0.5 else -1.0
	# The draw depth of what its tree stands on (a mesa's "stand_z"; 0 the ground): it lands
	# on surfaces at that depth or nearer.
	var tier: int = int(tree.get_meta(&"tree_tier", -1))
	leaf.depth = 0 if tier < 0 else (GeneratedWorld.NEAR_MESA_Z if tier == 0 else GeneratedWorld.FAR_MESA_Z)
	leaf.landed = -1.0  # s since it landed (< 0: still falling)
	leaf.lie = _rng.randf_range(lie_time.x, lie_time.y)
	_pose(leaf)
	return leaf


func _move(leaf: Dictionary, delta: float, force: float) -> void:
	var sprite: Sprite2D = leaf.sprite
	if float(leaf.landed) >= 0.0:
		leaf.landed = float(leaf.landed) + delta
		var fade: float = (float(leaf.landed) - float(leaf.lie)) / maxf(fade_time, 0.001)
		sprite.modulate.a = 1.0 - clampf(fade, 0.0, 1.0)
		if fade >= 1.0:
			leaf.alive = false
			sprite.visible = false
		return
	leaf.phase = float(leaf.phase) + float(leaf.rate) * delta
	# It sways most where its swing turns slowest (like a real leaf, it rocks and slips).
	var swing: float = sin(float(leaf.phase))
	var drop: float = float(leaf.speed) * (0.55 + 0.45 * absf(swing)) * delta
	var from := Vector2(float(leaf.x), float(leaf.y))
	var to: Vector2 = from + Vector2((cos(float(leaf.phase)) * float(leaf.sway) * float(leaf.rate) * 0.5 + force * wind_push) * delta, drop)
	var hit: Dictionary = _surface_on(from, to, int(leaf.depth))
	if not hit.is_empty() and (hit.normal as Vector2).y > -0.5:
		# Blown into a wall (a cliff's face): it stays this side and slides down.
		to.x = from.x
		hit = _surface_on(from, to, int(leaf.depth))
		if not hit.is_empty() and (hit.normal as Vector2).y > -0.5:
			hit = {}
	if not hit.is_empty():
		leaf.x = (hit.position as Vector2).x
		leaf.y = (hit.position as Vector2).y + 1.0
		leaf.landed = 0.0
		sprite.z_index = _surface_z(hit.collider)  # lying on top of what it landed on
		_pose(leaf, true)
		return
	leaf.x = to.x
	leaf.y = to.y
	if float(leaf.y) > float(leaf.from_y) + max_fall:
		leaf.alive = false
		sprite.visible = false
		return
	_pose(leaf)


## The first surface (ground, crate or mesa top: GroundProbe.GROUND_MASK) on the way from
## [param from] to [param to], at draw depth [param depth] or nearer (a leaf passing in
## front of a mesa doesn't land on it); empty if none.
func _surface_on(from: Vector2, to: Vector2, depth: int) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude: Array[RID] = []
	for attempt: int in 4:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, GroundProbe.GROUND_MASK, exclude))
		if hit.is_empty():
			return {}
		var other: Object = hit.collider
		if other is CollisionObject2D and int(other.get_meta(&"stand_z", 0)) < depth:
			exclude.append((other as CollisionObject2D).get_rid())  # behind the leaf
			continue
		return hit
	return {}


## The draw depth for a leaf lying on [param surface] (a ground, mesa or crate body): just
## over that surface's tiles (a mesa's "stand_z"; the ground's GeneratedWorld.GROUND_Z),
## so a leaf from a farther tree shows on a nearer mesa top, and one from a mesa tree on
## the ground in front of it.
static func _surface_z(surface: Object) -> int:
	var stand_z: int = int(surface.get_meta(&"stand_z", 0)) if surface != null else 0
	return (GeneratedWorld.GROUND_Z if stand_z == 0 else stand_z) + 1


func _pose(leaf: Dictionary, flat: bool = false) -> void:
	var sprite: Sprite2D = leaf.sprite
	sprite.global_position = Vector2(float(leaf.x), float(leaf.y))
	var swing: float = sin(float(leaf.phase))
	var size: float = float(leaf.size)
	if flat:
		# Lying on the ground: flattened, turned near level.
		sprite.rotation = float(leaf.side) * 0.25
		sprite.scale = Vector2(size * float(leaf.side), size * 0.55)
		sprite.position.y -= 2.0 * size
		return
	sprite.rotation = float(leaf.spin) + swing * tumble * float(leaf.side)
	# Tumbling: it turns its face away and back (its width narrowing and flipping).
	sprite.scale = Vector2(size * cos(float(leaf.phase) * 1.3 + float(leaf.spin)), size)


static func _draw_z(item: CanvasItem) -> int:
	var z: int = 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z
