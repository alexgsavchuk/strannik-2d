class_name NavTrail
extends Node2D
## A soul's trail in Nav: while it moves, a faint smoke and faint motes drift off behind
## it (from its feet; each of a random size, strength and life), now and then (randomly
## timed), more and stronger the faster it goes (most at a sprint or a lunge). Puffs shoot
## off, slow down, swell and linger, fading, and are slowly swept off by Nav's current;
## motes slow sooner and are swept off faster. Call [method track] every frame. It lives in the world
## (top level, its particles left where they were emitted), so its owner's turning and
## mirroring don't touch it. [method burst]: a one-off spray of bokeh and motes (breaking
## free), from wherever it is given.

const SMOKE: Texture2D = preload("res://assets/effects/haze_smoke.png")

var _smoke: GPUParticles2D
var _motes: GPUParticles2D
var _smoke_process: ParticleProcessMaterial
var _motes_process: ParticleProcessMaterial
var _burst_root: Node2D  # (placed where the burst goes off; top level)
var _bokeh: GPUParticles2D
var _burst_motes: GPUParticles2D
var _bokeh_process: ParticleProcessMaterial
var _burst_motes_process: ParticleProcessMaterial


func _init() -> void:
	top_level = true
	_smoke_process = ParticleProcessMaterial.new()
	_smoke_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_smoke_process.emission_sphere_radius = 30.0
	_smoke_process.spread = 60.0
	_smoke_process.initial_velocity_min = 20.0
	_smoke_process.initial_velocity_max = 90.0
	# Braking hard at first (it slows to a hang), then not at all (the current takes it).
	_smoke_process.damping_min = 50.0
	_smoke_process.damping_max = 110.0
	_smoke_process.damping_curve = _curve([Vector2(0.0, 1.0), Vector2(0.35, 0.6), Vector2(0.6, 0.0), Vector2(1.0, 0.0)])
	_smoke_process.angle_min = -180.0
	_smoke_process.angle_max = 180.0
	_smoke_process.angular_velocity_min = -12.0
	_smoke_process.angular_velocity_max = 12.0
	_smoke_process.scale_min = 0.05
	_smoke_process.scale_max = 0.42
	_smoke_process.color_initial_ramp = _strengths(0.1)
	# Swelling as it slows, on to about twice its size.
	_smoke_process.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(0.3, 1.2), Vector2(1.0, 2.0)])
	_smoke_process.color_ramp = _fade(0.12, 0.45)
	# (Twice the particles there are normally used: a dash fills them all, see track.)
	_smoke = _particles("Smoke", SMOKE, _smoke_process, 60, 3.2, 0.55)
	_motes_process = ParticleProcessMaterial.new()
	_motes_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_motes_process.emission_sphere_radius = 24.0
	_motes_process.spread = 70.0
	_motes_process.initial_velocity_min = 40.0
	_motes_process.initial_velocity_max = 160.0
	_motes_process.damping_min = 140.0
	_motes_process.damping_max = 260.0
	_motes_process.damping_curve = _curve([Vector2(0.0, 1.0), Vector2(0.3, 0.0), Vector2(1.0, 0.0)])
	_motes_process.scale_min = 0.14
	_motes_process.scale_max = 0.7
	_motes_process.color_initial_ramp = _strengths(0.3)
	_motes_process.color_ramp = _fade(0.08, 0.3)
	_motes = _particles("Motes", Pickup.dot_texture(), _motes_process, 120, 1.8, 0.5)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_motes.material = add
	# The burst: soft discs of light (bokeh) and motes flung out all round, slowing, swept
	# off by the current, fading.
	_burst_root = Node2D.new()
	_burst_root.name = "Burst"
	_burst_root.top_level = true
	add_child(_burst_root)
	_bokeh_process = _burst_process(50.0, 140.0, 420.0, 40.0, 90.0, 0.08, 0.42, 0.2)
	# Its own push dies down quickly, so the current soon has it.
	_bokeh_process.damping_curve = _curve([Vector2(0.0, 1.0), Vector2(0.25, 0.0), Vector2(1.0, 0.0)])
	_bokeh_process.scale_curve = _curve([Vector2(0.0, 0.6), Vector2(0.25, 1.0), Vector2(1.0, 1.25)])
	_bokeh_process.color_ramp = _fade(0.1, 0.4)
	_bokeh = _burst_particles("Bokeh", _bokeh_texture(), _bokeh_process, 26, 2.0, add)
	_burst_motes_process = _burst_process(40.0, 160.0, 520.0, 280.0, 480.0, 0.15, 0.75, 0.35)
	_burst_motes_process.color_ramp = _fade(0.04, 0.35)
	_burst_motes = _burst_particles("BurstMotes", Pickup.dot_texture(), _burst_motes_process, 70, 2.2, add)


## Emits from [param at] (global) for a soul moving at [param velocity] (px/s), tinted
## [param tint]. [param settings]: how fast is how much (trail_* and the flying speeds).
## [param current]: Nav's current (-1..1 along x: which way and how hard it streams).
## [param boost] (0..1, a dash): thicker, up to twice as many and settings.dash_haze times
## as strong.
func track(at: Vector2, velocity: Vector2, tint: Color, settings: NavSettings,
		current: Vector2 = Vector2.ZERO, boost: float = 0.0) -> void:
	global_position = at
	var speed: float = velocity.length()
	# Moving: a little; toward a sprint (or faster), up to all of it.
	var moving: float = smoothstep(settings.trail_min_speed, settings.fly_speed, speed)
	var fast: float = clampf(inverse_lerp(settings.fly_speed, settings.sprint_speed, speed), 0.0, 1.0)
	var share: float = maxf(moving * lerpf(settings.trail_moving_share, 1.0, fast), boost)
	var on: bool = share > 0.02 and is_visible_in_tree()
	var back: Vector3 = Vector3(-velocity.x, -velocity.y, 0.0).normalized() if speed > 1.0 else Vector3.UP
	# The current: a steady push (felt once a particle's own speed has died down); smoke
	# also rises a little.
	_smoke_process.gravity = Vector3(current.x, current.y, 0.0) * settings.trail_current_smoke + Vector3(0.0, -6.0, 0.0)
	_motes_process.gravity = Vector3(current.x, current.y, 0.0) * settings.trail_current_motes
	for pair: Array in [[_smoke, _smoke_process, settings.trail_smoke_alpha], [_motes, _motes_process, settings.trail_mote_alpha]]:
		var particles: GPUParticles2D = pair[0]
		var process: ParticleProcessMaterial = pair[1]
		if particles.emitting != on:
			particles.emitting = on
		if not on:
			continue
		particles.amount_ratio = share * lerpf(0.5, 1.0, boost)
		process.direction = back
		particles.modulate = Color(tint, minf(float(pair[2]) * lerpf(0.75, 1.0, fast) * lerpf(1.0, settings.dash_haze, boost), 1.0))


## Instead of bursts, a steady faint glow of the same bokeh and motes from [param at]
## (global), all round and slowly, swept off by [param current]: e.g. from his body. Off
## ([param on] false): they stop coming (those out fade on).
func glow(on: bool, at: Vector2, tint: Color, settings: NavSettings, current: Vector2 = Vector2.ZERO) -> void:
	if on and _bokeh.one_shot:
		# Made steady once: fewer, slower, not all at once.
		for pair: Array in [[_bokeh, _bokeh_process, settings.body_bokeh_count, Vector2(20.0, 90.0)],
				[_burst_motes, _burst_motes_process, settings.body_motes_count, Vector2(30.0, 140.0)]]:
			var particles: GPUParticles2D = pair[0]
			var process: ParticleProcessMaterial = pair[1]
			particles.one_shot = false
			particles.explosiveness = 0.0
			particles.randomness = 0.9
			particles.amount = int(pair[2])
			process.initial_velocity_min = (pair[3] as Vector2).x
			process.initial_velocity_max = (pair[3] as Vector2).y
	_burst_root.global_position = at
	_bokeh_process.gravity = Vector3(current.x, current.y, 0.0) * settings.release_bokeh_current + Vector3(0.0, -10.0, 0.0)
	_burst_motes_process.gravity = Vector3(current.x, current.y, 0.0) * settings.trail_current_motes
	_bokeh.modulate = Color(tint, settings.body_bokeh_alpha)
	_burst_motes.modulate = Color(tint, settings.body_motes_alpha)
	for particles: GPUParticles2D in [_bokeh, _burst_motes]:
		if particles.emitting != on:
			particles.emitting = on


## A one-off spray at [param at] (global): bokeh and motes flung out all round, tinted
## [param tint], swept off by [param current] as they slow (see [method track]).
## [param strength]: its alphas × this (1: breaking free).
func burst(at: Vector2, tint: Color, settings: NavSettings, current: Vector2 = Vector2.ZERO,
		strength: float = 1.0) -> void:
	_burst_root.global_position = at
	_bokeh_process.gravity = Vector3(current.x, current.y, 0.0) * settings.release_bokeh_current + Vector3(0.0, -10.0, 0.0)
	_burst_motes_process.gravity = Vector3(current.x, current.y, 0.0) * settings.trail_current_motes
	_bokeh.modulate = Color(tint, settings.release_bokeh_alpha * strength)
	_burst_motes.modulate = Color(tint, settings.release_motes_alpha * strength)
	for particles: GPUParticles2D in [_bokeh, _burst_motes]:
		particles.restart()


static func _burst_process(radius: float, speed_min: float, speed_max: float, damping_min: float,
		damping_max: float, scale_min: float, scale_max: float, faintest: float) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = radius
	process.direction = Vector3(1.0, 0.0, 0.0)
	process.spread = 180.0
	process.gravity = Vector3.ZERO
	process.initial_velocity_min = speed_min
	process.initial_velocity_max = speed_max
	process.damping_min = damping_min
	process.damping_max = damping_max
	process.damping_curve = _curve([Vector2(0.0, 1.0), Vector2(0.4, 0.3), Vector2(0.7, 0.0), Vector2(1.0, 0.0)])
	process.scale_min = scale_min
	process.scale_max = scale_max
	process.color_initial_ramp = _strengths(faintest)
	process.lifetime_randomness = 0.5
	return process


func _burst_particles(node_name: String, texture: Texture2D, process: ParticleProcessMaterial, amount: int,
		lifetime: float, blend: Material) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = node_name
	particles.texture = texture
	particles.process_material = process
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.randomness = 0.6
	particles.local_coords = false
	particles.emitting = false
	particles.material = blend
	particles.visibility_rect = Rect2(-900.0, -900.0, 1800.0, 1800.0)
	_burst_root.add_child(particles)
	return particles


## A bokeh disc: flat soft light with a slightly brighter rim and a soft edge.
static func _bokeh_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.7, 0.86, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.9),
		Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _particles(node_name: String, texture: Texture2D, process: ParticleProcessMaterial, amount: int,
		lifetime: float, lifetime_spread: float) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = node_name
	particles.texture = texture
	particles.process_material = process
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.9  # now and then, not a steady stream
	process.lifetime_randomness = lifetime_spread  # some gone soon, some lingering
	particles.local_coords = false
	particles.emitting = false
	particles.visibility_rect = Rect2(-600.0, -600.0, 1200.0, 1200.0)
	add_child(particles)
	return particles


static func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 2.0
	for point: Vector2 in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


## Each particle's own strength: picked at random from [param faintest]..1 (a gradient
## the process material samples once per particle).
static func _strengths(faintest: float) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, faintest), Color(1, 1, 1, 1)])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


## Fading in over the first [param fade_in] of its life, full until [param hold], then
## slowly out (eased, so it lingers faint).
static func _fade(fade_in: float, hold: float) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, fade_in, hold, lerpf(hold, 1.0, 0.5), 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.85),
		Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
