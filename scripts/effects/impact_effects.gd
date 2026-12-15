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

enum Kind { GLOW, FLASH, STREAK, DOT }

@export var flash_texture: Texture2D
@export var streak_texture: Texture2D
@export var dot_texture: Texture2D
## Drawn this far above the target's depth: in front of the character (its painter is at
## RigPainter.RIG_Z within it).
@export var z_above: int = 200
## Share of streaks and dots that fly the way the hit drives (into and past the body);
## the rest fly back toward the attacker.
@export_range(0.0, 1.0) var along_hit_share: float = 0.25
## Most effect sprites, and lights, alive at once.
@export var max_sprites: int = 160
@export var max_lights: int = 4

@export_group("Glow")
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

@export_group("Streaks")
@export var streak_color: Color = Color(1.0, 0.92, 0.7)
## Count at strength 0 and 1; speed range (px/s); life range (s); spread (rad) around
## their side's direction.
@export var streak_count: Vector2i = Vector2i(5, 16)
@export var streak_speed: Vector2 = Vector2(700.0, 1600.0)
@export var streak_time: Vector2 = Vector2(0.08, 0.18)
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

@export_group("Dots")
@export var dot_color: Color = Color.WHITE
@export var dot_count: Vector2i = Vector2i(1, 4)
@export var dot_speed: Vector2 = Vector2(150.0, 520.0)
@export var dot_time: Vector2 = Vector2(0.26, 0.58)
@export var dot_scale: Vector2 = Vector2(0.5, 0.85)
@export var dot_gravity: float = 1500.0

var _back_share: float = -1.0
var _surface: Vector2 = Vector2.ZERO
var _sprites: Array[Dictionary] = []  # {sprite, kind, velocity, age, life, size, spin, alpha}
var _next_sprite: int = 0
var _lights: Array[Dictionary] = []  # {light, age, life, energy}
var _next_light: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in max_sprites:
		var sprite := Sprite2D.new()
		sprite.visible = false
		add_child(sprite)
		_sprites.append({"sprite": sprite, "kind": Kind.DOT, "velocity": Vector2.ZERO, "age": 0.0,
			"life": 1.0, "size": 1.0, "spin": 0.0, "alpha": 1.0})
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
		back_share: float = -1.0, surface: Vector2 = Vector2.ZERO) -> void:
	_back_share = back_share
	_surface = surface.normalized()
	var s: float = clampf(strength, 0.0, 1.0)
	var z: int = draw_z + z_above
	var dir: Vector2 = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
	# Glow and light.
	var glow: Dictionary = _spawn(Pickup.gaussian_texture(), at, Vector2.ZERO, glow_time,
		lerpf(glow_radius.x, glow_radius.y, s) * 2.0 / 128.0, z - 1, Kind.GLOW)
	(glow.sprite as Sprite2D).self_modulate = Color(glow_color, 1.0)
	glow.alpha = glow_color.a
	_flash_light(at, lerpf(light_energy.x, light_energy.y, s))
	# The impact flash.
	if flash_texture != null:
		var flash: Dictionary = _spawn(flash_texture, at, Vector2.ZERO, flash_time,
			lerpf(flash_scale.x, flash_scale.y, s), z + 1, Kind.FLASH)
		(flash.sprite as Sprite2D).rotation = _rng.randf() * TAU
		(flash.sprite as Sprite2D).self_modulate = flash_color
		flash.spin = _rng.randf_range(2.0, 5.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
	# Streaks shooting off.
	if streak_texture != null:
		for i: int in roundi(lerpf(streak_count.x, streak_count.y, s)):
			var angle: float = _side(dir).angle() + _rng.randf_range(-streak_spread, streak_spread)
			var speed: float = _rng.randf_range(streak_speed.x, streak_speed.y) * lerpf(0.7, 1.0, s)
			var streak: Dictionary = _spawn(streak_texture, at, Vector2.from_angle(angle) * speed,
				_rng.randf_range(streak_time.x, streak_time.y), _rng.randf_range(0.6, 1.0), z, Kind.STREAK)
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
	sprite.visible = true
	entry.kind = kind
	entry.velocity = velocity
	entry.age = 0.0
	entry.life = maxf(life, 0.01)
	entry.size = size
	entry.spin = 0.0
	entry.alpha = 1.0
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
			sprite.scale = Vector2(length * size, size * lerpf(1.0, 0.4, t))
			sprite.modulate.a = 1.0 - smoothstep(0.4, 1.0, t)
		Kind.DOT:
			var velocity: Vector2 = entry.velocity
			sprite.rotation = velocity.angle()
			var stretch: float = 1.0 + clampf(velocity.length() / 600.0, 0.0, 0.3)
			sprite.scale = Vector2(stretch, 1.0) * size * lerpf(1.0, 0.5, t)
			sprite.modulate.a = 1.0 - smoothstep(0.6, 1.0, t)
