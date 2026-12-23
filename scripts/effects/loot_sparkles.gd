class_name LootSparkles
extends CPUParticles2D
## Small white dots drifting up off something that can be picked up or looted, fading in
## and out: the hearts' rising dots (Pickup), also on poops and bushes with berries, as a
## light hint that they can be taken. Emitted in the world (they stay where they rose from).
## Unshaded (NightGlow): the night doesn't dim them.
## Place it where they should rise from and call [method setup]; [method set_on] starts and
## stops them (those out fade on).

## Defaults: the medium heart's (resources/pickups/heart_medium.tres).
## Each dot's own strength, at random: FAINT_SHARE of them between FAINTEST and full, the
## rest full.
const FAINTEST: float = 0.3
const FAINT_SHARE: float = 0.45
## How soon (share of its life) a dot is fully in, from nothing; and when it starts to go.
const FADE_IN: float = 0.07
const FADE_OUT: float = 0.6
const COLOR := Color(1.0, 0.95, 0.92, 1.0)
const SCALE := Vector2(0.25, 0.45)
const LIFE: float = 1.3
const SPEED := Vector2(15.0, 40.0)


func _init() -> void:
	texture = Pickup.dot_texture()
	material = NightGlow.material()  # (bright at night too)
	local_coords = false
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	direction = Vector2.UP
	spread = 15.0
	gravity = Vector2(0.0, -20.0)
	var fade := Gradient.new()  # from nothing, quickly in; then out
	fade.offsets = PackedFloat32Array([0.0, FADE_IN, FADE_OUT, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	color_ramp = fade
	var strength := Gradient.new()  # each dot's own (picked at random along it)
	strength.offsets = PackedFloat32Array([0.0, FAINT_SHARE, 1.0])
	strength.colors = PackedColorArray([Color(1, 1, 1, FAINTEST), Color(1, 1, 1, 1), Color(1, 1, 1, 1)])
	color_initial_ramp = strength
	emitting = false


## [param count] dots at a time, rising from anywhere in a box of half-size
## [param extents] (px) around it (e.g. the whole thing's bounds); the rest as the heart's unless given.
func setup(count: int, extents: Vector2, dot_color: Color = COLOR, dot_scale: Vector2 = SCALE,
		life: float = LIFE, speed: Vector2 = SPEED) -> void:
	amount = maxi(count, 1)
	lifetime = life
	color = dot_color
	scale_amount_min = dot_scale.x
	scale_amount_max = dot_scale.y
	initial_velocity_min = speed.x
	initial_velocity_max = speed.y
	emission_rect_extents = extents


## Starts ([param on]) or stops them; starting afresh clears any left from before.
func set_on(on: bool) -> void:
	if on == emitting:
		return
	if on:
		restart()
	emitting = on
