class_name Pickup
extends Node2D
## One pickup lying in the world: a spinning sprite with a faint glow, a white shimmer
## and twinkling sparks at random moments, hopping now and then; optionally little dots
## drifting up off it, and a lifetime after which it flickers out (see [PickupDefinition]). Pooled and driven by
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

## The twinkle and the rising dots are drawn this far above the pickup, so they show over
## the dirt kicked up around it (GroundDebris and DustPuffs draw at most 176 over their
## depth), like the collect burst (PickupManager.effect_z_above 200).
const SPARKLE_Z: int = 200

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
var _dots: CPUParticles2D  # made the first time a definition with rise_dots needs it
var _flicker_phase: float = 0.0
var _strength: float = 1.0  # 1, or lower between blinks while it flickers out
var _rock: float = 0.0  # how much it rocks: eased to 1 on the ground, 0 in the air
var _rock_phase: float = 0.0

static var _frames_cache: Dictionary = {}  # PickupDefinition -> SpriteFrames
static var _glow_texture: Texture2D
static var _band_texture: Texture2D
static var _gaussian_texture: Texture2D
static var _dot_texture: Texture2D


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
	_twinkle.z_index = SPARKLE_Z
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
	_flicker_phase = 0.0
	_strength = 1.0
	_rock = 0.0
	_rock_phase = _rng.randf() * TAU
	_setup_dots()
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


## Bounced by a jolt through the ground (a stomp): it jumps up at [param speed] px/s
## (added to any hop under way).
func kick(speed: float) -> void:
	_rise_speed = maxf(_rise_speed, 0.0) + speed
	_height = maxf(_height, 0.001)


## Hides it and makes it free for reuse.
func release() -> void:
	active = false
	visible = false
	_light.enabled = false
	_sprite.stop()
	_end_shimmer()
	if _dots != null:
		_dots.emitting = false


## Where it rests (the ground surface under it).
func get_rest_point() -> Vector2:
	return global_position + Vector2(0.0, definition.rest_height)


## Seconds since it was spawned.
func get_age() -> float:
	return _time


## True once its lifetime is over (it should be taken away).
func is_expired() -> bool:
	return definition.lifetime > 0.0 and _time >= definition.lifetime


## True while a popped pickup (see [method pop]) is coming down: its ground may have changed
## under it (it drifted past an edge, or popped from a body in the air).
func is_falling_from_pop() -> bool:
	return _popped and _height > 0.0 and _rise_speed < 0.0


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


## Moves its rest point up to [param ground_y] (world): it was inside the ground (popped
## from a body whose hip leaned over a step, or drifted into a rise). What is drawn stays
## put while it is still above the new ground; otherwise it comes up with it.
func raise_to(ground_y: float) -> void:
	var rise: float = get_rest_point().y - ground_y
	if rise <= 0.0:
		return
	global_position.y -= rise
	_height = maxf(_height - rise, 0.0)
	if _height <= 0.0:
		_rise_speed = maxf(_rise_speed, 0.0)
	_pose()


## Where the pickup is drawn right now (its center, including the hop).
func get_visual_position() -> Vector2:
	return global_position + _body.position


func tick(delta: float) -> void:
	_time += delta
	_update_bounce(delta)
	_update_shimmer(delta)
	_update_spark(delta)
	_update_flicker(delta)
	_rock = move_toward(_rock, 1.0 if is_resting() else 0.0, delta * 3.0)
	_pose()


## In the last flicker_time s of its lifetime it blinks, quicker toward the end.
func _update_flicker(delta: float) -> void:
	_strength = 1.0
	if definition.lifetime <= 0.0:
		return
	var left: float = definition.lifetime - _time
	if left >= definition.flicker_time:
		return
	var through: float = 1.0 - clampf(left / maxf(definition.flicker_time, 0.01), 0.0, 1.0)
	_flicker_phase += delta * lerpf(definition.flicker_rate.x, definition.flicker_rate.y, through)
	if fmod(_flicker_phase, 1.0) >= 0.5:
		_strength = definition.flicker_low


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
	# Rocking on its base: turned about the bottom of the sprite, not its middle.
	var tilt: float = 0.0
	if definition.rock_angle != 0.0:
		tilt = deg_to_rad(definition.rock_angle) * _rock * sin(_time * definition.rock_speed + _rock_phase)
	_sprite.rotation = tilt
	var base := Vector2(0.0, _sprite_half_height())
	_sprite.position = base - base.rotated(tilt)
	var pulse: float = 1.0 - definition.glow_pulse * (0.5 + 0.5 * sin(_time * definition.glow_pulse_speed + _glow_phase))
	var glow: Color = definition.glow_color
	_glow.modulate = Color(glow.r, glow.g, glow.b, glow.a * pulse)
	_light.energy = definition.light_energy * pulse * _strength
	_sprite.modulate.a = _strength
	_twinkle.self_modulate.a = _strength


## Half the drawn height (px) of the current frame.
func _sprite_half_height() -> float:
	if definition.frames.is_empty() or definition.frames[0] == null:
		return 0.0
	return definition.frames[0].get_height() * 0.5 * definition.scale


## The rising dots (rise_dots > 0): drawn in the world, so they stay where they rose from
## while it hops.
func _setup_dots() -> void:
	if definition.rise_dots <= 0:
		if _dots != null:
			_dots.emitting = false
		return
	if _dots == null:
		_dots = CPUParticles2D.new()
		_dots.texture = dot_texture()
		_dots.local_coords = false
		_dots.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_dots.direction = Vector2.UP
		_dots.spread = 15.0
		var fade := Gradient.new()  # fading in, then out
		fade.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_dots.color_ramp = fade
		_dots.z_index = SPARKLE_Z
		_body.add_child(_dots)
	_dots.amount = definition.rise_dots
	_dots.lifetime = definition.rise_dot_life
	_dots.color = definition.rise_dot_color
	_dots.scale_amount_min = definition.rise_dot_scale.x
	_dots.scale_amount_max = definition.rise_dot_scale.y
	_dots.initial_velocity_min = definition.rise_dot_speed.x
	_dots.initial_velocity_max = definition.rise_dot_speed.y
	_dots.gravity = Vector2(0.0, -20.0)
	_dots.emission_rect_extents = Vector2(12.0, 8.0) * definition.scale
	_dots.restart()
	_dots.emitting = true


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


## A small, nearly hard-edged white disc (8 px), like a level-up's dots.
static func dot_texture() -> Texture2D:
	if _dot_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.75, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 8
		texture.height = 8
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_dot_texture = texture
	return _dot_texture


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
