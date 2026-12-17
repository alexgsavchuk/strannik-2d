class_name ImpactEffects
extends Node2D
## The burst where a hit lands ([method spawn]): a hot orange gaussian glow and a brief
## light, one impact flash, linear streaks that shoot off the impact site and die fast,
## and a few small white dot sparks that fly out and fall with gravity. All pooled (one pool of
## sprites and one of lights, reused oldest-first when full). Normal blending, like the
## coin burst: additive washed out to white over a bright sky.
##
## Everything scales with the hit's strength (0..1). Streaks and dots mostly fly back
## toward the attacker (out of the struck body), a share the way the hit drives.

enum Kind { GLOW, FLASH, STREAK, DOT, FLARE, SPIT }

@export var flash_texture: Texture2D
@export var streak_texture: Texture2D
@export var dot_texture: Texture2D
## Drawn this far above the target's depth: in front of the character (its painter is at
## RigPainter.RIG_Z within it).
@export var z_above: int = 200
## Share of streaks and dots that fly the way the hit drives (into and past the body);
## the rest fly back toward the attacker.
@export_range(0.0, 1.0) var along_hit_share: float = 0.25
## The sprites draw on their own canvas layer (following the camera) with this number, so
## they show over the night's tint (the world's CanvasModulate) and the weather (rain,
## foreground clouds: WeatherFront, layer 1); the layer is added at the end of this node's
## parent, so it also draws over another layer with the same number made before it.
## -1: they stay in the world, tinted and under the rain. The lights stay in the world.
@export var overlay_layer: int = 1
## Most effect sprites, and lights, alive at once.
@export var max_sprites: int = 160
@export var max_lights: int = 4

@export_group("Glow")
## The warm gaussian glow and its light; also off for a single [method spawn] by its
## glow argument (blows that draw blood: since 2026-12-16).
@export var glow_enabled: bool = true
@export var glow_color: Color = Color(1.0, 0.58, 0.18, 0.6)
## Radius (px) at strength 0 and 1.
@export var glow_radius: Vector2 = Vector2(40.0, 85.0)
@export var glow_time: float = 0.29
@export var light_color: Color = Color(1.0, 0.65, 0.3)
@export var light_energy: Vector2 = Vector2(0.6, 1.6)
@export var light_radius: float = 170.0

@export_group("Flash")
@export var flash_color: Color = Color(1.0, 0.95, 0.82)
## Size (share of the 256 px texture) at strength 0 and 1.
@export var flash_scale: Vector2 = Vector2(0.3, 0.55)
@export var flash_time: float = 0.17
## Each flash's size varies by this factor (min, max).
@export var flash_size_vary: Vector2 = Vector2(0.85, 1.1)
## Hits of at least big_flash_strength have big_flash_chance of a flash big_flash_boost ×
## bigger.
@export_range(0.0, 1.0) var big_flash_strength: float = 0.7
@export_range(0.0, 1.0) var big_flash_chance: float = 0.4
@export var big_flash_boost: float = 1.4
@export_group("Lens flare")
## A quick lens flare ([method hit_flare]): a long thin streak and a fainter one through
## the hit, and faint rings on the line from the hit through the middle of the screen.
## Drawn additively. Charged (heavy) blows of strength flare_heavy_strength.x or more
## flare (the bigger ones: weaker charges don't), from flare_heavy_min intensity there to
## full at .y (full charge).
@export_range(0.0, 1.0) var flare_heavy_min: float = 0.4
@export var flare_heavy_strength: Vector2 = Vector2(0.85, 1.0)
## Quick blows chained together (each within flare_chain_gap s of the last): from the
## flare_chain_from-th on, each has flare_chain_chance of a flare at flare_chain_intensity.
@export var flare_chain_gap: float = 0.8
@export var flare_chain_from: int = 2
@export_range(0.0, 1.0) var flare_chain_chance: float = 0.3
@export_range(0.0, 1.0) var flare_chain_intensity: float = 0.4
## A bullet's impact (on a body, a shield or the ground: [method shot_flare]) has
## flare_shot_chance of a flare at flare_shot_intensity.
@export_range(0.0, 1.0) var flare_shot_chance: float = 0.25
@export_range(0.0, 1.0) var flare_shot_intensity: float = 0.5
## The rings' opacity, as a share of the streak's.
@export_range(0.0, 1.0) var flare_ring_share: float = 0.32
@export var flare_time: float = 0.24
## The streaks tilt up to this (rad) either way from horizontal, at random per flare.
@export var flare_tilt: float = 0.35
@export var flare_color: Color = Color(1.0, 0.82, 0.6)
@export var flare_ring_color: Color = Color(0.7, 0.85, 1.0)
## The main streak's size (px) and opacity.
@export var flare_streak_size: Vector2 = Vector2(260.0, 6.0)
## (At full intensity; weaker flares are fainter and a little shorter.)
@export_range(0.0, 1.0) var flare_alpha: float = 0.45

@export_group("Streaks")
@export var streak_color: Color = Color.WHITE
## Count at strength 0 and 1; speed range (px/s); life range (s); spread (rad) around
## their side's direction.
@export var streak_count: Vector2i = Vector2i(5, 16)
@export var streak_speed: Vector2 = Vector2(700.0, 1600.0)
@export var streak_time: Vector2 = Vector2(0.1, 0.23)
## Each streak's size (min, max), at random, and its thickness (share of that size).
@export var streak_size: Vector2 = Vector2(0.4, 1.3)
@export var streak_thickness: float = 0.6
@export var streak_spread: float = 1.2
## How fast they slow down (1/s).
@export var streak_drag: float = 9.0

@export_group("Muzzle sparks")
## Sparks a shot throws out of the muzzle ([method sparks]): small streaks and dots within
## ±cone (rad) of the shot.
@export var muzzle_spark_color: Color = Color.WHITE
@export var muzzle_cone: float = 0.45
@export var muzzle_streaks: Vector2i = Vector2i(4, 7)
@export var muzzle_streak_speed: Vector2 = Vector2(600.0, 1300.0)
@export var muzzle_streak_size: Vector2 = Vector2(0.35, 0.6)
@export var muzzle_dots: Vector2i = Vector2i(2, 5)
@export var muzzle_dot_speed: Vector2 = Vector2(150.0, 480.0)
@export var muzzle_dot_size: Vector2 = Vector2(0.35, 0.6)

@export_group("Spit")
## Eating: little white droplets thrown from the mouth at each bite ([method spit]),
## drawn like the blood's drops (stretched along their flight): white copies of them.
@export var spit_textures: Array[Texture2D] = []
@export var spit_color: Color = Color(1.0, 1.0, 0.97)
## Each fleck's opacity, picked in this range.
@export var spit_alpha: Vector2 = Vector2(0.3, 0.65)
@export var spit_count: Vector2i = Vector2i(4, 8)
@export var spit_speed: Vector2 = Vector2(30.0, 120.0)
## Each starts within this far (px, x and y) of the mouth: where the mouth is behind the
## hand isn't exact, so they come from around it.
@export var spit_scatter: Vector2 = Vector2(18.0, 14.0)
## Radians around forward and a little up.
@export var spit_cone: float = 1.8
@export var spit_size: Vector2 = Vector2(0.22, 0.5)
## Stretch along the flight per px/s (like the blood's drop_stretch).
@export var spit_stretch: float = 0.004
@export var spit_time: Vector2 = Vector2(0.5, 0.9)
## Spit falls gently (px/s²) and slows (per second), fading out over its life.
@export var spit_gravity: float = 260.0
@export var spit_drag: float = 2.5

@export_group("Dots")
@export var dot_color: Color = Color.WHITE
@export var dot_count: Vector2i = Vector2i(3, 7)
@export var dot_speed: Vector2 = Vector2(150.0, 520.0)
@export var dot_time: Vector2 = Vector2(0.35, 0.8)
@export var dot_scale: Vector2 = Vector2(0.65, 1.15)
@export var dot_gravity: float = 1500.0

var _back_share: float = -1.0
var _surface: Vector2 = Vector2.ZERO
var _sprites: Array[Dictionary] = []  # {sprite, kind, velocity, age, life, size, spin, alpha}
var _next_sprite: int = 0
var _lights: Array[Dictionary] = []  # {light, age, life, energy}
var _next_light: int = 0
var _rng := RandomNumberGenerator.new()
var _chain: int = 0  # quick blows in the current chain
var _chain_at: float = -INF  # real time (s) of the last one
static var _ring_cache: Texture2D


func _ready() -> void:
	_rng.randomize()
	var holder: Node = self
	if overlay_layer >= 0:
		var layer := CanvasLayer.new()
		layer.name = "ImpactsOverlay"
		layer.layer = overlay_layer
		layer.follow_viewport_enabled = true
		get_parent().add_child.call_deferred(layer)
		holder = layer
	for i: int in max_sprites:
		var sprite := Sprite2D.new()
		sprite.visible = false
		holder.add_child(sprite)
		_sprites.append({"sprite": sprite, "kind": Kind.DOT, "velocity": Vector2.ZERO, "age": 0.0,
			"life": 1.0, "size": 1.0, "spin": 0.0, "alpha": 1.0, "stretch": Vector2.ONE})
	for i: int in max_lights:
		var light := PointLight2D.new()
		light.texture = Pickup.gaussian_texture()
		light.enabled = false
		add_child(light)
		_lights.append({"light": light, "age": 0.0, "life": 1.0, "energy": 1.0})


## A hit landed at [param at] (world), driving along [param direction] (unit), with
## [param strength] 0..1, on something drawn at [param draw_z]. [param back_share] (if
## 0..1) replaces [member along_hit_share]'s complement: the share of particles thrown back
## toward the attacker. With a [param surface] normal (a shot into terrain), the rest
## glance off the surface instead of going on into it.
func spawn(at: Vector2, direction: Vector2, strength: float, draw_z: int,
		back_share: float = -1.0, surface: Vector2 = Vector2.ZERO, glow: bool = true) -> void:
	_back_share = back_share
	_surface = surface.normalized()
	var s: float = clampf(strength, 0.0, 1.0)
	var z: int = draw_z + z_above
	var dir: Vector2 = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
	# Glow and light.
	if glow_enabled and glow:
		var glow_sprite: Dictionary = _spawn(Pickup.gaussian_texture(), at, Vector2.ZERO, glow_time,
			lerpf(glow_radius.x, glow_radius.y, s) * 2.0 / 128.0, z - 1, Kind.GLOW)
		(glow_sprite.sprite as Sprite2D).self_modulate = Color(glow_color, 1.0)
		glow_sprite.alpha = glow_color.a
		_flash_light(at, lerpf(light_energy.x, light_energy.y, s))
	# The impact flash.
	if flash_texture != null:
		var flash_size: float = lerpf(flash_scale.x, flash_scale.y, s) * _rng.randf_range(flash_size_vary.x, flash_size_vary.y)
		if s >= big_flash_strength and _rng.randf() < big_flash_chance:
			flash_size *= big_flash_boost
		var flash: Dictionary = _spawn(flash_texture, at, Vector2.ZERO, flash_time, flash_size, z + 1, Kind.FLASH)
		(flash.sprite as Sprite2D).rotation = _rng.randf() * TAU
		(flash.sprite as Sprite2D).self_modulate = flash_color
		flash.spin = _rng.randf_range(2.0, 5.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
	# Streaks shooting off.
	if streak_texture != null:
		for i: int in roundi(lerpf(streak_count.x, streak_count.y, s)):
			var angle: float = _side(dir).angle() + _rng.randf_range(-streak_spread, streak_spread)
			var speed: float = _rng.randf_range(streak_speed.x, streak_speed.y) * lerpf(0.7, 1.0, s)
			var streak: Dictionary = _spawn(streak_texture, at, Vector2.from_angle(angle) * speed,
				_rng.randf_range(streak_time.x, streak_time.y), _rng.randf_range(streak_size.x, streak_size.y), z, Kind.STREAK)
			(streak.sprite as Sprite2D).self_modulate = streak_color
	# Dot sparks that arc and fall.
	if dot_texture != null:
		for i: int in roundi(lerpf(dot_count.x, dot_count.y, s)):
			# Arcing up and out to its side.
			var angle: float = (_side(dir) + Vector2(0.0, -1.1)).angle() + _rng.randf_range(-0.7, 0.7)
			var speed: float = _rng.randf_range(dot_speed.x, dot_speed.y) * lerpf(0.75, 1.0, s)
			var dot: Dictionary = _spawn(dot_texture, at, Vector2.from_angle(angle) * speed,
				_rng.randf_range(dot_time.x, dot_time.y), _rng.randf_range(dot_scale.x, dot_scale.y), z, Kind.DOT)
			(dot.sprite as Sprite2D).self_modulate = dot_color


## Maybe a lens flare for a melee blow that landed at [param at] (drawn in front of
## [param draw_z]): always for a [param heavy] (charged) one, fainter the weaker its
## [param strength]; now and then for a quick one in a chain. Returns its intensity (0: none).
func hit_flare(at: Vector2, draw_z: int, heavy: bool, strength: float) -> float:
	var intensity: float = 0.0
	if heavy and strength >= flare_heavy_strength.x:
		var charge: float = clampf(inverse_lerp(flare_heavy_strength.x, flare_heavy_strength.y, strength), 0.0, 1.0)
		intensity = lerpf(flare_heavy_min, 1.0, charge)
	elif not heavy:
		var now: float = Time.get_ticks_msec() / 1000.0
		_chain = _chain + 1 if now - _chain_at <= flare_chain_gap else 1
		_chain_at = now
		if _chain >= flare_chain_from and _rng.randf() < flare_chain_chance:
			intensity = flare_chain_intensity
	if intensity > 0.0:
		lens_flare(at, draw_z + z_above + 2, intensity)
	return intensity


## Maybe a lens flare where a bullet struck, at [param at] (drawn in front of
## [param draw_z]): flare_shot_chance of one at flare_shot_intensity. Returns its intensity.
func shot_flare(at: Vector2, draw_z: int) -> float:
	if _rng.randf() >= flare_shot_chance:
		return 0.0
	lens_flare(at, draw_z + z_above + 2, flare_shot_intensity)
	return flare_shot_intensity


## A quick lens flare at [param at] (z [param z]), [param intensity] 0..1: two streaks
## through it, tilted at random, and three faint rings along the line from it through the
## middle of the screen (a lens's ghosts).
## [param color] (alpha 0: the flare's own colours) tints all of it; [param size] scales it;
## [param tilt] (radians, either way; -1: flare_tilt) is how far the streaks may turn.
func lens_flare(at: Vector2, z: int, intensity: float = 1.0, color: Color = Color(0, 0, 0, 0), size: float = 1.0,
		tilt_range: float = -1.0) -> void:
	var gauss: Texture2D = Pickup.gaussian_texture()
	var px: float = 1.0 / float(gauss.get_width())
	var reach: float = lerpf(0.65, 1.0, intensity) * size
	var tinted: bool = color.a > 0.0
	var streaks: Array[Vector2] = [flare_streak_size * Vector2(reach, 1.0), flare_streak_size * Vector2(0.55 * reach, 2.2)]
	var alphas: Array[float] = [flare_alpha * intensity, flare_alpha * 0.45 * intensity]
	var turn: float = flare_tilt if tilt_range < 0.0 else tilt_range
	var tilt: float = _rng.randf_range(-turn, turn)
	for i: int in streaks.size():
		var streak: Dictionary = _spawn(gauss, at, Vector2.ZERO, flare_time, 1.0, z, Kind.FLARE)
		streak.stretch = streaks[i] * px * Vector2(_rng.randf_range(0.85, 1.15), 1.0)
		streak.alpha = alphas[i]
		(streak.sprite as Sprite2D).rotation = tilt + _rng.randf_range(-0.05, 0.05)
		(streak.sprite as Sprite2D).self_modulate = Color(color, 1.0) if tinted else flare_color
	var viewport: Viewport = get_viewport()
	var middle: Vector2 = viewport.get_canvas_transform().affine_inverse() * (viewport.get_visible_rect().size * 0.5)
	var shares: Array[float] = [0.5, 1.25, 1.7]
	var sizes: Array[float] = [60.0, 120.0, 40.0]
	for i: int in shares.size():
		var ring: Dictionary = _spawn(_ring_texture(), at.lerp(middle, shares[i] * _rng.randf_range(0.9, 1.1)),
			Vector2.ZERO, flare_time * 1.2, 1.0, z, Kind.FLARE)
		ring.stretch = Vector2.ONE * sizes[i] * size * _rng.randf_range(0.8, 1.2) * 2.0 / 128.0
		ring.alpha = flare_alpha * flare_ring_share * intensity
		(ring.sprite as Sprite2D).self_modulate = Color(color, 1.0) if tinted else flare_ring_color.lerp(flare_color, float(i) * 0.4)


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


## Sparks only (no glow, flash or light), thrown out along [param direction] from
## [param at]: a gun's muzzle. Drawn in front of [param draw_z].
func sparks(at: Vector2, direction: Vector2, draw_z: int) -> void:
	var z: int = draw_z + z_above
	var angle: float = direction.angle()
	if streak_texture != null:
		for i: int in _rng.randi_range(muzzle_streaks.x, muzzle_streaks.y):
			var heading: float = angle + _rng.randf_range(-muzzle_cone, muzzle_cone)
			var streak: Dictionary = _spawn(streak_texture, at,
				Vector2.from_angle(heading) * _rng.randf_range(muzzle_streak_speed.x, muzzle_streak_speed.y),
				_rng.randf_range(streak_time.x, streak_time.y), _rng.randf_range(muzzle_streak_size.x, muzzle_streak_size.y), z, Kind.STREAK)
			(streak.sprite as Sprite2D).self_modulate = muzzle_spark_color
	if dot_texture != null:
		for i: int in _rng.randi_range(muzzle_dots.x, muzzle_dots.y):
			var heading: float = angle + _rng.randf_range(-muzzle_cone, muzzle_cone) * 1.3
			var dot: Dictionary = _spawn(dot_texture, at,
				Vector2.from_angle(heading) * _rng.randf_range(muzzle_dot_speed.x, muzzle_dot_speed.y) + Vector2(0.0, -120.0),
				_rng.randf_range(dot_time.x, dot_time.y), _rng.randf_range(muzzle_dot_size.x, muzzle_dot_size.y), z, Kind.DOT)
			(dot.sprite as Sprite2D).self_modulate = muzzle_spark_color


## Eating: a few little white bits spat from [param mouth] (global), forward ([param facing]
## 1 = right) and up, falling. Drawn in front of [param draw_z].
func spit(mouth: Vector2, facing: int, draw_z: int) -> void:
	if spit_textures.is_empty() and dot_texture == null:
		return
	var forward: float = 0.0 if facing >= 0 else PI
	var up: float = -0.45 * float(signi(facing) if facing != 0 else 1)
	for i: int in _rng.randi_range(spit_count.x, spit_count.y):
		var heading: float = forward + up + _rng.randf_range(-spit_cone, spit_cone) * 0.5
		var texture: Texture2D = spit_textures[_rng.randi() % spit_textures.size()] if not spit_textures.is_empty() else dot_texture
		var start: Vector2 = mouth + Vector2(_rng.randf_range(-spit_scatter.x, spit_scatter.x), _rng.randf_range(-spit_scatter.y, spit_scatter.y))
		var bit: Dictionary = _spawn(texture, start,
			Vector2.from_angle(heading) * _rng.randf_range(spit_speed.x, spit_speed.y),
			_rng.randf_range(spit_time.x, spit_time.y), _rng.randf_range(spit_size.x, spit_size.y), draw_z + z_above, Kind.SPIT)
		(bit.sprite as Sprite2D).self_modulate = spit_color
		bit.alpha = _rng.randf_range(spit_alpha.x, spit_alpha.y)
		_pose(bit, 0.0)


## A particle's base direction: mostly back against [param dir] (toward the attacker),
## sometimes along it.
func _side(dir: Vector2) -> Vector2:
	var along: float = along_hit_share if _back_share < 0.0 else 1.0 - _back_share
	if _rng.randf() >= along:
		return -dir
	return dir.bounce(_surface) if _surface != Vector2.ZERO else dir


func _spawn(texture: Texture2D, at: Vector2, velocity: Vector2, life: float, size: float,
		z: int, kind: Kind) -> Dictionary:
	var entry: Dictionary = {}
	for candidate: Dictionary in _sprites:
		if not (candidate.sprite as Sprite2D).visible:
			entry = candidate
			break
	if entry.is_empty():
		entry = _sprites[_next_sprite]
		_next_sprite = (_next_sprite + 1) % _sprites.size()
	var sprite: Sprite2D = entry.sprite
	sprite.texture = texture
	sprite.global_position = at
	sprite.rotation = 0.0
	sprite.z_index = z
	sprite.self_modulate = Color.WHITE
	sprite.material = null
	sprite.visible = true
	entry.kind = kind
	entry.velocity = velocity
	entry.age = 0.0
	entry.life = maxf(life, 0.01)
	entry.size = size
	entry.spin = 0.0
	entry.alpha = 1.0
	entry.stretch = Vector2.ONE
	_pose(entry, 0.0)
	return entry


func _flash_light(at: Vector2, energy: float) -> void:
	var entry: Dictionary = {}
	for candidate: Dictionary in _lights:
		if not (candidate.light as PointLight2D).enabled:
			entry = candidate
			break
	if entry.is_empty():
		entry = _lights[_next_light]
		_next_light = (_next_light + 1) % _lights.size()
	var light: PointLight2D = entry.light
	light.global_position = at
	light.color = light_color
	light.texture_scale = light_radius * 2.0 / light.texture.get_width()
	light.energy = energy
	light.enabled = true
	entry.age = 0.0
	entry.life = glow_time
	entry.energy = energy


func _process(delta: float) -> void:
	for entry: Dictionary in _sprites:
		var sprite: Sprite2D = entry.sprite
		if not sprite.visible:
			continue
		entry.age = float(entry.age) + delta
		var t: float = float(entry.age) / float(entry.life)
		if t >= 1.0:
			sprite.visible = false
			continue
		match entry.kind:
			Kind.STREAK:
				var velocity: Vector2 = (entry.velocity as Vector2) * exp(-streak_drag * delta)
				entry.velocity = velocity
				sprite.position += velocity * delta
			Kind.DOT:
				var velocity: Vector2 = (entry.velocity as Vector2) * exp(-1.5 * delta) + Vector2(0.0, dot_gravity * delta)
				entry.velocity = velocity
				sprite.position += velocity * delta
			Kind.SPIT:
				var drift: Vector2 = (entry.velocity as Vector2) * exp(-spit_drag * delta) + Vector2(0.0, spit_gravity * delta)
				entry.velocity = drift
				sprite.position += drift * delta
			_:
				sprite.rotation += float(entry.spin) * delta
		_pose(entry, t)
	for entry: Dictionary in _lights:
		var light: PointLight2D = entry.light
		if not light.enabled:
			continue
		entry.age = float(entry.age) + delta
		var t: float = float(entry.age) / float(entry.life)
		if t >= 1.0:
			light.enabled = false
			continue
		light.energy = float(entry.energy) * (1.0 - t) * (1.0 - t)


func _pose(entry: Dictionary, t: float) -> void:
	var sprite: Sprite2D = entry.sprite
	var size: float = entry.size
	match entry.kind:
		Kind.GLOW:
			# Blooms out fast and fades.
			sprite.scale = Vector2.ONE * size * lerpf(0.55, 1.15, 1.0 - pow(1.0 - t, 3.0))
			sprite.modulate.a = float(entry.alpha) * minf(t / 0.1, 1.0) * (1.0 - smoothstep(0.15, 1.0, t))
		Kind.FLASH:
			# Pops open and is gone.
			sprite.scale = Vector2.ONE * size * lerpf(0.6, 1.0, minf(t * 4.0, 1.0))
			sprite.modulate.a = 1.0 - smoothstep(0.2, 1.0, t)
		Kind.STREAK:
			# Pointing along its flight, long while fast, thinning and fading as it slows.
			var velocity: Vector2 = entry.velocity
			sprite.rotation = velocity.angle()
			var length: float = clampf(velocity.length() / 900.0, 0.25, 1.6)
			sprite.scale = Vector2(length * size, size * streak_thickness * lerpf(1.0, 0.4, t))
			sprite.modulate.a = 1.0 - smoothstep(0.4, 1.0, t)
		Kind.DOT:
			var velocity: Vector2 = entry.velocity
			sprite.rotation = velocity.angle()
			var stretch: float = 1.0 + clampf(velocity.length() / 600.0, 0.0, 0.3)
			sprite.scale = Vector2(stretch, 1.0) * size * lerpf(1.0, 0.5, t)
			sprite.modulate.a = 1.0 - smoothstep(0.6, 1.0, t)
		Kind.SPIT:
			# A droplet along its flight, shrinking a little, fading the whole time.
			var flight: Vector2 = entry.velocity
			sprite.rotation = flight.angle()
			var shrink: float = size * lerpf(1.0, 0.7, t)
			sprite.scale = Vector2(shrink * (1.0 + flight.length() * spit_stretch), shrink)
			sprite.modulate.a = float(entry.alpha) * (1.0 - smoothstep(0.1, 1.0, t))
		Kind.FLARE:
			# Flicks on, widens a little, fades.
			sprite.scale = (entry.stretch as Vector2) * lerpf(0.8, 1.1, 1.0 - pow(1.0 - t, 2.0))
			sprite.modulate.a = float(entry.alpha) * minf(t / 0.08, 1.0) * (1.0 - smoothstep(0.2, 1.0, t))
