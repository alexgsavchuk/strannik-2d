class_name Pickup
extends Node2D
## One pickup lying in the world: a spinning sprite with a faint glow, a white shimmer
## and twinkling sparks at random moments, hopping now and then. Pooled and driven by
## [PickupManager] (it calls [method tick]); builds its own child nodes.
##
## The node sits where the pickup rests; the visuals rise above it while it hops.
## Whenever it comes to rest, the manager checks the ground under it
## ([member needs_ground_check]); if there is none, [method drop_to] makes it fall.

var definition: PickupDefinition
var active: bool = false
## Set when it comes to rest: the manager should check there is ground under it.
var needs_ground_check: bool = false
## Speed (px/s) of its last landing from a hop, for the manager to play a sound; the
## manager resets it to 0.
var landed_speed: float = 0.0

var _rng := RandomNumberGenerator.new()
var _body: Node2D  # Everything that hops.
var _sprite: AnimatedSprite2D
var _glow: Sprite2D
var _band: Sprite2D
var _twinkle: Sprite2D
var _light: PointLight2D
var _time: float = 0.0
var _glow_phase: float = 0.0
var _height: float = 0.0
var _rise_speed: float = 0.0
var _squash: float = 0.0
var _next_bounce: float = 0.0
var _next_shimmer: float = 0.0
## False while a popped coin is still in its first flight (see [method pop]).
var collectable: bool = true
var _drift: float = 0.0  # sideways speed (px/s) while in the air after a pop
var _drift_limits: Vector2 = Vector2(-INF, INF)  # global x it stays within while drifting
var _grow_age: float = INF  # time since a pop started growing it in
var _popped: bool = false  # bouncing livelier after a pop
var _shimmer_age: float = INF
var _next_spark: float = 0.0
var _spark_age: float = INF
var _spark_peak: float = 0.5

static var _frames_cache: Dictionary = {}  # PickupDefinition -> SpriteFrames
static var _glow_texture: Texture2D
static var _band_texture: Texture2D
static var _gaussian_texture: Texture2D


func _init() -> void:
	_body = Node2D.new()
	add_child(_body)
	_glow = Sprite2D.new()
	# Normal blending, so the glow reads as gold on a bright sky too (additive turns white).
	_glow.texture = _shared_glow_texture()
	_body.add_child(_glow)
	_sprite = AnimatedSprite2D.new()
	_body.add_child(_sprite)
	# The shimmer band is clipped to the sprite's shape while it sweeps.
	_band = Sprite2D.new()
	_band.texture = _shared_band_texture()
	_band.rotation = deg_to_rad(28.0)
	_band.visible = false
	_sprite.add_child(_band)
	_twinkle = Sprite2D.new()
	_twinkle.visible = false
	_body.add_child(_twinkle)
	_light = PointLight2D.new()
	_light.texture = gaussian_texture()
	_body.add_child(_light)
	visible = false


## Places the pickup at rest on [param rest_point] (a point on the ground surface).
func setup(new_definition: PickupDefinition, rest_point: Vector2, draw_z: int, seed_value: int) -> void:
	definition = new_definition
	active = true
	visible = true
	_rng.seed = seed_value
	position = rest_point - Vector2(0.0, definition.rest_height)
	z_index = draw_z
	_sprite.sprite_frames = _sprite_frames(definition)
	_sprite.scale = Vector2.ONE * definition.scale
	_sprite.frame = _rng.randi_range(0, maxi(definition.frames.size() - 1, 0))
	_sprite.speed_scale = _rng.randf_range(0.8, 1.2)
	_sprite.play(&"spin")
	_glow.scale = Vector2.ONE * (definition.glow_radius * 2.0 / _glow.texture.get_width())
	_glow_phase = _rng.randf() * TAU
	_light.color = definition.light_color
	_light.texture_scale = definition.light_radius * 2.0 / _light.texture.get_width()
	_light.enabled = definition.light_energy > 0.0
	_time = 0.0
	_height = 0.0
	_rise_speed = 0.0
	collectable = true
	_drift = 0.0
	_drift_limits = Vector2(-INF, INF)
	_grow_age = INF
	_popped = false
	_squash = 0.0
	needs_ground_check = true
	_next_bounce = _rng.randf_range(0.2, definition.bounce_interval.y)
	_next_shimmer = _rng.randf_range(0.2, definition.shimmer_interval.y)
	_next_spark = _rng.randf_range(0.2, definition.spark_interval.y)
	_end_shimmer()
	_spark_age = INF
	_twinkle.visible = false
	_pose()


## Pops it out (coins dropped by a death): it grows in quickly from small, flies up at
## [param speed] and sideways at [param drift] (px/s), bounces once or twice where it
## lands, and can't be collected until it first touches the ground. While drifting it
## stays between [param limits] (global x, min and max: walls), bouncing back off them.
func pop(speed: float, drift: float = 0.0, limits: Vector2 = Vector2(-INF, INF)) -> void:
	_rise_speed = speed
	_height = 0.001
	_drift = drift
	_drift_limits = limits
	_grow_age = 0.0
	_popped = true
	collectable = false


## Hides it and makes it free for reuse.
func release() -> void:
	active = false
	visible = false
	_light.enabled = false
	_sprite.stop()
	_end_shimmer()


## Where it rests (the ground surface under it).
func get_rest_point() -> Vector2:
	return global_position + Vector2(0.0, definition.rest_height)


## Seconds since it was spawned.
func get_age() -> float:
	return _time


## True while lying still on the ground (not hopping or falling).
func is_resting() -> bool:
	return _height <= 0.0 and _rise_speed <= 0.0


## Moves its rest point down to [param ground_y] (world) without moving what is drawn,
## so it falls there with its hop physics.
func drop_to(ground_y: float) -> void:
	var drop: float = ground_y - get_rest_point().y
	if drop <= 0.0:
		return
	global_position.y += drop
	_height += drop
	_rise_speed = minf(_rise_speed, 0.0)
	_pose()


## Where the pickup is drawn right now (its center, including the hop).
func get_visual_position() -> Vector2:
	return global_position + _body.position


func tick(delta: float) -> void:
	_time += delta
	_update_bounce(delta)
	_update_shimmer(delta)
	_update_spark(delta)
	_pose()


func _update_bounce(delta: float) -> void:
	_grow_age += delta
	if _height > 0.0 or _rise_speed > 0.0:
		_rise_speed -= definition.bounce_gravity * delta
		_height += _rise_speed * delta
		if _drift != 0.0:
			global_position.x += _drift * delta
			if global_position.x < _drift_limits.x or global_position.x > _drift_limits.y:
				# Hit a wall: back off it, bouncing back a little.
				global_position.x = clampf(global_position.x, _drift_limits.x, _drift_limits.y)
				_drift = -_drift * 0.35
		if _height <= 0.0:
			var impact: float = -_rise_speed
			landed_speed = impact
			_height = 0.0
			collectable = true
			# A popped coin bounces livelier (once or twice) and slows its drift each time.
			var rebound: float = maxf(definition.bounce_rebound, 0.5) if _popped else definition.bounce_rebound
			_drift *= 0.45
			_rise_speed = impact * rebound if impact > 90.0 else 0.0
			if _rise_speed == 0.0:
				_drift = 0.0
				_popped = false
			_squash = clampf(impact / 1200.0, 0.0, 0.25)
			needs_ground_check = true
	elif _time >= _next_bounce:
		_rise_speed = _rng.randf_range(definition.bounce_speed.x, definition.bounce_speed.y)
		_height = 0.001
		_next_bounce = _time + _rng.randf_range(definition.bounce_interval.x, definition.bounce_interval.y)
	_squash = move_toward(_squash, 0.0, delta * 1.4)


func _update_shimmer(delta: float) -> void:
	if _shimmer_age < definition.shimmer_time:
		_shimmer_age += delta
		var t: float = _shimmer_age / definition.shimmer_time
		var reach: float = 26.0
		_band.position = Vector2(lerpf(-reach, reach, t), 0.0)
		_band.modulate.a = definition.shimmer_strength * sin(PI * clampf(t, 0.0, 1.0))
		if _shimmer_age >= definition.shimmer_time:
			_end_shimmer()
	elif _time >= _next_shimmer:
		_shimmer_age = 0.0
		_band.visible = true
		# Clipping costs an extra pass, so it is on only while the band sweeps.
		_sprite.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		_next_shimmer = _time + _rng.randf_range(definition.shimmer_interval.x, definition.shimmer_interval.y)


func _end_shimmer() -> void:
	_shimmer_age = INF
	_band.visible = false
	_sprite.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED


func _update_spark(delta: float) -> void:
	if definition.spark_textures.is_empty():
		return
	if _spark_age < definition.spark_time:
		_spark_age += delta
		var t: float = clampf(_spark_age / definition.spark_time, 0.0, 1.0)
		var grow: float = sin(PI * t)
		_twinkle.scale = Vector2.ONE * _spark_peak * grow
		_twinkle.rotation = lerpf(-0.3, 0.5, t)
		_twinkle.modulate.a = grow
		if _spark_age >= definition.spark_time:
			_twinkle.visible = false
	elif _time >= _next_spark:
		_spark_age = 0.0
		_twinkle.visible = true
		_twinkle.texture = definition.spark_textures[_rng.randi() % definition.spark_textures.size()]
		var angle: float = _rng.randf() * TAU
		var radius: float = 11.0 * definition.scale * sqrt(_rng.randf())
		_twinkle.position = Vector2(cos(angle) * radius * 0.8, sin(angle) * radius)
		_spark_peak = _rng.randf_range(definition.spark_scale.x, definition.spark_scale.y)
		_twinkle.scale = Vector2.ZERO
		_next_spark = _time + _rng.randf_range(definition.spark_interval.x, definition.spark_interval.y)


func _pose() -> void:
	_body.position = Vector2(0.0, -_height)
	# Growing in after a pop: from small, overshooting a little, settling at full size.
	var grow: float = 1.0
	if _grow_age < 0.22:
		var t: float = _grow_age / 0.22
		grow = lerpf(0.2, 1.0, 1.0 - pow(1.0 - t, 3.0)) + sin(t * PI) * 0.15
	_body.scale = Vector2.ONE * grow
	_sprite.scale = Vector2(1.0 + _squash, 1.0 - _squash) * definition.scale
	var pulse: float = 1.0 - definition.glow_pulse * (0.5 + 0.5 * sin(_time * definition.glow_pulse_speed + _glow_phase))
	var glow: Color = definition.glow_color
	_glow.modulate = Color(glow.r, glow.g, glow.b, glow.a * pulse)
	_light.energy = definition.light_energy * pulse


static func _sprite_frames(def: PickupDefinition) -> SpriteFrames:
	if _frames_cache.has(def):
		return _frames_cache[def]
	var frames := SpriteFrames.new()
	frames.add_animation(&"spin")
	frames.set_animation_loop(&"spin", true)
	frames.set_animation_speed(&"spin", def.frames_per_second)
	for texture: Texture2D in def.frames:
		frames.add_frame(&"spin", texture)
	_frames_cache[def] = frames
	return frames


static func _shared_glow_texture() -> Texture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_glow_texture = texture
	return _glow_texture


## A soft round falloff close to a gaussian, white; shared by lights and glows.
static func gaussian_texture() -> Texture2D:
	if _gaussian_texture == null:
		var gradient := Gradient.new()
		var offsets := PackedFloat32Array()
		var colors := PackedColorArray()
		for i: int in 9:
			var r: float = float(i) / 8.0
			offsets.append(r)
			colors.append(Color(1, 1, 1, exp(-4.5 * r * r) * (1.0 - r)))
		gradient.offsets = offsets
		gradient.colors = colors
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 128
		texture.height = 128
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_gaussian_texture = texture
	return _gaussian_texture


static func _shared_band_texture() -> Texture2D:
	if _band_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 12
		texture.height = 64
		_band_texture = texture
	return _band_texture
