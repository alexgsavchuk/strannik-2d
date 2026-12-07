class_name GroundDebris
extends Node2D
## Little bits of earth kicked up where a body lands on or hits the ground (landings,
## knockback and ragdoll impacts, stomps; see DustPuffs, which passes its floor events on).
## Each bit flies up and out, spinning, falls back to the ground it came from, bounces
## once, lies a moment and fades. A pool of [member max_count] sprites, made up front; when
## all are in use the oldest is reused.

## Dirt bits (the blood gibs, recoloured to the ground's dirt: assets/effects/dirt/).
@export var textures: Array[Texture2D] = []
@export var max_count: int = 90
## Bits per throw (min at strength 0, max at 1), before the caller's amount.
@export var count: Vector2 = Vector2(2.0, 7.0)
## Size (scale of the 24 px sprites, min/max).
@export var size: Vector2 = Vector2(0.55, 1.0)
## Launch: speed off the surface and sideways (px/s, min/max, scaled 50–100% by strength).
@export var up_speed: Vector2 = Vector2(140.0, 420.0)
@export var side_speed: float = 200.0
@export var spin: float = 14.0
@export var gravity: float = 1800.0
## Share of the landing speed it bounces back up with (once).
@export_range(0.0, 1.0) var bounce: float = 0.3
## Seconds it lies before fading (min/max), and the fade.
@export var rest_time: Vector2 = Vector2(0.25, 0.7)
@export var fade_time: float = 0.35
## Drawn in front of the body (this far up its draw z) or behind it, half each.
@export var z_front: int = 176
@export var z_behind: int = 4

var _items: Array[Dictionary] = []  # {sprite, velocity, spin, ground_y, bounced, resting, rest_left, fade}
var _free: Array[Sprite2D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in max_count:
		var sprite := Sprite2D.new()
		sprite.visible = false
		add_child(sprite)
		_free.append(sprite)


## Kicks up bits at [param at] (world) off a surface with [param normal], [param strength]
## 0..1, around a body drawn at [param draw_z]; [param amount] scales how many (a
## fraction rounds at random: 0.4 is one bit 40% of the time) and [param speed_scale] how
## hard they fly (footsteps: a little scuff).
func throw(at: Vector2, normal: Vector2, strength: float, draw_z: int, amount: float = 1.0,
		speed_scale: float = 1.0) -> void:
	if textures.is_empty():
		return
	var s: float = clampf(strength, 0.0, 1.0)
	var n: Vector2 = normal.normalized() if normal.length() > 0.01 else Vector2.UP
	var floor_like: bool = n.y < -0.6
	var ground_y: float = at.y
	if not floor_like:
		var hit: Dictionary = GroundProbe.below(get_world_2d().direct_space_state, at, 600.0)
		ground_y = (hit.position as Vector2).y if not hit.is_empty() else at.y + 200.0
	var wanted: float = lerpf(count.x, count.y, s) * maxf(amount, 0.0)
	var total: int = floori(wanted) + (1 if _rng.randf() < wanted - floorf(wanted) else 0)
	for i: int in total:
		var sprite: Sprite2D = _take()
		sprite.texture = textures[_rng.randi() % textures.size()]
		sprite.global_position = at + Vector2(_rng.randf_range(-8.0, 8.0), -2.0)
		sprite.rotation = _rng.randf() * TAU
		sprite.scale = Vector2.ONE * _rng.randf_range(size.x, size.y)
		sprite.modulate = Color.WHITE
		sprite.z_index = draw_z + (z_front if _rng.randf() < 0.5 else z_behind)
		sprite.visible = true
		var push: float = _rng.randf_range(up_speed.x, up_speed.y) * lerpf(0.5, 1.0, s) * speed_scale
		var velocity: Vector2 = n * push + Vector2(-n.y, n.x) * _rng.randf_range(-side_speed, side_speed) * lerpf(0.5, 1.0, s) * speed_scale
		if floor_like:
			velocity.y = minf(velocity.y, -60.0 * speed_scale)
		_items.append({"sprite": sprite, "velocity": velocity, "spin": _rng.randf_range(-spin, spin),
			"ground_y": ground_y + _rng.randf_range(0.0, 3.0), "bounced": false, "resting": false,
			"rest_left": _rng.randf_range(rest_time.x, rest_time.y), "fade": 0.0})


func clear() -> void:
	for item: Dictionary in _items:
		(item.sprite as Sprite2D).visible = false
		_free.append(item.sprite)
	_items.clear()


func _take() -> Sprite2D:
	if not _free.is_empty():
		return _free.pop_back()
	var oldest: Dictionary = _items.pop_front()
	return oldest.sprite


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	var done: Array[Dictionary] = []
	for item: Dictionary in _items:
		var sprite: Sprite2D = item.sprite
		if not item.resting:
			var velocity: Vector2 = item.velocity
			velocity.y += gravity * delta
			var at: Vector2 = sprite.global_position + velocity * delta
			sprite.rotation += float(item.spin) * delta
			if at.y >= float(item.ground_y) and velocity.y > 0.0:
				at.y = float(item.ground_y)
				if not item.bounced and velocity.y > 150.0:
					item.bounced = true
					velocity = Vector2(velocity.x * 0.45, -velocity.y * bounce)
					item.spin = float(item.spin) * 0.5
				else:
					item.resting = true
					velocity = Vector2.ZERO
			item.velocity = velocity
			sprite.global_position = at
		else:
			item.rest_left = float(item.rest_left) - delta
			if float(item.rest_left) <= 0.0:
				item.fade = float(item.fade) + delta / maxf(fade_time, 0.01)
				sprite.modulate.a = 1.0 - float(item.fade)
				if float(item.fade) >= 1.0:
					done.append(item)
	for item: Dictionary in done:
		_items.erase(item)
		(item.sprite as Sprite2D).visible = false
		_free.append(item.sprite)
