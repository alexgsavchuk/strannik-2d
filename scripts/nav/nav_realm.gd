class_name NavRealm
extends Node
## Nav, the world of the dead. When the player dies his soul crosses it back to his body:
## the living world shown as a ghostly copy of itself (nav_world.gdshader over the world),
## his soul ([GhostBody]) flying freely through everything (move left/right, fly up/down;
## hold run to sprint), swimming toward the mouse (its
## head points at the cursor, the body bending after it, legs and arms trailing), and the
## souls of everyone he killed since his last crossing waiting where they died, swimming
## too. They notice him (already coming as they come into view), chase (turning only so
## fast, so they can be juked) and lunge, and grab on to his feet; each one holding slows
## him. Held by the legs, he is dragged down (faster the more hold on) and must hammer
## wiggle the mouse to fill a ring around him and throw them all off (he flails, looking
## about, jerked back and forth with the shakes); dragged all the way down,
## he is lost ([signal lost]). The screen darkens and greys as he sinks. Reaching his body he goes back into it
## ([signal returned]).
##
## The level decides what happens around it (fades, the living world hidden, streaming
## around [method get_soul_position]); this only runs Nav. Tuning: [NavSettings].

## The soul began to be drawn into the body: [param time] s until [signal returned] (the
## screen whitens meanwhile).
signal merging(time: float)
## The soul reached the body at [param at] (global).
signal returned(at: Vector2)
## The souls dragged it down: the run is over.
signal lost
## Souls have just taken hold of him (none held him a moment ago).
signal gripped

@export var settings: NavSettings

## Whether Nav is running.
var active: bool = false
## The level's living characters (NpcController children): in Nav each one still alive
## shows as a silhouette (see settings.living_color), kept in step as they stream in and
## out.
var living: Node
## Vertical limits (global y) the soul keeps within (the camera's), set by the level.
var top_limit: float = -INF
var bottom_limit: float = INF

var _soul: GhostBody
var _velocity: Vector2 = Vector2.ZERO
## The soul's swimming: {heading (its rotation, 0 upright), legs and arms (where they
## point, trailing heading), phase (the sway)}. Each soul of the slain has its own.
var _swim_state: Dictionary = _new_swim()
## What the camera follows: the soul, except that while souls hold it, it stays put (only
## rising with the soul), so the soul is dragged down off the screen.
var _anchor: Node2D
var _view_zoom: float = 1.0  # see get_view_zoom
var _dragged: float = 0.0  # px dragged down while held (eases off while free); drag_depth: lost
var _struggle: float = 0.0  # 0..1: the ring's fill (presses while held); full, they're thrown off
var _ring_pop: float = 0.0  # 0..1: the ring's bounce after a swing of the mouse
## Wiggling (held): the cursor last frame (screen px), which way it went on each axis
## (-1, 0, 1), and how far it has gone that way since it last turned.
var _wiggle_last: Vector2 = Vector2(NAN, NAN)
var _wiggle_dir: Vector2 = Vector2.ZERO
var _wiggle_run: Vector2 = Vector2.ZERO
var _wiggle_offset: Vector2 = Vector2.ZERO  # how far the shakes have jerked the soul (world px)
var _wiggle_applied: Vector2 = Vector2.ZERO  # (the body's share of it, already added to its position)
## Dashing (nav_dash): time left of the burst, of the cooldown, the thicker haze (0..1)
## and the cooldown ring's strength.
var _dash_left: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_haze: float = 0.0
var _dash_ring: float = 0.0
var _flail: float = 0.0  # 0..1: how much he flails (held)
## His motion last frame (global position, velocity), for the holders' swinging.
var _pivot_last: Vector2 = Vector2(NAN, NAN)
var _pivot_vel: Vector2 = Vector2.ZERO
var _flail_time: float = 0.0
var _look_timer: float = 0.0  # till he looks the other way
var _look_head: float = 0.0  # where his head tips now (rad)
var _was_held: bool = false  # (a new grab starts the ring empty)
var _release_glow: Sprite2D  # breaking free: a flash of Nav's blue
var _release_time: float = INF  # since the last break (INF: none showing)
var _flash_layer: CanvasLayer  # breaking free: the whole screen flashes too
var _pulse_layer: CanvasLayer  # a heartbeat-like pulse over the screen's edges (grabbed, freed)
var _pulse_material: ShaderMaterial
var _pulse_time: float = INF  # since it started (INF: none)
var _pulse_strength: float = 0.0
var _pulse_length: float = 0.6
var _jitter: Vector2 = Vector2.ZERO  # held: the view's shake (see get_view_jitter)
var _jitter_goal: Vector2 = Vector2.ZERO
var _jitter_clock: float = 0.0
var _screamers: Array[AudioStreamPlayer] = []
var _scream_in: float = 8.0  # to the next distant scream (s)
var _flare: Array[Sprite2D] = []  # the body's lens flare: streak, star, rings
var _body_rays: Array[Sprite2D] = []  # faint rays from his body, two layers turning apart
var _body_glow: NavTrail  # bokeh and motes drifting from his body  # a small pool for the grabbing souls' screams
var _rays: Sprite2D  # ...and sun rays burst from him, with a flare streak across them
var _streak: Sprite2D
var _rays_spin: float = 1.0
var _flash_rect: ColorRect
var _spin_time: float = INF  # since the last break: his flips (INF: none)
var _spin_way: float = 1.0
var _recenter_time: float = 0.0
var _held_time: float = 0.0  # how long the dead have held him this time (s)
var _held_fade: float = 0.0  # the pointer's blue-to-grey (NavPointer.held_fade)
var _recenter_y: float = NAN  # free and too low: the height he is carried back up to (NAN: none)
var _grip_effect: float = 0.0  # 0..1: the screen's darkening and greying (eased drag share)
var _trail: NavTrail  # his soul's faint smoke and motes as it moves
var _ring_alpha: float = 0.0  # the life ring's opacity, fading in while held
var _post_layer: CanvasLayer
var _post_material: ShaderMaterial
var _shades: Array[Dictionary] = []
var _pool: Array[GhostBody] = []
var _body_at: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _done: bool = false
var _rng := RandomNumberGenerator.new()
var _look_layer: CanvasLayer
var _look: ColorRect
var _look_material: ShaderMaterial
var _soul_layer: CanvasLayer
var _marker: Sprite2D
var _halo: Sprite2D  # the very large, faint glow around the body, stronger as the soul nears
var _body_group: CanvasGroup  # copies of the body's sprites, glowing, over the look
var _body_material: ShaderMaterial
var _body_copies: Array[Dictionary] = []  # {copy: Sprite2D, source: Sprite2D}
var _body_rig: HumanoidRig
var _merging: bool = false  # drawn into the body (see merge_reach)
## Unfolding from the corpse's shape on waking (see settings.unfold_time): time since it
## began (INF: not); the corpse's bone angles are the soul's pose_angles meanwhile.
var _unfold_clock: float = INF
var _merge_time: float = 0.0
var _merge_from: Vector2 = Vector2.ZERO
var _silhouettes: Dictionary = {}  # NpcController -> {shape: Node2D, rect: Rect2 (global), touch: 0..1, seed}
var _silhouette_group: CanvasGroup
var _silhouette_check: float = 0.0
var _living_material: ShaderMaterial
var _white_layer: CanvasLayer
var _white: ColorRect
var _body_motes: CPUParticles2D
var _hue: Color = Color(0.6, 0.66, 0.68)  # Nav's mood now (the look's tint before grading)
var _backdrop_layer: CanvasLayer
var _back_layer: CanvasLayer
var _back_clouds: SkyClouds
var _front_clouds: SkyClouds
var _motes: NavMotes
var _front_motes: NavMotes  # a few larger, faster ones over the souls
var _fog_way: float = 1.0  # -1..1: which way the clouds stream (screen x), and how fast
var _pointer_layer: CanvasLayer
var _pointer: NavPointer
## The cloud paintings (the overworld's, given by the level before this is added).
var cloud_textures: Array[Texture2D] = []

enum State { HOVER, NOTICE, CHASE, LUNGE, REST, GRAB, DAZED, RETURN }



func _ready() -> void:
	_rng.randomize()
	if settings == null:
		settings = NavSettings.new()
	# The look: over the world (layer 0), under the screen effects and HUD.
	_look_layer = CanvasLayer.new()
	_look_layer.name = "NavLook"
	_look_layer.layer = 1
	_look_layer.visible = false
	add_child(_look_layer)
	_look = ColorRect.new()
	_look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_material = ShaderMaterial.new()
	_look_material.shader = preload("res://assets/shaders/nav_world.gdshader")
	_look_material.set_shader_parameter(&"noise", GhostBody.noise_texture())
	_look.material = _look_material
	# Clouds over the world, under the look (so it tints them too).
	_front_clouds = _make_clouds(true)
	_look_layer.add_child(_front_clouds)
	_look_layer.add_child(_look)
	# The motes, over the look (white), under the souls.
	_motes = NavMotes.new()
	_motes.name = "Motes"
	_motes.count = settings.mote_count
	_motes.speed = settings.mote_speed
	_motes.size_range = settings.mote_size
	_motes.alpha_range = settings.mote_alpha
	_motes.wander = settings.mote_wander
	_motes.parallax = settings.mote_parallax
	_motes.settle = settings.stir_settle
	_look_layer.add_child(_motes)
	# The near motes: on the souls' layer, drawn over them (added there below).
	_front_motes = NavMotes.new()
	_front_motes.name = "FrontMotes"
	_front_motes.count = settings.front_mote_count
	_front_motes.speed = settings.mote_speed * settings.front_mote_speed
	_front_motes.size_range = settings.mote_size * settings.front_mote_size
	_front_motes.alpha_range = settings.mote_alpha
	_front_motes.wander = settings.mote_wander * 1.5
	_front_motes.parallax = settings.front_mote_parallax
	_front_motes.z_index = 100
	# The sky's stand-in: over the real sky and its clouds (layer -10), under the world.
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.name = "NavBackdrop"
	_backdrop_layer.layer = -9
	_backdrop_layer.visible = false
	add_child(_backdrop_layer)
	var backdrop := ColorRect.new()
	backdrop.color = settings.backdrop
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_layer.add_child(backdrop)
	# Clouds behind the world, over the backdrop.
	_back_layer = CanvasLayer.new()
	_back_layer.name = "NavCloudsBack"
	_back_layer.layer = -8
	_back_layer.visible = false
	add_child(_back_layer)
	_back_clouds = _make_clouds(false)
	_back_layer.add_child(_back_clouds)
	# The souls: over the look (so they aren't greyed), moving with the world.
	_soul_layer = CanvasLayer.new()
	_soul_layer.name = "NavSouls"
	_soul_layer.layer = 2
	_soul_layer.follow_viewport_enabled = true
	_soul_layer.visible = false
	add_child(_soul_layer)
	_marker = Sprite2D.new()
	_marker.name = "BodyGlow"
	_marker.texture = _glow_texture()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_marker.material = add
	_soul_layer.add_child(_marker)
	# The living: dark shapes on the souls' layer, under the souls (one group, so their
	# overlapping parts don't add up).
	_silhouette_group = CanvasGroup.new()
	_silhouette_group.name = "Living"
	_silhouette_group.fit_margin = 16.0
	_silhouette_group.clear_margin = 16.0
	_living_material = ShaderMaterial.new()
	_living_material.shader = preload("res://assets/shaders/nav_living.gdshader")
	_living_material.set_shader_parameter(&"noise", GhostBody.noise_texture())
	_living_material.set_shader_parameter(&"alpha", settings.living_alpha)
	_living_material.set_shader_parameter(&"waver", settings.living_waver)
	_living_material.set_shader_parameter(&"mottle", settings.living_mottle)
	_silhouette_group.material = _living_material
	_soul_layer.add_child(_silhouette_group)
	_soul_layer.move_child(_silhouette_group, 0)
	_soul_layer.add_child(_front_motes)
	# The body: a huge faint halo, the glowing copy and its rising specks.
	_halo = Sprite2D.new()
	_halo.name = "BodyHalo"
	_halo.texture = _soft_texture()
	_halo.material = add
	_halo.z_index = -5
	_soul_layer.add_child(_halo)
	_release_glow = Sprite2D.new()
	_release_glow.name = "ReleaseGlow"
	_release_glow.texture = _soft_texture()
	_release_glow.material = add
	_release_glow.z_index = 12
	_release_glow.visible = false
	_soul_layer.add_child(_release_glow)
	_rays = Sprite2D.new()
	_rays.name = "ReleaseRays"
	_rays.texture = rays_texture()
	_rays.material = add
	_rays.z_index = 9  # behind his soul (10)
	_rays.visible = false
	_soul_layer.add_child(_rays)
	_streak = Sprite2D.new()
	_streak.name = "ReleaseStreak"
	_streak.texture = _soft_texture()
	_streak.material = add
	_streak.z_index = 9
	_streak.visible = false
	_soul_layer.add_child(_streak)
	_pulse_layer = CanvasLayer.new()
	_pulse_layer.name = "Pulse"
	_pulse_layer.layer = 10  # over the world and the darkening, under the flash and the ring
	_pulse_layer.visible = false
	add_child(_pulse_layer)
	var pulse_rect := TextureRect.new()
	pulse_rect.texture = preload("res://assets/effects/low_health.png")
	pulse_rect.stretch_mode = TextureRect.STRETCH_SCALE
	pulse_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pulse_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pulse_material = ShaderMaterial.new()
	_pulse_material.shader = preload("res://assets/shaders/low_health_pulse.gdshader")
	_pulse_material.set_shader_parameter(&"grey", 1.0)
	_pulse_material.set_shader_parameter(&"tint", settings.pulse_tint)
	_pulse_material.set_shader_parameter(&"center", settings.pulse_center)
	pulse_rect.material = _pulse_material
	_pulse_layer.add_child(pulse_rect)
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "ReleaseFlash"
	_flash_layer.layer = 11  # over the world and the darkening, under the pointer and ring
	_flash_layer.visible = false
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.material = add
	_flash_layer.add_child(_flash_rect)
	_body_group = CanvasGroup.new()
	_body_group.name = "Body"
	_body_group.fit_margin = maxf(24.0, settings.body_aura_radius * 1.6)
	_body_group.clear_margin = _body_group.fit_margin
	_body_material = ShaderMaterial.new()
	_body_material.shader = preload("res://assets/shaders/nav_body.gdshader")
	_body_material.set_shader_parameter(&"whiten", settings.body_whiten)
	_body_material.set_shader_parameter(&"brightness", settings.body_brightness)
	_body_material.set_shader_parameter(&"aura", settings.body_aura)
	_body_material.set_shader_parameter(&"aura_radius", settings.body_aura_radius)
	_body_group.material = _body_material
	# Behind the body: faint slow rays, and a steady glow of bokeh and motes.
	for i: int in 2:
		var rays := Sprite2D.new()
		rays.name = "BodyRays%d" % i
		rays.texture = rays_texture(true)
		rays.material = add
		rays.z_index = -4
		rays.visible = false
		rays.rotation = float(i) * 1.3
		_soul_layer.add_child(rays)
		_body_rays.append(rays)
	# The body's lens flare: a streak, a star, and three rings (placed each frame).
	for i: int in 5:
		var part := Sprite2D.new()
		part.name = "BodyFlare%d" % i
		part.texture = _soft_texture() if i < 2 else _ring_texture()
		part.material = add
		part.z_index = 3
		part.visible = false
		_soul_layer.add_child(part)
		_flare.append(part)
	_body_glow = NavTrail.new()
	_body_glow.name = "BodyGlow"
	_body_glow.z_index = -4
	_soul_layer.add_child(_body_glow)
	_soul_layer.add_child(_body_group)
	_body_motes = _make_body_motes()
	_soul_layer.add_child(_body_motes)
	_soul = GhostBody.new()
	_soul.name = "PlayerSoul"
	_soul.z_index = 10
	_soul_layer.add_child(_soul)
	_trail = NavTrail.new()
	_trail.name = "Trail"
	_trail.z_index = -1
	_soul.add_child(_trail)
	# The pointer to the body: over the screen filters (so it stays white) and the HUD.
	_pointer_layer = CanvasLayer.new()
	_pointer_layer.name = "NavPointer"
	_pointer_layer.layer = 12
	_pointer_layer.visible = false
	add_child(_pointer_layer)
	# Going back into the body: white over everything (but the fade, layer 30).
	_white_layer = CanvasLayer.new()
	_white_layer.name = "NavWhite"
	_white_layer.layer = 25
	_white_layer.visible = false
	add_child(_white_layer)
	_white = ColorRect.new()
	_white.color = Color(1.0, 1.0, 1.0, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white_layer.add_child(_white)
	_pointer = NavPointer.new()
	_pointer.name = "BodyPointer"
	_pointer.hint_text = settings.hint_text
	_pointer_layer.add_child(_pointer)
	# What the camera follows (see _anchor).
	_anchor = Node2D.new()
	_anchor.name = "CameraAnchor"
	_soul_layer.add_child(_anchor)
	# Held: the whole screen (souls included) darkens, blurs and stutters. Over the souls
	# and the screen filters (layers 1-5), under the HUD and the pointer.
	_post_layer = CanvasLayer.new()
	_post_layer.name = "NavGrip"
	_post_layer.layer = 6
	_post_layer.visible = false
	add_child(_post_layer)
	var post := ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_material = ShaderMaterial.new()
	_post_material.shader = preload("res://assets/shaders/nav_grip.gdshader")
	post.material = _post_material
	_post_layer.add_child(post)
	_set_drifting(false)


## Starts Nav: the soul (from [param soul_snapshot], see [method GhostBody.capture]) at
## [param start] (global, its hip), the body lying at [param body_at], and the souls of
## [param slain] (each {snapshot, at: where its hip was when it died}) around where they
## died.
##
## [param body_rig]: the dead player's rig, shown glowing over Nav (its sprites mirrored
## every frame).
func enter(soul_snapshot: Dictionary, start: Vector2, body_at: Vector2, slain: Array[Dictionary],
		body_rig: HumanoidRig = null) -> void:
	leave()
	active = true
	_done = false
	_merging = false
	_merge_time = 0.0
	_soul.merge = 0.0
	_soul.merge_targets.clear()
	_white.color.a = 0.0
	_time = 0.0
	_dragged = 0.0
	_struggle = 0.0
	_was_held = false
	_ring_pop = 0.0
	_wiggle_last = Vector2(NAN, NAN)
	_wiggle_offset = Vector2.ZERO
	_wiggle_applied = Vector2.ZERO
	_dash_left = 0.0
	_dash_cooldown = 0.0
	_dash_haze = 0.0
	_dash_ring = 0.0
	_flail = 0.0
	_pivot_last = Vector2(NAN, NAN)
	_release_time = INF
	_release_glow.visible = false
	_grip_effect = 0.0
	_ring_alpha = 0.0
	_velocity = Vector2.ZERO
	_body_at = body_at
	_update_hue()
	_soul.setup(soul_snapshot, _soul_tint(start), _rng)
	_soul.wisp_alpha = settings.wisp_alpha
	_soul.set_brightness(settings.soul_brightness)
	_soul.set_waver(settings.soul_waver.x, settings.soul_waver.y, settings.soul_fray_start, settings.soul_raggedness)
	_show_body(body_rig)
	_soul.looking = false
	_soul.position = start
	_soul.rotation = 0.0
	# Its limbs as set up (nothing left over from the last crossing).
	for bend: StringName in [&"torso_bend", &"head_bend", &"thigh_bend", &"knee_bend", &"kick", &"arm_swing", &"reach",
			&"leg_split", &"knee_split", &"arm_split"]:
		_soul.set(bend, 0.0)
	_soul.velocity = Vector2.ZERO
	_swim_state = _new_swim()
	_anchor.global_position = start
	_soul.scale = Vector2.ONE
	_soul.facing = 1 if body_at.x >= start.x else -1
	_start_unfold(body_rig)
	_soul.set_strength(settings.soul_alpha)
	_soul.visible = true
	_marker.position = body_at
	for entry: Dictionary in slain:
		var snapshot: Dictionary = entry.snapshot
		if snapshot.is_empty() or not settings.shades_enabled:
			continue
		var body: GhostBody = _pool.pop_back() if not _pool.is_empty() else null
		if body == null:
			body = GhostBody.new()
			_soul_layer.add_child(body)
		body.shoulder_drop = settings.shade_shoulder_drop
		body.setup(snapshot, _soul_tint(entry.at), _rng, true, 0.72, false)
		body.wisp_alpha = settings.wisp_alpha
		var home: Vector2 = (entry.at as Vector2) + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.6, -0.4)) \
			* settings.hover_radius
		body.position = home
		body.rotation = 0.0
		body.scale = Vector2.ONE
		body.visible = false
		_shades.append({"body": body, "home": home, "pos": home, "vel": Vector2.ZERO, "state": State.HOVER,
			"timer": 0.0, "speed": settings.chase_speed * (1.0 + _rng.randf_range(-1.0, 1.0) * settings.chase_spread),
			"surge_rate": _rng.randf_range(settings.chase_surge_rate.x, settings.chase_surge_rate.y),
			"burst_in": _rng.randf_range(settings.chase_burst_interval.x, settings.chase_burst_interval.y),
			"burst_left": 0.0,
			"phase": _rng.randf() * TAU, "grip": Vector2.ZERO, "held": 0.0, "shown": 0.0, "swim": _new_swim()})
	_post_material.set_shader_parameter(&"grip", 0.0)
	_post_layer.visible = false
	_fog_way = -signf(body_at.x - start.x) if body_at.x != start.x else -1.0
	_backdrop_layer.visible = true
	_back_layer.visible = true
	_pointer_layer.visible = true
	_set_drifting(true)
	var camera: Camera2D = get_viewport().get_camera_2d()
	_motes.camera = camera
	_front_motes.camera = camera
	_back_clouds.camera = camera
	_front_clouds.camera = camera
	_steer_drift(0.0)
	_back_clouds.fill()
	_front_clouds.fill()
	_motes.fill()
	_front_motes.fill()
	_look_layer.visible = true
	_soul_layer.visible = true
	_pointer.visible = true


## Ends Nav: everything hidden, the souls put away.
func leave() -> void:
	active = false
	for shade: Dictionary in _shades:
		var body: GhostBody = shade.body
		body.visible = false
		body.clear_wisp()
		_pool.append(body)
	_shades.clear()
	_soul.clear_wisp()
	_release_time = INF
	_release_glow.visible = false
	_flash_layer.visible = false
	_pulse_layer.visible = false
	_pulse_time = INF
	_jitter = Vector2.ZERO
	_rays.visible = false
	_streak.visible = false
	if _spin_time != INF:
		_soul.pose_blend = 0.0
		_soul.pose_angles.clear()
		_soul.set_flash(0.0)
	_spin_time = INF
	_recenter_y = NAN
	_show_body(null)
	_look_layer.visible = false
	_soul_layer.visible = false
	_backdrop_layer.visible = false
	_back_layer.visible = false
	_pointer_layer.visible = false
	_clear_silhouettes()
	_post_layer.visible = false
	_white_layer.visible = false
	_merging = false
	_soul.merge = 0.0
	_unfold_clock = INF
	_soul.pose_blend = 0.0
	_view_zoom = 1.0
	_set_drifting(false)


## Where the soul is (global, its hip): the level streams the world around it.
func get_soul_position() -> Vector2:
	return _soul.global_position


## The soul.
func get_soul() -> GhostBody:
	return _soul


## What the camera should follow: an anchor easing after the soul.
func get_camera_target() -> Node2D:
	return _anchor


## How much the camera's zoom is scaled (1 still, less moving fast: a wider view).
func get_view_zoom() -> float:
	return _view_zoom


## Widens the view with the soul's speed (see settings.sprint_zoom).
func _update_view_zoom(delta: float) -> void:
	var s: NavSettings = settings
	var speed: float = _velocity.length()
	var goal: float = 1.0
	if speed <= s.fly_speed:
		goal = lerpf(1.0, s.fly_zoom, smoothstep(0.0, maxf(s.fly_speed, 1.0), speed))
	else:
		goal = lerpf(s.fly_zoom, s.sprint_zoom, clampf(inverse_lerp(s.fly_speed, s.sprint_speed, speed), 0.0, 1.0))
	var rate: float = s.zoom_out_rate if goal < _view_zoom else s.zoom_in_rate
	_view_zoom = lerpf(_view_zoom, goal, 1.0 - exp(-rate * delta))


## Puts the soul at [param at] (global, its hip), e.g. once the ground there is built.
func place_soul(at: Vector2) -> void:
	_soul.position = at
	_anchor.global_position = at
	_soul.clear_wisp()
	# Placed once the ground is built (the screen still black): the unfold starts over.
	if not _soul.pose_angles.is_empty() and not _merging:
		_unfold_clock = 0.0
		_unfold_step(0.0)


## How many souls hold on now.
func get_grip_count() -> int:
	var count: int = 0
	for shade: Dictionary in _shades:
		count += 1 if shade.state == State.GRAB else 0
	return count


## Nav runs on drawn frames, not physics ticks (it has no collisions): the camera follows
## the soul's anchor every frame, so moving it only on ticks made the soul judder against
## the view whenever the refresh rate isn't the tick rate.
func _step(delta: float) -> void:
	_time += delta
	if _merging:
		_merge_step(delta)
		_move_shades(delta)
		return
	var holding: int = get_grip_count()
	_move_soul(delta, holding)
	_unfold_step(delta)
	_move_shades(delta)
	if _done:
		return
	var center: Vector2 = _soul_center()
	if center.distance_to(_body_at) < settings.merge_reach and _body_rig != null:
		_start_merge()
	elif center.distance_to(_body_at) < settings.body_reach:
		_done = true
		returned.emit(_body_at)
	elif _dragged >= settings.drag_depth:
		_done = true
		lost.emit()


## Each living character gets a silhouette (once, as it stands then: they are still in
## Nav), and those gone or dead lose theirs.
func _sync_silhouettes() -> void:
	for npc: Variant in _silhouettes.keys():
		var alive: NpcController = npc as NpcController if is_instance_valid(npc) else null
		if alive == null or alive.is_dead():
			(_silhouettes[npc].shape as Node2D).queue_free()
			_silhouettes.erase(npc)
	if living == null:
		return
	for child: Node in living.get_children():
		var npc := child as NpcController
		if npc == null or npc.is_dead() or npc.rig == null or _silhouettes.has(npc):
			continue
		var shape := Node2D.new()
		_silhouette_group.add_child(shape)
		var rect := Rect2()
		for part: Dictionary in GhostBody.body_parts(npc.rig):
			var source: Sprite2D = part.sprite
			var copy := Sprite2D.new()
			copy.texture = source.texture
			copy.centered = source.centered
			copy.offset = source.offset
			copy.flip_h = source.flip_h
			copy.flip_v = source.flip_v
			copy.region_enabled = source.region_enabled
			copy.region_rect = source.region_rect
			copy.self_modulate = Color(1.0, 1.0, 1.0, (part.color as Color).a)  # only its shape counts
			shape.add_child(copy)
			copy.global_transform = source.global_transform
			var bounds: Rect2 = copy.global_transform * copy.get_rect()
			rect = bounds if rect.size == Vector2.ZERO else rect.merge(bounds)
		_silhouettes[npc] = {"shape": shape, "rect": rect, "touch": 0.0, "seed": _rng.randf() * 100.0}


func _clear_silhouettes() -> void:
	for entry: Variant in _silhouettes.values():
		(entry.shape as Node2D).queue_free()
	_silhouettes.clear()


## Each silhouette flickers gently, unevenly, on its own wave.
func _flicker_silhouettes() -> void:
	var s: NavSettings = settings
	for entry: Dictionary in _silhouettes.values():
		var t: float = _time * s.living_flicker_speed + float(entry.seed)
		var wave: float = sin(t * 23.0) * 0.4 + sin(t * 41.0 + 1.3) * 0.35 + sin(t * 9.0 + 2.1) * 0.25
		var dip: float = clampf(wave * 0.5 + 0.5, 0.0, 1.0)
		(entry.shape as Node2D).modulate.a = 1.0 - s.living_flicker * dip


## Near enough, the soul is drawn into the body: control is gone, the souls let go.
func _start_merge() -> void:
	_unfold_clock = INF
	_soul.pose_blend = 0.0
	_merging = true
	_done = true
	_merge_time = 0.0
	_merge_from = _soul.position
	_soul.facing = _body_rig.facing  # the shape it takes faces the body's way
	# The corpse's joint angles, to fold into (as the unfold, in reverse).
	var angles: PackedFloat32Array = []
	for bone: Bone2D in _body_rig._bones:
		angles.append(bone.rotation)
	_soul.pose_angles = angles
	_soul.merge = 0.0
	merging.emit(settings.merge_time)
	for shade: Dictionary in _shades:
		if shade.state == State.GRAB:
			shade.state = State.DAZED
			shade.timer = settings.shake_daze
	_white_layer.visible = true


## Drawn in: it drifts onto the body (eased, hip to hip), its joints bending into the ragdoll's, its
## swimming bends and turn easing out, the screen whitening; at the end, back.
func _merge_step(delta: float) -> void:
	var s: NavSettings = settings
	_merge_time += delta
	var t: float = clampf(_merge_time / maxf(s.merge_time, 0.01), 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, t)
	# Its hip (its origin) onto the corpse's hip, its joints bending into the corpse's.
	var hip: Vector2 = _body_rig._bones[0].global_position if not _body_rig._bones.is_empty() else _body_at
	_soul.position = _merge_from.lerp(hip, eased)
	_soul.velocity = Vector2.ZERO
	_velocity = Vector2.ZERO
	_anchor.global_position = _anchor.global_position.lerp(_soul.position, 1.0 - exp(-4.0 * delta))
	var calm: float = 1.0 - exp(-3.0 * delta)
	_soul.rotation = lerp_angle(_soul.rotation, 0.0, calm)
	_swim_state.heading = _soul.rotation
	for bend: StringName in [&"torso_bend", &"head_bend", &"thigh_bend", &"arm_swing", &"knee_bend", &"leg_split",
			&"knee_split", &"arm_split"]:
		_soul.set(bend, lerpf(float(_soul.get(bend)), 0.0, calm))
	_soul.pose_blend = smoothstep(0.0, 0.85, t)
	_white.color.a = s.merge_white * pow(t, 1.6)
	if t >= 1.0:
		returned.emit(_body_at)


## Waking: the soul takes [param rig]'s shape as it lies dead (each joint bent as the
## corpse's, the joints themselves where the soul's are), facing the corpse's way, to
## unfold from.
func _start_unfold(rig: HumanoidRig) -> void:
	_unfold_clock = INF
	_soul.pose_blend = 0.0
	_soul.pose_angles.clear()
	if rig == null or settings.unfold_time <= 0.0 or rig._bones.is_empty():
		return
	_soul.facing = rig.facing  # (the angles are in the corpse's mirrored space)
	var angles: PackedFloat32Array = []
	for bone: Bone2D in rig._bones:
		angles.append(bone.rotation)
	_soul.pose_angles = angles
	_unfold_clock = 0.0
	_unfold_step(0.0)


## Unfolding: from the corpse's shape (held a moment) into its own floating pose.
func _unfold_step(delta: float) -> void:
	if _unfold_clock == INF:
		return
	var s: NavSettings = settings
	_unfold_clock += delta
	var t: float = clampf((_unfold_clock - s.unfold_hold) / maxf(s.unfold_time, 0.01), 0.0, 1.0)
	if t >= 1.0:
		_unfold_clock = INF
		_soul.pose_blend = 0.0
		return
	_soul.pose_blend = 1.0 - smoothstep(0.0, 1.0, t)


## How far a soul's hips sit from what it holds with its arms stretched out over its head:
## hip to shoulder plus upper arm, forearm and hand (bone lengths, so its pose doesn't matter).
func _arm_stretch(body: GhostBody) -> float:
	var hip: Vector2 = body.get_bone_position(&"Hip")
	var shoulder: Vector2 = body.get_bone_position(&"UpperArmFront")
	var elbow: Vector2 = body.get_bone_position(&"ForearmFront")
	var wrist: Vector2 = body.get_bone_position(&"HandFront")
	return hip.distance_to(shoulder) + shoulder.distance_to(elbow) + elbow.distance_to(wrist) + settings.grip_hand_reach


## Starts the unfold over (from the corpse's shape), e.g. as the screen starts to clear.
func restart_unfold() -> void:
	if not _soul.pose_angles.is_empty() and not _merging:
		_unfold_clock = 0.0
		_unfold_step(0.0)


func _is_unfolding() -> bool:
	return _unfold_clock != INF


## A soul of the slain's chasing speed now: its own (see chase_spread), surging and
## flagging on an uneven wave of its own (chase_surge).
func _shade_speed(shade: Dictionary) -> float:
	var t: float = _time * TAU * float(shade.get("surge_rate", 0.5)) + float(shade.phase)
	var wave: float = sin(t) * 0.6 + sin(t * 2.3 + 1.7) * 0.4
	return float(shade.speed) * (1.0 + settings.chase_surge * wave)


## Where a chasing soul heads: his feet, led by his motion by its own lead time (none for
## some: they come straight at him; up to chase_lead for others, getting ahead of him), and
## pushed across his way by its own side offset (cutting him off). Re-picked every
## chase_lead_repick s; fading to his feet themselves once it is within chase_lead_near px.
func _chase_aim(shade: Dictionary, feet: Vector2, pos: Vector2, delta: float) -> Vector2:
	var s: NavSettings = settings
	var repick: float = float(shade.get("lead_in", 0.0)) - delta
	if repick <= 0.0 or not shade.has("lead"):
		repick = _rng.randf_range(s.chase_lead_repick.x, s.chase_lead_repick.y)
		var direct: bool = _rng.randf() < s.chase_direct_share
		shade["lead"] = 0.0 if direct else _rng.randf_range(0.3, 1.0) * s.chase_lead
		shade["cut"] = 0.0 if direct else _rng.randf_range(-1.0, 1.0) * s.chase_cut
	shade["lead_in"] = repick
	var ahead: Vector2 = (_velocity * float(shade.lead)).limit_length(s.chase_lead_max)
	var across: Vector2 = Vector2(-_velocity.y, _velocity.x).normalized() * float(shade.cut) 		if _velocity.length() > 60.0 else Vector2.ZERO
	var near: float = smoothstep(s.chase_lead_near * 0.5, s.chase_lead_near, pos.distance_to(feet))
	return feet + (ahead + across) * near


## A chasing soul's burst (0 none .. 1 full): counts down to the next, then lasts its
## time (easing off over its last 0.3 s).
func _chase_burst(shade: Dictionary, delta: float) -> float:
	var s: NavSettings = settings
	var left: float = float(shade.get("burst_left", 0.0))
	if left > 0.0:
		left -= delta
	else:
		var wait: float = float(shade.get("burst_in", s.chase_burst_interval.y)) - delta
		if wait <= 0.0:
			wait = _rng.randf_range(s.chase_burst_interval.x, s.chase_burst_interval.y)
			left = _rng.randf_range(s.chase_burst_time.x, s.chase_burst_time.y)
		shade["burst_in"] = wait
	shade["burst_left"] = maxf(left, 0.0)
	return smoothstep(0.0, 0.3, left)


## Nav's current: which way (and how strongly, -1..1 along x) its clouds stream.
func _current() -> Vector2:
	return Vector2(_fog_way, 0.0)


## How far from lost (0..1): 1 free and safe, 0 dragged all the way down.
func get_life() -> float:
	return 1.0 - clampf(_dragged / maxf(settings.drag_depth, 1.0), 0.0, 1.0)


## How full the struggle ring is (0..1).
func get_struggle() -> float:
	return _struggle


func _process(delta: float) -> void:
	if not active:
		return
	_step(delta)
	_silhouette_check -= delta
	if _silhouette_check <= 0.0:
		_silhouette_check = 0.5
		_sync_silhouettes()
	_flicker_silhouettes()
	_soul.update(delta)
	for shade: Dictionary in _shades:
		var body: GhostBody = shade.body
		if body.visible:
			body.update(delta, float(shade.shown))
	# Nav's hue drifts; every soul takes it, at its place on screen.
	_update_hue()
	var tint: Color = _soul_tint(_soul.global_position)
	_soul.set_tint(tint)
	# Faster, fainter, flickering unevenly.
	var fast: float = clampf((_soul.velocity.length() - settings.fly_speed * 0.3) / maxf(settings.sprint_speed - settings.fly_speed * 0.3, 1.0), 0.0, 1.0)
	var flicker: float = (sin(_time * 7.3) * 0.5 + sin(_time * 12.9 + 1.7) * 0.3 + sin(_time * 3.1 + 4.2) * 0.2) * 0.5 + 0.5
	var thin: float = lerpf(1.0, settings.fast_alpha, fast) * (1.0 - settings.fast_flicker * fast * flicker)
	_soul.set_strength(settings.soul_alpha * thin)
	_soul.set_aura(settings.soul_aura, settings.soul_aura_radius, tint.lerp(Color.WHITE, 0.4))
	for shade: Dictionary in _shades:
		var body: GhostBody = shade.body
		if body.visible:
			body.set_tint(_soul_tint(body.global_position))
	# The body glows and pulses, its halo growing as the soul nears; the pointer shows
	# where it is while off screen, and the words over it while on.
	var pulse: float = 0.5 + 0.5 * sin(_time * TAU / maxf(settings.body_pulse, 0.1))
	var distance: float = _soul_center().distance_to(_body_at)
	_marker.modulate = Color(1.0, 1.0, 1.0, 0.35 + 0.25 * pulse)
	_marker.scale = Vector2.ONE * (1.6 + 0.25 * pulse)
	_body_material.set_shader_parameter(&"pulse", pulse)
	_follow_body()
	var near: float = 1.0 - clampf(distance / maxf(settings.halo_reach, 1.0), 0.0, 1.0)
	_halo.position = _body_at
	_halo.scale = Vector2.ONE * settings.halo_radius * 2.0 / 256.0
	# The halo breathes with the pulse and wavers on its own uneven waves (strength and size).
	var waver: float = 0.5 + 0.3 * sin(_time * 1.7 + 0.6) + 0.2 * sin(_time * 4.1 + 2.3)
	var swell: float = 1.0 + settings.halo_waver * (0.6 * pulse + 0.4 * sin(_time * 0.9 + 1.4) - 0.3)
	_halo.scale *= swell
	_halo.modulate = Color(1.0, 1.0, 1.0, settings.halo_alpha * near * near
		* lerpf(1.0 - settings.halo_waver * 2.0, 1.0, 0.5 * pulse + 0.5 * waver))
	_update_body_glow(delta)
	var to_screen: Transform2D = _soul_layer.get_viewport().get_canvas_transform()
	# The living: a faint dark fill; the noise pinned to the world.
	_living_material.set_shader_parameter(&"fill", settings.living_color)
	_living_material.set_shader_parameter(&"scale", to_screen.get_scale().x)
	_living_material.set_shader_parameter(&"origin", to_screen.origin)
	# The near motes are in screen space on a layer that follows the camera: undo it.
	_front_motes.transform = to_screen.affine_inverse()
	# Swimming through the motes behind it, the soul stirs them.
	_motes.stir(to_screen * _soul_center(), to_screen.basis_xform(_soul.velocity), settings.stir_radius,
		settings.stir_share, delta)
	_pointer.point_at(to_screen * _body_at, distance, _body_screen_rect(to_screen))
	# Dragged down: darker and greyer the nearer he is to lost, back as the drag eases.
	_grip_effect = lerpf(_grip_effect, 1.0 - get_life(), 1.0 - exp(-4.0 * delta))
	_post_layer.visible = _grip_effect > 0.002
	_post_material.set_shader_parameter(&"grip", _grip_effect)
	_post_material.set_shader_parameter(&"dim", settings.grip_dim)
	_post_material.set_shader_parameter(&"edge", settings.grip_edge)
	_post_material.set_shader_parameter(&"mono", settings.grip_mono)
	# The struggle ring around the soul (with its words) while held, popping on each press.
	var held: bool = get_grip_count() > 0 and not _done
	_ring_alpha = move_toward(_ring_alpha, 1.0 if held else 0.0, settings.ring_fade * delta)
	_ring_pop = move_toward(_ring_pop, 0.0, settings.ring_pop_decay * delta * maxf(_ring_pop, 0.15))
	_update_release_glow(delta)
	_update_pulse_and_jitter(delta)
	_update_screams(delta)
	var zoom: float = to_screen.get_scale().x
	var pop: float = sin(minf(_ring_pop, 1.0) * PI * 0.5)  # (eased: a quick swell, a soft settle)
	# (Where he'd be without the wiggles' jerks: only he moves with them, not the ring.)
	_pointer.ring_at(to_screen * (_soul_center() - _wiggle_applied), settings.ring_radius * zoom * (1.0 + settings.ring_pop * pop),
		_struggle, _ring_alpha, settings.grip_text, roundi(float(settings.grip_text_size) * zoom),
		settings.ring_width, pop, settings.grip_subtext,
		roundi(float(settings.grip_subtext_size) * zoom))
	if held:
		_held_fade = maxf(_held_fade, smoothstep(0.0, 1.0, _held_time / maxf(settings.grip_text_fade, 0.01)))
	else:
		_held_fade = move_toward(_held_fade, 0.0, settings.grip_text_revert * delta)
	_pointer.held_fade = _held_fade
	# The dash's cooldown ring: while it comes back (not while held: the struggle ring shows).
	var cooling: bool = _dash_cooldown > 0.0 and not held and not _done
	_dash_ring = move_toward(_dash_ring, 1.0 if cooling else 0.0, settings.dash_ring_fade * delta)
	_pointer.cooldown_at(to_screen * (_soul_center() - _wiggle_applied), settings.dash_ring_radius * zoom,
		1.0 - _dash_cooldown / maxf(settings.dash_cooldown, 0.01), _dash_ring, settings.dash_ring_width)
	_drift(delta)


## Nav's mood: drifting between neutral, bluish and purplish (the look's tint, before its
## top-to-bottom grade).
func _update_hue() -> void:
	var s: NavSettings = settings
	var a: float = _time * s.hue_speed * TAU
	var blue: float = 0.5 + 0.5 * sin(a)
	var purple: float = 0.5 + 0.5 * sin(a * 0.71 + 2.1)
	_hue = s.hue_neutral.lerp(s.hue_blue, blue * s.hue_shift * 0.7).lerp(s.hue_purple, purple * s.hue_shift * 0.55)
	_look_material.set_shader_parameter(&"mood", _hue)
	_look_material.set_shader_parameter(&"blue_tint", s.hue_blue)
	_look_material.set_shader_parameter(&"purple_tint", s.hue_purple)
	_look_material.set_shader_parameter(&"gradient", s.hue_gradient)


## A soul's tint at [param at] (global): Nav's hue there (graded as the look grades it by
## screen height), brightened to full and paled (soul_pale).
func _soul_tint(at: Vector2) -> Color:
	var s: NavSettings = settings
	var viewport: Viewport = _soul_layer.get_viewport()
	var y: float = clampf((viewport.get_canvas_transform() * at).y / maxf(viewport.get_visible_rect().size.y, 1.0), 0.0, 1.0)
	var graded: Color = s.hue_blue.lerp(s.hue_purple, smoothstep(0.0, 1.0, y))
	var hue: Color = _hue.lerp(graded, s.hue_gradient)
	var top: float = maxf(maxf(hue.r, hue.g), maxf(hue.b, 0.01))
	var full := Color(hue.r / top, hue.g / top, hue.b / top) * 0.92
	return full.lerp(Color.WHITE, s.soul_pale)


## Shows [param rig]'s body glowing over Nav (copies of its sprites, following them), or
## (null) none.
## His body's faint rays (two layers turning slowly, opposite ways, each wavering in
## strength and size on its own uneven waves) and its steady bokeh and motes.
func _update_body_glow(delta: float) -> void:
	var s: NavSettings = settings
	var shown: bool = _body_rig != null and active
	var tint: Color = _soul_tint(_body_at).lightened(0.4)
	_body_glow.glow(shown, _body_at, tint, s, _current())
	_body_motes.gravity = Vector2(_current().x * s.body_mote_current, -20.0)
	_update_body_flare(shown, tint)
	for i: int in _body_rays.size():
		var rays: Sprite2D = _body_rays[i]
		rays.visible = shown
		if not shown:
			continue
		var t: float = _time * (0.7 + 0.45 * float(i)) + float(i) * 2.1
		var waver: float = 0.5 + 0.3 * sin(t * 1.3) + 0.2 * sin(t * 2.9 + 1.1)
		rays.global_position = _body_at
		rays.rotation += s.body_rays_turn * (1.0 if i == 0 else -0.6) * (0.8 + 0.4 * sin(t * 0.5)) * delta
		rays.scale = Vector2.ONE * s.body_rays_radius * 2.0 / float(RAYS_SIZE) * (0.92 + 0.1 * sin(t * 0.8 + 0.4))
		rays.modulate = Color(tint, s.body_rays_alpha * lerpf(0.55, 1.0, waver))


## The body's faint lens flare: a thin streak through it and a small star on it, and a
## few faint rings along the line from it through the middle of the screen (opposite it,
## as a lens's ghosts), breathing with its pulse.
func _update_body_flare(shown: bool, tint: Color) -> void:
	var s: NavSettings = settings
	for part: Sprite2D in _flare:
		part.visible = shown
	if not shown:
		return
	var breathe: float = 0.8 + 0.2 * sin(_time * TAU / maxf(s.body_pulse, 0.1))
	var a: float = s.body_flare_alpha * breathe
	var to_screen: Transform2D = _soul_layer.get_viewport().get_canvas_transform()
	var middle: Vector2 = to_screen.affine_inverse() * (_soul_layer.get_viewport().get_visible_rect().size * 0.5)
	var streak: Sprite2D = _flare[0]
	streak.global_position = _body_at
	streak.scale = Vector2(s.body_flare_length, s.body_flare_height) / 256.0 * (0.9 + 0.1 * breathe)
	streak.modulate = Color(tint, a)
	var star: Sprite2D = _flare[1]
	star.global_position = _body_at
	star.scale = Vector2.ONE * 90.0 / 256.0
	star.modulate = Color(tint.lerp(Color.WHITE, 0.5), a * 1.4)
	# The rings: at shares of the way from the body through the middle and beyond.
	var shares: Array[float] = [0.55, 1.3, 1.75]
	var sizes: Array[float] = [70.0, 130.0, 46.0]
	for i: int in 3:
		var ring: Sprite2D = _flare[2 + i]
		ring.global_position = _body_at.lerp(middle, shares[i])
		ring.scale = Vector2.ONE * sizes[i] * 2.0 / 128.0
		ring.modulate = Color(tint, a * 0.35)


## A faint ring with a soft inside: a lens ghost (128 px, made once).
static func _ring_texture() -> Texture2D:
	if _ring_cache != null:
		return _ring_cache
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.75, 0.9, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_ring_cache = texture
	return texture


static var _ring_cache: Texture2D


func _show_body(rig: HumanoidRig) -> void:
	for entry: Dictionary in _body_copies:
		(entry.copy as Sprite2D).queue_free()
	_body_copies.clear()
	_body_motes.emitting = false
	_halo.visible = rig != null
	_body_rig = rig
	if rig == null:
		return
	for part: Dictionary in GhostBody.body_parts(rig):
		var source: Sprite2D = part.sprite
		var copy := Sprite2D.new()
		copy.texture = source.texture
		copy.centered = source.centered
		copy.offset = source.offset
		copy.flip_h = source.flip_h
		copy.flip_v = source.flip_v
		copy.region_enabled = source.region_enabled
		copy.region_rect = source.region_rect
		copy.self_modulate = part.color
		_body_group.add_child(copy)
		_body_copies.append({"copy": copy, "source": source})
	_follow_body()
	_body_motes.global_position = _body_at
	_body_motes.restart()
	_body_motes.emitting = true


## The body's bounds on screen (its glowing copies' rects), or an empty rect.
func _body_screen_rect(to_screen: Transform2D) -> Rect2:
	var rect := Rect2()
	for entry: Dictionary in _body_copies:
		var copy: Sprite2D = entry.copy
		var bounds: Rect2 = to_screen * (copy.global_transform * copy.get_rect())
		rect = bounds if not rect.has_area() else rect.merge(bounds)
	return rect


func _follow_body() -> void:
	for entry: Dictionary in _body_copies:
		var source: Sprite2D = entry.source
		if is_instance_valid(source):
			(entry.copy as Sprite2D).global_transform = source.global_transform


## Small white specks rising off the body, as off a heart (Pickup's rising dots).
func _make_body_motes() -> CPUParticles2D:
	var s: NavSettings = settings
	var motes := CPUParticles2D.new()
	motes.name = "BodyMotes"
	motes.texture = Pickup.dot_texture()
	motes.local_coords = false
	motes.emitting = false
	motes.amount = s.body_motes
	motes.lifetime = s.body_mote_life
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(70.0, 28.0)
	motes.direction = Vector2.UP
	motes.spread = 18.0
	motes.gravity = Vector2(0.0, -20.0)
	motes.initial_velocity_min = s.body_mote_speed.x
	motes.initial_velocity_max = s.body_mote_speed.y
	motes.scale_amount_min = s.body_mote_size.x
	motes.scale_amount_max = s.body_mote_size.y
	var fade := Gradient.new()  # fading in, then out
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	motes.color_ramp = fade
	motes.z_index = 2
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	motes.material = add
	return motes


## A wide soft glow, falling off roughly like a gaussian (256 px).
static func _soft_texture() -> Texture2D:
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i: int in 9:
		var r: float = float(i) / 8.0
		offsets.append(r)
		colors.append(Color(1, 1, 1, exp(-r * r * 4.5) * (1.0 - r)))
	gradient.offsets = offsets
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## The clouds and motes stream away from the body (screen x), slowing, stopping and
## turning round once it is passed.
func _drift(delta: float) -> void:
	_steer_drift(delta)


func _steer_drift(delta: float) -> void:
	var away: float = -signf(_body_at.x - _soul_center().x)
	if away == 0.0:
		away = _fog_way
	_fog_way = move_toward(_fog_way, away, settings.cloud_turn * delta) if delta > 0.0 else away
	for clouds: SkyClouds in [_back_clouds, _front_clouds]:
		clouds.calm_direction = signf(_fog_way) if _fog_way != 0.0 else 1.0
		clouds.calm_force = maxf(absf(_fog_way), 0.001)
	_motes.direction = _fog_way
	_front_motes.direction = _fog_way


func _set_drifting(on: bool) -> void:
	var mode: ProcessMode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_back_clouds.process_mode = mode
	_front_clouds.process_mode = mode
	_motes.process_mode = mode
	_front_motes.process_mode = mode


## Nav's clouds: the overworld's SkyClouds, thick, varied in opacity and quick, streaming
## the way NavRealm steers them ([param front]: the big near ones over the world).
func _make_clouds(front: bool) -> SkyClouds:
	var s: NavSettings = settings
	var clouds := SkyClouds.new()
	clouds.name = "FrontClouds" if front else "BackClouds"
	clouds.textures = cloud_textures
	clouds.day_opacity = 1.0
	clouds.night_opacity = 1.0
	clouds.speed_spread = Vector2(0.85, 1.15)
	clouds.speed_wobble = 0.1
	clouds.follow_flow = true
	if front:
		clouds.max_clouds = s.front_cloud_count
		clouds.start_clouds = Vector2i(maxi(s.front_cloud_count - 3, 1), s.front_cloud_count)
		clouds.interval = Vector2(0.8, 2.4)
		clouds.scale_range = Vector2(1.3, 2.4)
		clouds.opacity_range = s.front_cloud_opacity
		clouds.opacity_jitter = s.cloud_opacity_jitter
		clouds.blur = 9.0
		clouds.height_range = Vector2(0.0, 1.0)
		clouds.fade_time = 1.2
		clouds.speed_range = s.front_cloud_speed
		clouds.parallax_range = Vector2(0.3, 0.45)
	else:
		clouds.max_clouds = s.back_cloud_count
		clouds.start_clouds = Vector2i(maxi(s.back_cloud_count - 4, 1), s.back_cloud_count)
		clouds.interval = Vector2(0.5, 1.6)
		clouds.scale_range = Vector2(0.55, 1.3)
		clouds.opacity_range = s.back_cloud_opacity
		clouds.opacity_jitter = s.cloud_opacity_jitter
		clouds.blur = 5.0
		clouds.height_range = Vector2(-0.05, 1.0)
		clouds.fade_time = 1.5
		clouds.speed_range = s.back_cloud_speed
		clouds.parallax_range = Vector2(0.08, 0.2)
	return clouds


# --- The player's soul ---------------------------------------------------------------

func _move_soul(delta: float, holding: int) -> void:
	var s: NavSettings = settings
	var wanted := Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"fly_up", &"fly_down"))
	if _is_unfolding():
		wanted = Vector2.ZERO  # still in the corpse's shape: no moving yet
	if wanted.length() > 1.0:
		wanted = wanted.normalized()
	var can_act: bool = not _done and not _is_unfolding()
	# Held: each swing of the mouse fills the ring (and jerks him about).
	_wiggle(delta, can_act and holding > 0)
	holding = get_grip_count()  # (a swing may have thrown them all off)
	holding = mini(holding, maxi(s.max_counted_souls, 1))  # (never more than this many count)
	var share: float = 1.0 if holding == 0 else maxf(1.0 - s.first_soul_slow - s.slow_per_soul * float(holding - 1),
		s.min_speed_share)
	var top_speed: float = s.sprint_speed if Input.is_action_pressed(&"run") else s.fly_speed
	# Dashing: a burst of speed, then a cooldown (free only).
	_dash_left = maxf(_dash_left - delta, 0.0)
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	_dash_haze = move_toward(_dash_haze, 0.0, s.dash_haze_fade * delta) if _dash_left <= 0.0 else 1.0
	if Input.is_action_just_pressed(&"nav_dash") and can_act and holding == 0 and _dash_cooldown <= 0.0:
		_dash(wanted)
	var pull: float = 0.0
	if holding > 0:
		# Held by the legs: dragged down, still flying, but slower the more hold on.
		pull = s.drag_speed + s.drag_per_soul * float(holding - 1)
		_velocity = _velocity.move_toward(wanted * top_speed * share + Vector2(0.0, pull), s.fly_accel * delta)
	else:
		# Pushing, it gets up to speed quickly; let go, it drifts on a little.
		var rate: float = s.fly_accel if wanted != Vector2.ZERO else s.drift_decel
		if _dash_left > 0.0:
			# Dashing: holding its speed, bending a little toward where he steers.
			var way: Vector2 = _velocity.normalized().slerp(wanted, minf(2.0 * delta, 1.0)) if wanted != Vector2.ZERO else _velocity.normalized()
			_velocity = way.normalized() * maxf(_velocity.length(), s.dash_speed)
		else:
			_velocity = _velocity.move_toward(wanted * top_speed * share, rate * delta)
	# Held, the drag adds up and the ring slowly empties; free, the drag eases off.
	if holding > 0 and not _was_held:
		_struggle = 0.0
		_held_time = 0.0
		_wiggle_dir = Vector2.ZERO
		_wiggle_run = Vector2.ZERO
		gripped.emit()
	if holding > 0:
		_held_time += delta
	_was_held = holding > 0
	if holding > 0:
		_dragged += pull * delta
		_struggle = maxf(_struggle - s.struggle_decay * float(holding) * delta, 0.0)
	else:
		_dragged = maxf(_dragged - s.drag_recover * delta, 0.0)
		if _ring_alpha <= 0.0:
			_struggle = 0.0
	# Nearing the top or bottom limit it slows smoothly (its speed toward one shrinks with
	# the distance), so it eases up to it rather than stopping dead. (Dragged, the souls
	# pull it past the bottom one.)
	var y: float = _soul.position.y
	if _velocity.y < 0.0:
		_velocity.y = maxf(_velocity.y, -maxf(y - top_limit, 0.0) * s.fly_edge_ease)
	elif _velocity.y > 0.0 and holding == 0:
		_velocity.y = minf(_velocity.y, maxf(bottom_limit - y, 0.0) * s.fly_edge_ease)
	var at: Vector2 = _soul.position + _velocity * delta
	# Freed too low: eased back up to the middle-ish height (until there, or held again).
	if not is_nan(_recenter_y):
		# Done once there, if held again, if he steers downward himself, or after a while
		# (it used to hold him above that height until he got there).
		_recenter_time += delta
		if holding > 0 or at.y <= _recenter_y + 6.0 or wanted.y > 0.1 or _recenter_time > s.release_recenter_max_time:
			_recenter_y = NAN
		else:
			at.y = lerpf(at.y, _recenter_y, 1.0 - exp(-s.release_recenter_rate * delta))
	_soul.velocity = _velocity
	# It keeps within the world's height (eased back if it is below it, once free).
	at.y = maxf(at.y, top_limit)
	if at.y > bottom_limit and holding == 0:
		at.y = maxf(move_toward(at.y, bottom_limit, 400.0 * delta), bottom_limit)
	# Jerked back and forth by the shakes, only a little as a whole (only what changed since
	# last frame; the rest swings his legs, see _swim_player).
	var jerk: Vector2 = _wiggle_offset * s.wiggle_body_share
	at += jerk - _wiggle_applied
	_wiggle_applied = jerk
	_soul.position = at
	_anchor.global_position = _anchor.global_position.lerp(at, 1.0 - exp(-5.0 * delta))
	_update_view_zoom(delta)
	_swim_player(delta)
	_spin_soul(delta)
	_trail.track(_feet_of(_soul), _velocity, _soul_tint(at).lightened(0.3), s, _current(), _dash_haze)


## The player's soul swims toward the mouse (see _swim): it faces the cursor's side and
## points its head at it.
func _swim_player(delta: float) -> void:
	var s: NavSettings = settings
	# From its middle as if upright: the rotated middle would move as it turns toward the
	# cursor, and turn it again (a jitter with the cursor near).
	var middle: Vector2 = _soul.global_position + Vector2(0.0, lerpf(_soul.top, _soul.bottom, 0.4) * absf(_soul.global_scale.y))
	var to_cursor: Vector2 = _cursor() - middle
	var distance: float = to_cursor.length()
	# (Held, he looks about on his own: see below.)
	if absf(to_cursor.x) > s.face_margin and distance > s.aim_dead_zone and not _is_unfolding() and get_grip_count() == 0:
		_soul.facing = 1 if to_cursor.x > 0.0 else -1
	var pull: float = smoothstep(s.aim_dead_zone, s.aim_full, distance)
	var held: bool = get_grip_count() > 0 and not _done and not _is_unfolding()
	_flail = move_toward(_flail, 1.0 if held else 0.0, s.flail_blend * delta)
	if _flail <= 0.0:
		_swim(_soul, _swim_state, to_cursor, _velocity.length(), delta, true, pull)
		return
	# Held: upright (pulled down by the legs, reaching up), not turning after the cursor;
	# looking back and forth at random and thrashing his arms.
	_flail_time += delta
	_look_timer -= delta
	if held and _look_timer <= 0.0:
		_look_timer = _rng.randf_range(s.look_turn_time.x, s.look_turn_time.y)
		if _rng.randf() < 0.75:
			_soul.facing = -_soul.facing
		_look_head = _rng.randf_range(-s.flail_head, s.flail_head)
	var toward: Vector2 = to_cursor.lerp(Vector2(_wiggle_offset.x * 0.5, -200.0), _flail)
	_swim(_soul, _swim_state, toward, _velocity.length(), delta, true, lerpf(pull, 1.0, _flail))
	var t: float = _flail_time * TAU * s.flail_rate
	var thrash: float = sin(t) * 0.7 + sin(t * 1.9 + 1.3) * 0.3
	# Arms up over his head, thrashing there.
	_soul.arm_swing = lerpf(_soul.arm_swing, s.flail_arm_raise + thrash * s.flail_arms, _flail)
	_soul.arm_split = lerpf(_soul.arm_split, sin(t * 1.4 + 2.0) * s.flail_split, _flail)
	_soul.head_bend = lerpf(_soul.head_bend, _look_head + 0.15 * sin(t * 0.7), _flail)
	# The shakes swing his waist and legs (his feet going the way he is shaken, the knees
	# trailing), his chest barely.
	var side: float = float(_soul.facing)
	var leg_swing: float = -side * _wiggle_offset.x * s.wiggle_leg_bend * _flail
	_soul.thigh_bend += leg_swing
	_soul.knee_bend += absf(leg_swing) * 0.4
	_soul.torso_bend += side * _wiggle_offset.x * 0.0025 * _flail


static func _new_swim() -> Dictionary:
	return {"heading": 0.0, "legs": 0.0, "arms": 0.0, "phase": 0.0, "rock": 0.0, "time": 0.0,
		"seed": randf() * 100.0}


## Swimming (every soul in Nav): [param body] turns so its head points along
## [param toward] (fully while moving, idle_tilt of the way while hovering), the chest and
## head leading the turn, the legs and arms following more slowly; moving, its chest and
## head sway (the legs only trail). [param state]: its own (see _new_swim); [param speed]
## px/s. [param aim_pull] (0..1): how much it turns toward [param toward] at all. Set its
## facing first.
func _swim(body: GhostBody, state: Dictionary, toward: Vector2, speed: float, delta: float,
		upright_when_still: bool = false, aim_pull: float = 1.0) -> void:
	var s: NavSettings = settings
	var moving: float = clampf(speed / maxf(s.fly_speed, 1.0), 0.0, 1.0)
	var fast: float = clampf(speed / maxf(s.fly_speed, 1.0), 0.0, 1.6)
	# The rotation that points its head (local up) along toward.
	var aim: float = wrapf(toward.angle() + PI * 0.5, -PI, PI) if toward.length() > 30.0 else 0.0
	var idle: float = 0.0 if upright_when_still else s.idle_tilt
	var target: float = aim * lerpf(idle, 1.0, moving) * aim_pull
	# (Stopping, the player's soul floats back upright slowly.)
	var turn: float = lerpf(s.upright_turn, s.body_turn, moving) if upright_when_still else s.body_turn
	var heading: float = lerp_angle(float(state.heading), target, 1.0 - exp(-turn * delta))
	# Treading water: still, it rocks gently and its legs sway after it.
	var still: float = (1.0 - smoothstep(0.0, 0.35, moving)) if upright_when_still else 0.0
	var rock: float = float(state.get("rock", 0.0)) + delta * TAU * s.rock_rate
	state["rock"] = rock
	var legs: float = lerp_angle(float(state.legs), heading, 1.0 - exp(-s.legs_follow * delta))
	var arms: float = lerp_angle(float(state.arms), heading, 1.0 - exp(-s.arms_follow * delta))
	var phase: float = float(state.phase) + delta * TAU * s.stroke_rate * (0.25 + 0.75 * fast)
	state.heading = heading
	state.legs = legs
	state.arms = arms
	state.phase = phase
	body.rotation = heading + sin(rock) * s.rock_angle * still
	# Turns are world angles; the bends are in rig space, which a left-facing body mirrors.
	var side: float = float(body.facing)
	var ahead: float = clampf(angle_difference(heading, target), -0.8, 0.8)
	var legs_behind: float = clampf(angle_difference(heading, legs), -0.9, 0.9)
	var arms_behind: float = clampf(angle_difference(heading, arms), -1.2, 1.2)
	var wave: float = s.undulation * fast
	body.torso_bend = side * ahead * s.chest_lead + wave * sin(phase)
	# The head leads the turn and, swimming, lifts to look where it goes.
	body.head_bend = side * ahead * s.head_lead - 0.3 * moving + wave * 0.6 * sin(phase + 0.8)
	# The legs trail and, swimming, sway like a fish's tail, the knees bending back with it.
	body.thigh_bend = side * legs_behind + sin(rock - 1.2) * s.fishtail * still + sin(phase - 1.1) * s.swim_thigh_wave * fast
	body.knee_bend = sin(rock - 2.0) * s.fishtail * 0.6 * still + (0.5 + 0.5 * sin(phase - 1.9)) * s.swim_knee * minf(fast, 1.0)
	body.arm_swing = -side * arms_behind
	# Front and back limbs a little apart, by an amount drifting at random (its own).
	var time: float = float(state.get("time", 0.0)) + delta
	state["time"] = time
	var seed: float = float(state.get("seed", 0.0))
	var w: float = time * TAU * s.limb_split_rate
	body.leg_split = s.limb_split_legs * (sin(w + seed) * 0.6 + sin(w * 1.7 + seed * 2.3) * 0.4)
	body.knee_split = s.limb_split_legs * 0.6 * sin(w * 1.3 + seed * 3.1)
	body.arm_split = s.limb_split_arms * (sin(w * 0.8 + seed * 1.3) * 0.6 + sin(w * 2.1 + seed * 0.7) * 0.4)


## The mouse in the world (global).
func _cursor() -> Vector2:
	var viewport: Viewport = _soul.get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport.get_mouse_position()


## Follows the cursor (screen px) each frame. While [param held]: every time it turns back
## on an axis after going at least wiggle_swing_min px one way, that swing counts
## (_struggle_press, by its length); and the soul is jerked along with its movement. Free,
## the jerk eases away.
func _wiggle(delta: float, held: bool) -> void:
	var viewport: Viewport = _soul.get_viewport()
	var mouse: Vector2 = viewport.get_mouse_position()
	var moved: Vector2 = Vector2.ZERO if is_nan(_wiggle_last.x) else mouse - _wiggle_last
	_wiggle_last = mouse
	_wiggle_step(moved, delta, held, maxf(viewport.get_canvas_transform().get_scale().x, 0.01))


## One frame of wiggling: the cursor moved [param moved] screen px (the view at
## [param zoom]).
func _wiggle_step(moved: Vector2, delta: float, held: bool, zoom: float) -> void:
	var s: NavSettings = settings
	if held:
		for axis: int in 2:
			var step: float = moved[axis]
			if absf(step) < 0.5:
				continue
			var way: float = signf(step)
			if way != _wiggle_dir[axis]:
				if _wiggle_dir[axis] != 0.0 and _wiggle_run[axis] >= s.wiggle_swing_min:
					_struggle_press(minf(_wiggle_run[axis] / maxf(s.wiggle_swing_full, 1.0), s.wiggle_gain_cap))
				_wiggle_dir[axis] = way
				_wiggle_run[axis] = 0.0
			_wiggle_run[axis] += absf(step)
		_wiggle_offset += moved * s.wiggle_follow / zoom
		_wiggle_offset = _wiggle_offset.limit_length(s.wiggle_max)
	_wiggle_offset = _wiggle_offset.lerp(Vector2.ZERO, 1.0 - exp(-s.wiggle_return * delta))


## A swing of the mouse while held ([param strength]: its length against
## wiggle_swing_full): the ring fills by that much of struggle_gain and pops; full, he
## breaks free.
func _struggle_press(strength: float = 1.0) -> void:
	_struggle = minf(_struggle + settings.struggle_gain * strength, 1.0)
	_ring_pop = 1.0
	if _struggle >= 1.0:
		_break_free()


## Every soul holding on is thrown off: flung away from him, dazed.
func _break_free() -> void:
	var center: Vector2 = _soul_center()
	for shade: Dictionary in _shades:
		if shade.state != State.GRAB:
			continue
		var away: Vector2 = ((shade.pos as Vector2) - center).normalized()
		if away == Vector2.ZERO:
			away = Vector2.DOWN
		shade.vel = away.rotated(_rng.randf_range(-settings.shake_scatter, settings.shake_scatter)) \
			* settings.shake_speed * _rng.randf_range(0.8, 1.2)
		shade.state = State.DAZED
		shade.timer = settings.shake_daze
	_struggle = 1.0  # (shown full as the ring fades out)
	_velocity.y = minf(_velocity.y, 0.0)
	# Free: the drag is gone at once (the screen's colour comes back) and a flash of light.
	_dragged = 0.0
	_release_time = 0.0
	_pulse(settings.release_pulse_strength, settings.release_pulse_time)
	_trail.burst(_soul_center(), _soul_tint(_soul.position).lightened(0.4), settings, _current())
	# He tumbles free: flips (backwards, as he faces), slowing as they end.
	_spin_time = 0.0
	_spin_way = -float(_soul.facing)
	_rays_spin = _spin_way  # the rays turn with his flips
	_soul.pose_angles = _curl_angles()
	_soul.pose_blend = 1.0
	_rays.rotation = _rng.randf() * TAU
	# Too low to go on: he is carried back up toward the middle of his flying range.
	var low: float = lerpf(top_limit, bottom_limit, settings.release_low_share)
	if is_finite(top_limit) and is_finite(bottom_limit) and _soul.position.y > low:
		_recenter_y = lerpf(top_limit, bottom_limit, settings.release_recenter_share)
		_recenter_time = 0.0


## A dash: a burst to dash_speed along [param wanted] (where he steers), else toward the
## cursor, else the way he faces; a spray of light and a thicker haze; the cooldown starts.
func _dash(wanted: Vector2) -> void:
	var s: NavSettings = settings
	var way: Vector2 = wanted
	if way == Vector2.ZERO:
		var to_cursor: Vector2 = _cursor() - _soul_center()
		way = to_cursor if to_cursor.length() > s.aim_dead_zone else Vector2(float(_soul.facing), 0.0)
	way = way.normalized()
	_velocity = way * maxf(s.dash_speed, _velocity.dot(way))
	_dash_left = s.dash_time
	_dash_cooldown = s.dash_cooldown
	_dash_haze = 1.0
	_trail.burst(_feet_of(_soul), _soul_tint(_soul.position).lightened(0.4), s, _current(), s.dash_burst)


## The middle of the soul's body (global).
func _soul_center() -> Vector2:
	return _soul.to_global(Vector2(0.0, lerpf(_soul.top, _soul.bottom, 0.4)))


# --- The souls of the slain ----------------------------------------------------------

func _move_shades(delta: float) -> void:
	var s: NavSettings = settings
	var center: Vector2 = _soul_center()
	# Those holding on hang from the soul's feet, trailing on along its legs' line, each
	# at its own angle (a fan, so they don't stack).
	var hip: Vector2 = _soul.global_position
	var soul_turn: float = float(_swim_state.heading)
	var feet: Vector2 = hip + (_soul.to_global(Vector2(0.0, _soul.bottom * 0.92)) - hip) 			.rotated(angle_difference(soul_turn, float(_swim_state.legs)))
	var trail: Vector2 = (feet - hip).normalized() if feet.distance_to(hip) > 1.0 else Vector2.DOWN
	# (The whole jerk swings them: his body takes only a share of it, his legs the rest.)
	var pivot_accel: Vector2 = _pivot_accel(hip + _wiggle_offset - _wiggle_applied, delta)
	var slot: int = 0
	for shade: Dictionary in _shades:
		if shade.state == State.GRAB:
			shade["slot"] = slot
			slot += 1
	for shade: Dictionary in _shades:
		var body: GhostBody = shade.body
		var pos: Vector2 = shade.pos
		# Far off, the idle stay hidden and still; once on his trail, they never stop.
		var hunting_now: bool = shade.state != State.HOVER and shade.state != State.RETURN
		var near: bool = absf(pos.x - center.x) < s.active_distance or hunting_now
		body.visible = near
		if not near:
			continue
		shade.shown = minf(float(shade.shown) + delta / 0.8, 1.0)
		# They are after his feet, not the rest of him: chasing, lunging and grabbing all
		# aim there.
		var to_soul: Vector2 = feet - pos
		var distance: float = to_soul.length()
		var vel: Vector2 = shade.vel
		shade.timer = float(shade.timer) - delta
		match shade.state:
			State.HOVER, State.RETURN:
				var t: float = _time * 0.6 + float(shade.phase)
				var spot: Vector2 = (shade.home as Vector2) + Vector2(sin(t) * s.hover_radius, sin(t * 1.3) * s.hover_radius * 0.4)
				vel = vel.move_toward((spot - pos).limit_length(1.0) * minf((spot - pos).length() * 2.0, 120.0), 300.0 * delta)
				if distance < s.notice_distance and not _done:
					if _on_screen(pos, 60.0):
						shade.state = State.NOTICE
						shade.timer = _rng.randf() * s.notice_delay
					else:
						# Still out of view: it is already on its way when it comes in.
						shade.state = State.CHASE
						vel = to_soul.normalized() * _shade_speed(shade)
			State.NOTICE:
				vel = vel.move_toward(Vector2.ZERO, 300.0 * delta)
				if shade.timer <= 0.0:
					shade.state = State.CHASE
			State.CHASE:
				# Steering turns only so fast, so dodged it carries on a moment and swings
				# round (the player can juke it); a sharp turn slows it to pivot.
				# Each heads for its own idea of where he'll be: some straight at him, some
				# cutting ahead of him or across his way (_chase_aim).
				var aim: Vector2 = _chase_aim(shade, feet, pos, delta) - pos
				var weave := Vector2(-aim.y, aim.x).normalized() * sin(_time * 2.2 + float(shade.phase)) * 0.35
				var want: Vector2 = (aim.normalized() + weave).normalized()
				var speed: float = vel.length()
				var heading: Vector2 = vel / speed if speed > 5.0 else want
				var off: float = heading.angle_to(want)
				# Close to him they zero in: turning harder and keeping up with him.
				var close: float = 1.0 - smoothstep(s.chase_lead_near * 0.5, s.chase_lead_near, distance)
				var turn: float = s.chase_turn * lerpf(1.0, s.chase_turn_near, close)
				heading = heading.rotated(clampf(off, -turn * delta, turn * delta))
				var own: float = lerpf(_shade_speed(shade), maxf(_shade_speed(shade), _velocity.length() * s.chase_near_match), close)
				var goal: float = own * lerpf(1.0, s.pivot_slow, smoothstep(0.9, 2.4, absf(off)) * (1.0 - close))
				# Now and then a sudden burst after him (easing off at its end).
				var burst: float = _chase_burst(shade, delta)
				goal *= lerpf(1.0, s.chase_burst_boost, burst)
				speed = move_toward(speed, goal, lerpf(s.chase_accel, s.chase_burst_accel, burst) * delta)
				vel = heading * speed
				if _done:
					shade.state = State.RETURN
				elif distance < s.lunge_range:
					shade.state = State.LUNGE
					shade.timer = s.lunge_time
					vel = (_lunge_target(feet, pos) - pos).normalized() * _lunge_speed()
			State.LUNGE:
				# Steering after him on the way, aiming where he'll be.
				var want_lunge: Vector2 = _lunge_target(feet, pos) - pos
				var lunge_turn: float = clampf(vel.angle_to(want_lunge), -s.lunge_turn * delta, s.lunge_turn * delta)
				vel = vel.normalized().rotated(lunge_turn) * move_toward(vel.length(), _lunge_speed(), 3000.0 * delta)
				if shade.timer <= 0.0:
					shade.state = State.REST
					shade.timer = s.lunge_rest
			State.REST:
				vel = vel.move_toward(Vector2.ZERO, 700.0 * delta)
				if shade.timer <= 0.0:
					shade.state = State.CHASE
			State.DAZED:
				vel = vel.move_toward(Vector2.ZERO, 500.0 * delta)
				if shade.timer <= 0.0:
					shade.state = State.CHASE
			State.GRAB:
				shade.held = float(shade.held) + delta
				# Clinging to the feet: it trails along the legs' line, swung out to its own
				# angle and swaying a little, its hands at the feet.
				var spread: int = int(shade.get("slot", 0))
				var fan: float = float((spread + 1) / 2) * s.grip_fan * (1.0 if spread % 2 == 1 else -1.0)
				fan += sin(_time * 1.3 + float(shade.phase)) * 0.12
				var rest: Vector2 = (shade.grip as Vector2).slerp(trail.rotated(fan), 1.0 - exp(-4.0 * delta))
				shade.grip = rest
				# Swinging from his feet like a pendulum as he is jerked about.
				var grip: Vector2 = rest.rotated(_swing_holder(shade, rest, pivot_accel, delta))
				shade["hang"] = grip
				# Its arms stretched out over its head to his ankle (each its own foot): it
				# hangs at its fan angle (see _swim below), its hips an arm's stretch out from
				# the ankle (hip to shoulder plus the arm's length), with a small, capped
				# correction that brings the hands (as last posed) exactly onto it.
				var foot: Vector2 = _soul.get_bone_position(&"FootFront" if spread % 2 == 0 else &"FootBack")
				shade["foot"] = foot
				var hands: Vector2 = (body.get_bone_position(&"HandFront") + body.get_bone_position(&"HandBack")) * 0.5
				var fix: Vector2 = shade.get("fix", Vector2.ZERO)
				if float(body.reach) > 0.9:
					fix = (fix + (foot - hands) * minf(delta * 6.0, 1.0)).limit_length(s.grip_fix_max)
				shade["fix"] = fix
				var goal: Vector2 = foot + grip * _arm_stretch(body) + fix
				var follow: float = lerpf(1.0 - exp(-14.0 * delta), 1.0, smoothstep(0.0, 0.35, float(shade.held)))
				pos = pos.lerp(goal, follow)
				vel = _velocity
		# Grabbing: close enough while chasing, lunging or resting after a lunge, anywhere along
		# this frame's movement (his and its), so a fast pass still counts.
		var can_grab: bool = shade.state == State.CHASE or shade.state == State.LUNGE or shade.state == State.REST
		if can_grab and not _done and _closest_pass(-to_soul, (vel - _velocity) * delta) < s.grab_radius:
			shade.state = State.GRAB
			shade.held = 0.0
			if not shade.get("pulsed", false):  # (each soul's first grab only)
				shade["pulsed"] = true
				_pulse(settings.grab_pulse_strength, settings.grab_pulse_time)
			shade["fix"] = Vector2.ZERO
			shade["swing"] = 0.0
			shade["swing_vel"] = 0.0
			shade.grip = (pos - feet).normalized() if pos.distance_to(feet) > 1.0 else trail
			shade["hang"] = shade.grip
			shade["slot"] = slot
			slot += 1
		if shade.state != State.GRAB:
			vel += _spacing(shade) * delta
			pos += vel * delta
		shade.vel = vel
		shade.pos = pos
		# Its look: facing and watching the soul once it has noticed it, reaching for it
		# when close.
		var hunting: bool = shade.state != State.HOVER and shade.state != State.RETURN
		var holding: bool = shade.state == State.GRAB
		body.position = pos if holding else pos + Vector2(0.0, sin(_time * 1.9 + float(shade.phase)) * 4.0)
		body.looking = hunting
		body.look_point = feet
		# Facing its way while it swims fast (belly down), else toward the soul.
		if holding:
			# Its front toward him: the side of its (turned) body his middle is on, kept
			# unless he is clearly on the other side (no flicker as he passes over it).
			var side: float = (center - pos).dot(Vector2.RIGHT.rotated(body.rotation))
			if absf(side) > s.grip_face_margin:
				body.facing = 1 if side > 0.0 else -1
		elif absf(vel.x) > 120.0:
			body.facing = 1 if vel.x > 0.0 else -1
		elif hunting and absf(to_soul.x) > 8.0:
			body.facing = 1 if to_soul.x > 0.0 else -1
		elif absf(vel.x) > 20.0:
			body.facing = 1 if vel.x > 0.0 else -1
		# Reaching for his feet: holding on (right at his ankle); and while hunting, only
		# once close to them (within reach_distance), swinging its arms at them, each a
		# little off (picked afresh for each reach).
		var reach: float = 1.0 if holding else 0.0
		if hunting and not holding:
			reach = s.reach_share * (1.0 - smoothstep(s.reach_distance * 0.5, s.reach_distance, distance))
		if body.reach < 0.05 and reach > 0.05 and not holding:
			body.reach_offsets = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * s.reach_arm_spread
		if holding:
			body.reach_offsets = Vector2.ZERO
		body.reach = lerpf(body.reach, reach, minf(delta * 8.0, 1.0))
		body.reach_point = (shade.get("foot", feet) as Vector2) if holding else feet
		# Swimming as the player's soul does: head along its motion (holding on: toward his
		# feet, still stroking, so it trails him like a swimmer).
		if holding:
			_swim(body, shade.swim, -(shade.get("hang", shade.grip) as Vector2), s.fly_speed, delta)
		else:
			_swim(body, shade.swim, vel, vel.length(), delta)
		_sway_shade_arms(shade, body, vel, delta)  # (holding on, its reach overrides them)
		body.set_strength(s.shade_alpha * float(shade.shown))
		_trail_of(body).track(_feet_of(body), vel, _soul_tint(pos).lightened(0.3), s, _current())


## Where a lunging soul aims: his feet where they will be by the time it gets there (at most
## half a second ahead).
func _lunge_target(feet: Vector2, pos: Vector2) -> Vector2:
	var lead: float = clampf(pos.distance_to(feet) / maxf(_lunge_speed(), 1.0), 0.0, 0.5)
	return feet + _velocity * lead


## A lunge's speed: lunge_speed, or faster than he flies (lunge_outpace × his speed).
func _lunge_speed() -> float:
	return maxf(settings.lunge_speed, _velocity.length() * settings.lunge_outpace)


## How close (px) a soul gets to his feet this frame: it starts [param from] them and moves
## [param moved] px relative to them.
static func _closest_pass(from: Vector2, moved: Vector2) -> float:
	var length_sq: float = moved.length_squared()
	if length_sq < 0.0001:
		return from.length()
	var t: float = clampf(-from.dot(moved) / length_sq, 0.0, 1.0)
	return (from + moved * t).length()


## His acceleration (px/s², global, capped at grip_swing_accel_max) from where he is now,
## [param at], and his last frames.
func _pivot_accel(at: Vector2, delta: float) -> Vector2:
	if is_nan(_pivot_last.x) or delta <= 0.0:
		_pivot_last = at
		_pivot_vel = Vector2.ZERO
		return Vector2.ZERO
	var vel: Vector2 = (at - _pivot_last) / delta
	var accel: Vector2 = (vel - _pivot_vel) / delta
	_pivot_last = at
	_pivot_vel = vel
	return accel.limit_length(settings.grip_swing_accel_max)


## One frame of a holding soul's pendulum swing (see grip_swing_*): [param rest] its
## place's direction from his feet, [param accel] his acceleration. Returns its swing (rad).
func _swing_holder(shade: Dictionary, rest: Vector2, accel: Vector2, delta: float) -> float:
	var s: NavSettings = settings
	var swing: float = float(shade.get("swing", 0.0))
	var spin: float = float(shade.get("swing_vel", 0.0))
	var dir: Vector2 = rest.rotated(swing)
	var tangent := Vector2(-dir.y, dir.x)  # the way a growing swing moves it
	# (In his frame, his acceleration pushes it the other way.)
	var push: float = -accel.dot(tangent) / maxf(s.grip_swing_length, 1.0)
	spin += (push - s.grip_swing_stiffness * swing - s.grip_swing_damping * spin) * delta
	swing += spin * delta
	if absf(swing) > s.grip_swing_max:
		swing = clampf(swing, -s.grip_swing_max, s.grip_swing_max)
		spin *= -0.3  # (a soft knock back at the end of its swing)
	shade["swing"] = swing
	shade["swing_vel"] = spin
	return swing


## A soul of the slain's arms: more or less at its sides, swaying a little with its turns
## (part of _swim's lag) and its momentum (speeding up along its facing sweeps them back,
## slowing swings them forward), eased so they never snap. Each also has its own drifting
## front/back split (_swim).
func _sway_shade_arms(shade: Dictionary, body: GhostBody, vel: Vector2, delta: float) -> void:
	var s: NavSettings = settings
	var last: Vector2 = shade.get("last_vel", vel)
	shade["last_vel"] = vel
	var accel: float = (vel.x - last.x) / maxf(delta, 0.001) * float(body.facing)
	var momentum: float = clampf(-accel / 2500.0, -1.0, 1.0) * s.shade_arm_momentum
	var target: float = clampf(body.arm_swing * s.shade_arm_turn, -0.45, 0.45) + momentum
	var sway: float = lerpf(float(shade.get("arm_sway", 0.0)), target, 1.0 - exp(-s.shade_arm_ease * delta))
	shade["arm_sway"] = sway
	body.arm_swing = sway


## Breaking free's flash: from his middle, growing fast and fading (eased out).
func _update_release_glow(delta: float) -> void:
	if _release_time == INF:
		return
	var s: NavSettings = settings
	_release_time += delta
	_update_rays()
	var t: float = _release_time / maxf(s.release_glow_time, 0.01)
	if t >= 1.0:
		_release_glow.visible = false
		_flash_layer.visible = false
		if _release_time >= s.release_rays_time:
			_release_time = INF  # (all of it over)
		return
	var grow: float = 1.0 - pow(1.0 - t, 3.0)
	_release_glow.visible = true
	_release_glow.global_position = _soul_center()
	_release_glow.scale = Vector2.ONE * s.release_glow_radius * 2.0 / 256.0 * lerpf(0.35, 1.0, grow)
	_release_glow.modulate = Color(s.release_glow_color, s.release_glow_alpha * pow(1.0 - t, 2.0))
	# The whole screen flashes with it, briefer.
	var flash: float = clampf(_release_time / maxf(s.release_flash_time, 0.01), 0.0, 1.0)
	_flash_layer.visible = flash < 1.0
	_flash_rect.color = Color(s.release_glow_color, s.release_flash_alpha * pow(1.0 - flash, 2.0))


## A pulse over the screen's edges, as the world's low-health heartbeat (its texture and
## shader, greyed and tinted Nav's way): a "lub-dub" of [param strength] over [param length] s.
## A weaker one doesn't cut a stronger one short.
func _pulse(strength: float, length: float) -> void:
	if _pulse_time != INF and _pulse_strength * _pulse_envelope() > strength:
		return
	_pulse_time = 0.0
	_pulse_strength = strength
	_pulse_length = maxf(length, 0.05)


## The pulse now (0..1 of its strength): a quick beat, a smaller second one, fading.
func _pulse_envelope() -> float:
	var t: float = _pulse_time / _pulse_length
	if t >= 1.0:
		return 0.0
	var first: float = exp(-pow((t - 0.12) / 0.09, 2.0))
	var second: float = 0.6 * exp(-pow((t - 0.45) / 0.11, 2.0))
	return clampf(maxf(first, second) * (1.0 - t * 0.3), 0.0, 1.0)


func _update_pulse_and_jitter(delta: float) -> void:
	var s: NavSettings = settings
	if _pulse_time != INF:
		_pulse_time += delta
		var strength: float = _pulse_strength * _pulse_envelope()
		_pulse_layer.visible = _pulse_time < _pulse_length
		_pulse_material.set_shader_parameter(&"intensity", strength)
		if _pulse_time >= _pulse_length:
			_pulse_time = INF
	# Held: the view jitters (a new random offset every grip_jitter_step s, eased toward),
	# more with more holding on.
	var holding: int = mini(get_grip_count(), maxi(s.max_counted_souls, 1)) if not _done else 0
	var amount: float = 0.0 if holding == 0 else s.grip_jitter * (1.0 + s.grip_jitter_per_soul * float(holding - 1))
	_jitter_clock -= delta
	if _jitter_clock <= 0.0:
		_jitter_clock = s.grip_jitter_step
		_jitter_goal = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * amount
	_jitter = _jitter.lerp(_jitter_goal if amount > 0.0 else Vector2.ZERO, 1.0 - exp(-30.0 * delta))


## The view's shake while held (px, screen; add to the camera's offset).
func get_view_jitter() -> Vector2:
	return _jitter if active else Vector2.ZERO


const SCREAM_BUS: StringName = &"NavScreams"

## A distant scream echoing through Nav (one of screams, pitched a little low).
func _scream() -> void:
	var s: NavSettings = settings
	if s.screams.is_empty():
		return
	_ensure_scream_bus()
	var player: AudioStreamPlayer = null
	for candidate: AudioStreamPlayer in _screamers:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		if _screamers.size() >= 4:
			return  # (enough screaming at once)
		player = AudioStreamPlayer.new()
		player.name = "Scream%d" % _screamers.size()
		player.bus = SCREAM_BUS
		add_child(player)
		_screamers.append(player)
	player.stream = s.screams[_rng.randi() % s.screams.size()]
	player.volume_db = s.scream_db + _rng.randf_range(-3.0, 0.0)
	player.pitch_scale = _rng.randf_range(s.scream_pitch.x, s.scream_pitch.y)
	player.play()


## The screams' bus (made once): far off (high end cut), in a big space (reverb), with
## two echoes off to the sides.
static func _ensure_scream_bus() -> void:
	if AudioServer.get_bus_index(SCREAM_BUS) >= 0:
		return
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, SCREAM_BUS)
	AudioServer.set_bus_send(bus, &"Master")
	var far := AudioEffectLowPassFilter.new()
	far.cutoff_hz = 2600.0
	AudioServer.add_bus_effect(bus, far)
	var echo := AudioEffectDelay.new()
	echo.tap1_active = true
	echo.tap1_delay_ms = 380.0
	echo.tap1_level_db = -8.0
	echo.tap1_pan = -0.5
	echo.tap2_active = true
	echo.tap2_delay_ms = 820.0
	echo.tap2_level_db = -13.0
	echo.tap2_pan = 0.5
	echo.feedback_active = false
	AudioServer.add_bus_effect(bus, echo)
	var space := AudioEffectReverb.new()
	space.room_size = 0.9
	space.damping = 0.6
	space.wet = 0.45
	space.dry = 0.7
	AudioServer.add_bus_effect(bus, space)


## Counts down to the next distant scream while in Nav.
func _update_screams(delta: float) -> void:
	_scream_in -= delta
	if _scream_in > 0.0:
		return
	_scream_in = _rng.randf_range(settings.scream_interval.x, settings.scream_interval.y)
	if not _done:
		_scream()


## The sun rays and flare streak bursting from him as he breaks free: up at once, then
## widening a little, turning slowly and fading over release_rays_time s.
func _update_rays() -> void:
	var s: NavSettings = settings
	var t: float = _release_time / maxf(s.release_rays_time, 0.01)
	_rays.visible = t < 1.0
	_streak.visible = t < 1.0
	if t >= 1.0:
		return
	var center: Vector2 = _soul_center()
	var strength: float = smoothstep(0.0, 0.06, t) * pow(1.0 - t, 1.6)
	_rays.global_position = center
	_rays.scale = Vector2.ONE * s.release_rays_radius * 2.0 / float(RAYS_SIZE) * lerpf(0.55, 1.0, 1.0 - pow(1.0 - t, 2.0))
	_rays.rotation += _rays_spin * s.release_rays_turn * (1.0 - t) * get_process_delta_time()  # (slowing as his flips do)
	_rays.modulate = Color(s.release_rays_color, s.release_rays_alpha * strength)
	# The streak: wide and thin, fading sooner.
	_streak.global_position = center
	_streak.scale = Vector2(s.release_rays_radius * 2.6, s.release_streak_height) / 256.0 * lerpf(0.7, 1.0, t)
	_streak.modulate = Color(s.release_rays_color, s.release_rays_alpha * 0.8 * strength * (1.0 - t))


const RAYS_SIZE: int = 256

## Sun rays: thin and broad shafts at random angles and strengths, fading out from a soft
## core (made once).
## [param wide] (his body's): fewer, broader shafts reaching further out, and no core.
static func rays_texture(wide: bool = false) -> Texture2D:
	if (_wide_rays_cache if wide else _rays_cache) != null:
		return _wide_rays_cache if wide else _rays_cache
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311 if not wide else 5209
	var rays: Array[Vector3] = []  # angle, width (rad), strength
	for i: int in (12 if wide else 18):
		var width: float = rng.randf_range(0.14, 0.3) if wide else rng.randf_range(0.06, 0.16)
		rays.append(Vector3(rng.randf() * TAU, width, rng.randf_range(0.35, 1.0)))
	var image := Image.create(RAYS_SIZE, RAYS_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = RAYS_SIZE * 0.5
	for y: int in RAYS_SIZE:
		for x: int in RAYS_SIZE:
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half) / half
			var r: float = d.length()
			if r >= 1.0:
				image.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var angle: float = d.angle()
			var shaft: float = 0.0
			for ray: Vector3 in rays:
				var off: float = angle_difference(angle, ray.x) / ray.y
				shaft = maxf(shaft, ray.z * exp(-off * off))
			var fall: float = pow(1.0 - r, 1.1 if wide else 1.8)
			var core: float = 0.0 if wide else exp(-r * r * 30.0) * 0.5
			image.set_pixel(x, y, Color(1, 1, 1, clampf(shaft * fall * smoothstep(0.0, 0.12, r) + core, 0.0, 1.0)))
	var texture := ImageTexture.create_from_image(image)
	if wide:
		_wide_rays_cache = texture
	else:
		_rays_cache = texture
	return texture


static var _rays_cache: Texture2D
static var _wide_rays_cache: Texture2D


## Freed: he flips release_spin_turns times over release_spin_time s, fast at first and
## slowing (cubic ease-out), ending upright (whole turns), on top of his swimming tilt. He
## starts curled up (CURL), easing back to his own limbs over release_curl_time s; and his
## body flashes white for release_white_time s.
func _spin_soul(delta: float) -> void:
	if _spin_time == INF:
		return
	var s: NavSettings = settings
	_spin_time += delta
	_soul.set_flash(s.release_white * pow(1.0 - clampf(_spin_time / maxf(s.release_white_time, 0.01), 0.0, 1.0), 2.0))
	var curl: float = clampf(_spin_time / maxf(s.release_curl_time, 0.01), 0.0, 1.0)
	_soul.pose_blend = 1.0 - smoothstep(0.1, 1.0, curl)
	var t: float = _spin_time / maxf(s.release_spin_time, 0.01)
	if t < 1.0:
		_soul.rotation += _spin_way * TAU * s.release_spin_turns * (1.0 - pow(1.0 - t, 3.0))
	if t >= 1.0 and curl >= 1.0 and _spin_time >= s.release_white_time:
		_spin_time = INF
		_soul.pose_blend = 0.0
		_soul.pose_angles.clear()
		_soul.set_flash(0.0)


## Curled up (fetal), added to the rest angles, bone by bone ([constant HumanoidRig.BONES]
## order; rig space: negative swings a limb forward, positive bends a knee).
const CURL: Array[float] = [
	0.0, 0.55, 0.45,  # hip, torso (hunched), head (tucked)
	-1.3, -1.9, 0.0,  # back arm: forward, elbow folded in
	-1.0, -2.1, 0.0,  # front arm
	-1.9, 2.3, 0.0,  # back leg: knee to the chest, heel to the seat
	-1.6, 2.4, 0.0,  # front leg
]


func _curl_angles() -> PackedFloat32Array:
	var angles: PackedFloat32Array = _soul.rest_angles()
	for i: int in mini(angles.size(), CURL.size()):
		angles[i] += CURL[i]
	return angles


## Where [param body]'s feet are (global): near the bottom of its body, where its legs fade
## out, turned with it.
func _feet_of(body: GhostBody) -> Vector2:
	return body.to_global(Vector2(0.0, lerpf(body.top, body.bottom, 0.86)))


## [param body]'s trail (made once per pooled body).
func _trail_of(body: GhostBody) -> NavTrail:
	if body.has_meta(&"trail"):
		return body.get_meta(&"trail") as NavTrail
	var trail := NavTrail.new()
	trail.name = "Trail"
	trail.z_index = -1
	body.add_child(trail)
	body.set_meta(&"trail", trail)
	return trail


## Whether [param at] (global) is on screen, within [param margin] px of its edges.
func _on_screen(at: Vector2, margin: float) -> bool:
	var viewport: Viewport = _soul.get_viewport()
	return viewport.get_visible_rect().grow(margin).has_point(viewport.get_canvas_transform() * at)


## A push (px/s²) away from souls too close to [param shade] (not those holding on).
func _spacing(shade: Dictionary) -> Vector2:
	var push := Vector2.ZERO
	var pos: Vector2 = shade.pos
	for other: Dictionary in _shades:
		if other == shade or not (other.body as GhostBody).visible:
			continue
		var apart: Vector2 = pos - (other.pos as Vector2)
		var length: float = apart.length()
		if length < settings.spacing and length > 0.01:
			push += apart / length * (settings.spacing - length) * 12.0
	return push


static func _glow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
