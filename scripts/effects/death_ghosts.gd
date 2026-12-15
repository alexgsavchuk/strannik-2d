class_name DeathGhosts
extends Node2D
## A killed character's ghost: a see-through, wispy copy of its body ([GhostBody]) rises
## out of the corpse and floats up into the sky along a gently curving path, facing the
## player and looking at him, and is taken away once it is well
## out of view. It is fainter at night (see night_alpha).
##
## [method spawn] takes a [method GhostBody.capture] of the character, made when it dies
## (before the ragdoll or a beheading changes the body). Ghosts are pooled.

## The node ghosts face and look at (the player); its rig's head if it has one.
var look_target: Node2D
## The sky (optional): the darker it is, the fainter the ghosts (night_alpha).
var atmosphere: Atmosphere

## Seconds after the kill before the ghost starts to come out (the body falls first).
@export var start_delay: float = 0.45
## How long it takes to fade in (s), and how see-through it is at most.
@export var fade_in: float = 1.1
@export_range(0.0, 1.0) var alpha: float = 0.55
## At night ghosts are this share as strong, so they don't glare against the dark sky:
## full strength while the sky's brightness is above night_sky.y, night_alpha below
## night_sky.x (night 0.19, day about 0.83), eased between (dusk and dawn).
@export_range(0.0, 1.0) var night_alpha: float = 0.45
@export var night_sky: Vector2 = Vector2(0.25, 0.65)
@export var tint: Color = Color(0.72, 0.86, 1.0)
## Rising: starting speed (px/s), how fast it speeds up (px/s²), and its top speed.
@export var rise_speed: float = 60.0
@export var rise_accel: float = 75.0
@export var max_rise_speed: float = 320.0
## Sideways weaving: two sine waves per ghost, each with a random size (px) and period (s)
## in these ranges, plus a random steady drift (px/s, either way). The weave grows in
## over weave_ramp s, so it starts right out of the corpse.
@export var weave_size: Vector2 = Vector2(12.0, 32.0)
@export var weave_period: Vector2 = Vector2(2.2, 4.5)
@export var drift: float = 10.0
@export var weave_ramp: float = 1.2
## It leans into its sideways motion: rad per px/s, at most max_lean.
@export var lean: float = 0.004
@export var max_lean: float = 0.35
## Size: at the start and after grow_time s (it swells a little as it rises).
@export var start_scale: float = 0.95
@export var end_scale: float = 1.12
@export var grow_time: float = 5.0
## Drawn this far above the corpse's depth.
@export var z_above: int = 300
## Taken away once this far (px) above the top of the screen, or this far off its sides
## (after side_grace s), or after max_life s.
@export var gone_margin: float = 160.0
@export var side_grace: float = 2.5
@export var max_life: float = 25.0
@export_group("Pose")
## The arms trail its sideways motion a little (rad per px/s, at most arm_trail_max).
## (Arm angles and looking: GhostBody's defaults; no wisp.)
@export var arm_trail: float = 0.002
@export var arm_trail_max: float = 0.2
## It turns to face the player once he is this far (px) to its other side.
@export var turn_dead_zone: float = 40.0

var _ghosts: Array[Dictionary] = []  # {body: GhostBody, active, age, anchor, ...}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Starts a ghost from [param snapshot] (see [method GhostBody.capture]) of a character
## whose hip was at [param at] (global) when it died: it comes out of [param corpse_at] (a
## Callable returning the corpse's middle, global, as it falls; null: [param at]) after
## start_delay, drawn at [param draw_z] + z_above.
func spawn(snapshot: Dictionary, at: Vector2, draw_z: int, corpse_at: Callable = Callable()) -> void:
	if snapshot.is_empty():
		return
	var ghost: Dictionary = _take_ghost()
	var body: GhostBody = ghost.body
	body.setup(snapshot, tint, _rng, true)
	body.wisp_alpha = 0.0  # no trail
	ghost.anchor = at
	ghost.corpse_at = corpse_at
	ghost.age = -start_delay
	ghost.height = 0.0
	ghost.rise = rise_speed
	ghost.waves = [
		Vector3(_rng.randf_range(weave_size.x, weave_size.y), TAU / _rng.randf_range(weave_period.x, weave_period.y), _rng.randf() * TAU),
		Vector3(_rng.randf_range(weave_size.x, weave_size.y) * 0.45, TAU / _rng.randf_range(weave_period.x, weave_period.y) * 1.7, _rng.randf() * TAU),
	]
	ghost.drift = _rng.randf_range(-drift, drift)
	ghost.offside = 0.0
	ghost.active = true
	body.z_index = clampi(draw_z + z_above, RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	body.position = at
	body.rotation = 0.0
	body.scale = Vector2.ONE * start_scale
	body.visible = false


## Takes every ghost away (e.g. a new world).
func clear() -> void:
	for ghost: Dictionary in _ghosts:
		_release(ghost)


func get_active_count() -> int:
	var count: int = 0
	for ghost: Dictionary in _ghosts:
		count += 1 if ghost.active else 0
	return count


## How strong ghosts are now for the sky's brightness: 1 by day, night_alpha at night.
func night_share() -> float:
	if atmosphere == null:
		return 1.0
	var light: float = atmosphere.get_sky_color().get_luminance()
	return lerpf(night_alpha, 1.0, smoothstep(night_sky.x, night_sky.y, light))


func _process(delta: float) -> void:
	var screen: Rect2 = get_viewport_rect()
	var to_screen: Transform2D = get_canvas_transform()
	var share: float = night_share()
	for ghost: Dictionary in _ghosts:
		if ghost.active:
			_update(ghost, delta, screen, to_screen, share)


func _update(ghost: Dictionary, delta: float, screen: Rect2, to_screen: Transform2D, share: float) -> void:
	ghost.age = float(ghost.age) + delta
	var age: float = ghost.age
	var body: GhostBody = ghost.body
	if age < 0.0:
		return
	if not body.visible:
		# Out of the corpse: from where it lies now.
		var corpse_at: Callable = ghost.corpse_at
		if corpse_at.is_valid():
			var at: Variant = corpse_at.call()
			if at is Vector2:
				ghost.anchor = at
		body.visible = true
	# Rising, faster and faster up to max_rise_speed.
	ghost.rise = minf(float(ghost.rise) + rise_accel * delta, max_rise_speed)
	ghost.height = float(ghost.height) + float(ghost.rise) * delta
	# Weaving sideways: two waves and a drift, grown in from nothing.
	var ramp: float = smoothstep(0.0, maxf(weave_ramp, 0.01), age)
	var x: float = float(ghost.drift) * age
	var speed_x: float = float(ghost.drift)
	for wave: Vector3 in ghost.waves:
		x += wave.x * ramp * sin(wave.y * age + wave.z) - wave.x * ramp * sin(wave.z)
		speed_x += wave.x * ramp * wave.y * cos(wave.y * age + wave.z)
	var anchor: Vector2 = ghost.anchor
	body.position = anchor + Vector2(x, -float(ghost.height))
	body.rotation = lerp_angle(body.rotation, clampf(speed_x * lean, -max_lean, max_lean), minf(delta * 3.0, 1.0))
	body.scale = Vector2.ONE * lerpf(start_scale, end_scale, smoothstep(0.0, maxf(grow_time, 0.01), age))
	# Facing the player and looking at him; arms trailing the sideways motion.
	body.looking = is_instance_valid(look_target)
	if body.looking:
		var target: Vector2 = _target_point()
		body.look_point = target
		if absf(target.x - body.global_position.x) > turn_dead_zone:
			body.facing = 1 if target.x > body.global_position.x else -1
	body.arm_swing = clampf(-speed_x * float(body.facing) * arm_trail, -arm_trail_max, arm_trail_max)
	var shown: float = smoothstep(0.0, maxf(fade_in, 0.01), age)
	body.set_strength(shown * alpha * share)
	body.update(delta, shown * share)
	# Gone: well above the screen, or off its sides for a while.
	var head: Vector2 = to_screen * body.to_global(Vector2(0.0, body.top))
	var feet: Vector2 = to_screen * body.to_global(Vector2(0.0, body.bottom))
	var low: float = maxf(head.y, feet.y)
	var off_side: bool = feet.x < screen.position.x - gone_margin or feet.x > screen.end.x + gone_margin
	ghost.offside = float(ghost.offside) + delta if off_side else 0.0
	if low < screen.position.y - gone_margin or float(ghost.offside) > side_grace or age > max_life:
		_release(ghost)


## The point ghosts look at: the look target's head, if it has a rig.
func _target_point() -> Vector2:
	var rig: Variant = look_target.get(&"rig")
	if rig is HumanoidRig:
		return (rig as HumanoidRig).get_head_position()
	return look_target.global_position + Vector2(0.0, -130.0)


func _take_ghost() -> Dictionary:
	for ghost: Dictionary in _ghosts:
		if not ghost.active:
			return ghost
	var body := GhostBody.new()
	body.name = "Ghost%d" % _ghosts.size()
	add_child(body)
	var ghost: Dictionary = {"body": body, "active": false}
	_ghosts.append(ghost)
	return ghost


func _release(ghost: Dictionary) -> void:
	ghost.active = false
	ghost.corpse_at = Callable()
	var body: GhostBody = ghost.body
	body.visible = false
	body.clear_wisp()
