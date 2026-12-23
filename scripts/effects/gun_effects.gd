class_name GunEffects
extends Node2D
## What a gunshot looks like ([method fire]): a muzzle flash (the painted flash over a soft
## orange glow, both pointing along the shot, with a brief warm light), a bullet sprite
## flying to where the shot stopped, a spent cartridge thrown out of the gun, and smoke blown out of the barrel that slows as it
## swells and drifts on the same way, growing until it is gone. Hangs
## in the air a while and thins out slowly (like the battle haze, on a shorter clock). All pooled.
## Normal blending, like the impact burst: additive washed out to white over a bright sky.

@export var flash_texture: Texture2D = preload("res://assets/effects/muzzle_flash.png")
@export var glow_texture: Texture2D = preload("res://assets/effects/muzzle_glow.png")
@export var bullet_texture: Texture2D = preload("res://assets/effects/bullet.png")
@export var casing_texture: Texture2D = preload("res://assets/effects/casing.png")
@export var smoke_textures: Array[Texture2D] = [preload("res://assets/effects/smoke_puff_0.png"),
	preload("res://assets/effects/smoke_puff_1.png"), preload("res://assets/effects/smoke_puff_2.png"),
	preload("res://assets/effects/smoke_puff_3.png"), preload("res://assets/effects/smoke_puff_4.png")]
## Drawn this far above the shooter's depth (its painter is at RigPainter.RIG_Z within it).
@export var z_above: int = 200

@export_group("Flash")
## The point of each texture (px) that sits on the muzzle: the flash's base, the glow's
## dense end. Both point right in their textures.
@export var flash_anchor: Vector2 = Vector2(85.0, 120.0)
@export var glow_anchor: Vector2 = Vector2(62.0, 128.0)
@export var flash_scale: float = 0.6
@export var glow_scale: float = 0.75
## Seconds each shows (fading out).
@export var flash_time: float = 0.06
@export var glow_time: float = 0.11
## A soft yellow gaussian glow around the barrel, like light given off: its colour,
## radius (px), opacity and time.
@export var halo_color: Color = Color(1.0, 0.9, 0.45)
@export var halo_radius: float = 75.0
@export var halo_alpha: float = 0.9
@export var halo_time: float = 0.1
@export var light_color: Color = Color(1.0, 0.85, 0.5)
@export var light_energy: float = 1.4
@export var light_radius: float = 240.0
@export var light_time: float = 0.08

@export_group("Bullet")
## The bullet's head (px in its texture, pointing right); its speed (px/s, only for the
## look: the shot itself lands at once) and scale.
@export var bullet_head: Vector2 = Vector2(196.0, 122.0)
## Its length from tail to head (px in its texture).
@export var bullet_length: float = 137.0
@export var bullet_speed: float = 7000.0
@export var bullet_scale: float = 0.7

@export_group("Smoke")
## Neutral light grey (the puff textures are greyscale).
@export var smoke_color: Color = Color(0.68, 0.68, 0.68, 0.3)
@export var smoke_count: int = 4
## Size (scale of the ~126 px puffs) at the start and end, and life (s).
@export var smoke_scale: Vector2 = Vector2(0.06, 1.5)
@export var smoke_time: Vector2 = Vector2(3.5, 6.0)
## Share of its life it stays fully thick before thinning out (slowly, to the end).
@export_range(0.0, 1.0) var smoke_hold: float = 0.3
## Blown out along the shot at up to this (px/s), slowing at `smoke_drag` per s as it
## swells, down to a slow drift (px/s) that keeps going the same way until it is gone.
@export var smoke_push: float = 340.0
@export var smoke_drag: float = 5.0
@export var smoke_drift: float = 14.0

@export_group("Casing")
## Drawn this far above the shooter's depth (not z_above): the depth it was fired at (a
## mesa's, or the ground's), behind the characters there (their painter is RIG_Z over it)
## and anything nearer.
@export var casing_z: int = 1
## Thrown back over the shooter's shoulder: speeds (px/s) back and up, spin (rad/s).
@export var casing_back: Vector2 = Vector2(90.0, 190.0)
@export var casing_up: Vector2 = Vector2(260.0, 360.0)
@export var casing_spin: float = 22.0
@export var casing_gravity: float = 1500.0
@export var casing_scale: float = 1.0
## Share of the landing speed it bounces back with, and how many times.
@export_range(0.0, 1.0) var casing_bounce: float = 0.35
@export var casing_bounces: int = 2
## Seconds it lies on the ground, then fades over casing_fade.
@export var casing_rest: Vector2 = Vector2(3.0, 5.0)
@export var casing_fade: float = 0.8

const MAX_FLASHES: int = 4
const MAX_SMOKE: int = 120
const MAX_CASINGS: int = 24
const MAX_BULLETS: int = 8

class Flash:
	var flash: Sprite2D
	var glow: Sprite2D
	var halo: Sprite2D
	var light: PointLight2D
	var follow: Callable
	var age: float = INF

class Casing:
	var sprite: Sprite2D
	var velocity: Vector2
	var spin: float = 0.0
	var bounces: int = 0
	var resting: bool = false
	var rest_left: float = 0.0
	var age: float = INF

class Bullet:
	var sprite: Sprite2D
	var from: Vector2
	var direction: Vector2
	var length: float = 0.0
	var age: float = INF

class Puff:
	var sprite: Sprite2D
	var velocity: Vector2
	var age: float = INF
	var life: float = 1.0
	var spin: float = 0.0

var _flashes: Array[Flash] = []
var _puffs: Array[Puff] = []
var _bullets: Array[Bullet] = []
var _casings: Array[Casing] = []
var _next_casing: int = 0
var _next_bullet: int = 0
var _next_flash: int = 0
var _next_puff: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in MAX_FLASHES:
		var flash := Flash.new()
		var gauss: Texture2D = Pickup.gaussian_texture()
		flash.halo = _make_sprite(gauss, gauss.get_size() * 0.5)
		flash.glow = _make_sprite(glow_texture, glow_anchor)
		flash.flash = _make_sprite(flash_texture, flash_anchor)
		for glowing: Sprite2D in [flash.halo, flash.glow, flash.flash]:
			glowing.material = NightGlow.material()  # (as bright at night)
		flash.light = PointLight2D.new()
		flash.light.texture = Pickup.gaussian_texture()
		flash.light.texture_scale = light_radius * 2.0 / flash.light.texture.get_width()
		flash.light.color = light_color
		flash.light.enabled = false
		add_child(flash.light)
		_flashes.append(flash)
	for i: int in MAX_SMOKE:
		var puff := Puff.new()
		puff.sprite = Sprite2D.new()
		puff.sprite.visible = false
		puff.sprite.z_index = -2  # under the flash, the bullet and the muzzle sparks (still over the shooter)
		add_child(puff.sprite)
		_puffs.append(puff)
	for i: int in MAX_BULLETS:
		var bullet := Bullet.new()
		bullet.sprite = _make_sprite(bullet_texture, bullet_head)
		bullet.sprite.material = NightGlow.material()  # (a tracer: as bright at night)
		_bullets.append(bullet)
	for i: int in MAX_CASINGS:
		var casing := Casing.new()
		casing.sprite = _make_sprite(casing_texture, casing_texture.get_size() * 0.5)
		_casings.append(casing)
	set_process(false)


## A hidden sprite of [param texture], drawn so that its point [param anchor] (px) is at
## its position.
func _make_sprite(texture: Texture2D, anchor: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.offset = texture.get_size() * 0.5 - anchor
	sprite.visible = false
	add_child(sprite)
	return sprite


## A shot from [param muzzle] to [param end] (global), by a shooter drawn at [param draw_z].
## [param follow] (optional) returns where the muzzle is now: the flash, glow and light
## stay on it through the recoil (Vector2.INF: stay put). A cartridge flies out of
## [param eject_at] unless it is Vector2.INF. The flash and glow point along [param barrel]
## (the gun's barrel, global) if given, else along the shot.
func fire(muzzle: Vector2, end: Vector2, draw_z: int, follow: Callable = Callable(),
		eject_at: Vector2 = Vector2.INF, barrel: Vector2 = Vector2.ZERO) -> void:
	z_index = draw_z + z_above
	var direction: Vector2 = (end - muzzle).normalized()
	var angle: float = direction.angle()
	var flash_angle: float = barrel.angle() if barrel != Vector2.ZERO else angle
	# Flash and glow, pointing along the shot, a little different each time.
	var flash: Flash = _flashes[_next_flash]
	_next_flash = (_next_flash + 1) % MAX_FLASHES
	flash.age = 0.0
	flash.follow = follow
	var flip: bool = _rng.randf() < 0.5
	for sprite: Sprite2D in [flash.glow, flash.flash]:
		sprite.global_position = muzzle
		sprite.rotation = flash_angle + _rng.randf_range(-0.03, 0.03)
		# Flipped, the anchor's row mirrors: mirror the offset with it.
		if sprite.flip_v != flip:
			sprite.offset.y = -sprite.offset.y
		sprite.flip_v = flip
		sprite.modulate = Color.WHITE
		sprite.visible = true
	flash.flash.scale = Vector2(_rng.randf_range(0.85, 1.2), _rng.randf_range(0.85, 1.1)) * flash_scale
	flash.glow.scale = Vector2.ONE * glow_scale * _rng.randf_range(0.9, 1.1)
	flash.halo.global_position = muzzle
	flash.halo.scale = Vector2.ONE * halo_radius * 2.0 / flash.halo.texture.get_width()
	flash.halo.modulate = Color(halo_color, halo_alpha)
	flash.halo.visible = true
	flash.light.global_position = muzzle
	flash.light.energy = light_energy
	flash.light.enabled = true
	# Bullet.
	var bullet: Bullet = _bullets[_next_bullet]
	_next_bullet = (_next_bullet + 1) % MAX_BULLETS
	bullet.from = muzzle
	bullet.direction = direction
	bullet.length = muzzle.distance_to(end)
	bullet.age = 0.0
	bullet.sprite.rotation = angle
	_pose_bullet(bullet)
	# Cartridge, back over the shoulder.
	if eject_at != Vector2.INF:
		var casing: Casing = _casings[_next_casing]
		_next_casing = (_next_casing + 1) % MAX_CASINGS
		var back: float = -signf(direction.x) if direction.x != 0.0 else -1.0
		casing.velocity = Vector2(back * _rng.randf_range(casing_back.x, casing_back.y), -_rng.randf_range(casing_up.x, casing_up.y))
		casing.spin = _rng.randf_range(0.6, 1.0) * casing_spin * back
		casing.bounces = 0
		casing.resting = false
		casing.rest_left = _rng.randf_range(casing_rest.x, casing_rest.y)
		casing.age = 0.0
		casing.sprite.global_position = eject_at
		casing.sprite.z_as_relative = false
		casing.sprite.z_index = draw_z + casing_z
		casing.sprite.rotation = angle
		casing.sprite.scale = Vector2.ONE * casing_scale
		casing.sprite.modulate = Color.WHITE
		casing.sprite.visible = true
	# Smoke.
	for k: int in smoke_count:
		var puff: Puff = _puffs[_next_puff]
		_next_puff = (_next_puff + 1) % MAX_SMOKE
		puff.age = 0.0
		puff.life = _rng.randf_range(smoke_time.x, smoke_time.y)
		# Strung out along the shot: the fastest goes furthest.
		puff.velocity = direction.rotated(_rng.randf_range(-0.12, 0.12)) * smoke_push * lerpf(0.35, 1.0, (float(k) + _rng.randf()) / float(smoke_count))
		puff.spin = _rng.randf_range(-0.25, 0.25)
		puff.sprite.texture = smoke_textures[_rng.randi_range(0, smoke_textures.size() - 1)]
		puff.sprite.global_position = muzzle  # right out of the barrel
		puff.sprite.scale = Vector2.ONE * smoke_scale.x
		puff.sprite.rotation = _rng.randf() * TAU
		puff.sprite.visible = true
	set_process(true)


func _process(delta: float) -> void:
	var busy: bool = false
	for flash: Flash in _flashes:
		if flash.age == INF:
			continue
		flash.age += delta
		if flash.follow.is_valid():
			var at: Vector2 = flash.follow.call()
			if at != Vector2.INF:
				flash.flash.global_position = at
				flash.glow.global_position = at
				flash.halo.global_position = at
				flash.light.global_position = at
		var k: float = flash.age / flash_time
		flash.flash.visible = k < 1.0
		flash.flash.modulate.a = 1.0 - k * k
		var g: float = flash.age / glow_time
		flash.glow.visible = g < 1.0
		flash.glow.modulate.a = 1.0 - g
		var f: float = flash.age / halo_time
		flash.halo.visible = f < 1.0
		flash.halo.modulate.a = halo_alpha * (1.0 - f * f)
		flash.light.energy = light_energy * maxf(1.0 - flash.age / light_time, 0.0)
		if flash.age >= maxf(maxf(flash_time, glow_time), maxf(halo_time, light_time)):
			flash.light.enabled = false
			flash.age = INF
		else:
			busy = true
	for puff: Puff in _puffs:
		if puff.age == INF:
			continue
		puff.age += delta
		var t: float = puff.age / puff.life
		if t >= 1.0:
			puff.sprite.visible = false
			puff.age = INF
			continue
		busy = true
		var speed: float = puff.velocity.length()
		if speed > smoke_drift:
			puff.velocity *= maxf(lerpf(speed, smoke_drift, 1.0 - exp(-smoke_drag * delta)), smoke_drift) / speed
		puff.sprite.global_position += puff.velocity * delta
		puff.sprite.rotation += puff.spin * delta
		# Starts as a wisp at the muzzle, swells as it slows, then keeps growing steadily
		# until it is gone.
		var grow: float = 0.35 * (1.0 - exp(-t * 7.0)) + 0.65 * t
		puff.sprite.scale = Vector2.ONE * lerpf(smoke_scale.x, smoke_scale.y, grow)
		var thin: float = 1.0 - smoothstep(smoke_hold, 1.0, t)
		puff.sprite.modulate = Color(smoke_color, smoke_color.a * minf(t * 25.0, 1.0) * thin)
	if not _casings.is_empty():
		busy = _update_casings(delta) or busy
	for bullet: Bullet in _bullets:
		if bullet.age == INF:
			continue
		bullet.age += delta
		_pose_bullet(bullet)
		busy = busy or bullet.age != INF
	if not busy:
		set_process(false)


## Flies, spins, bounces on the ground (one-way tops too) and lies a while before fading.
## Returns whether any casing is still out.
func _update_casings(delta: float) -> bool:
	var any: bool = false
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for casing: Casing in _casings:
		if casing.age == INF:
			continue
		any = true
		casing.age += delta
		var sprite: Sprite2D = casing.sprite
		if casing.resting:
			casing.rest_left -= delta
			sprite.modulate.a = clampf(1.0 + casing.rest_left / casing_fade, 0.0, 1.0)
			if casing.rest_left <= -casing_fade:
				sprite.visible = false
				casing.age = INF
			continue
		if casing.age > 6.0:
			casing.rest_left = 0.0
			casing.resting = true  # never landed (fell off the world): fade it
			continue
		casing.velocity.y += casing_gravity * delta
		var from: Vector2 = sprite.global_position
		var to: Vector2 = from + casing.velocity * delta
		sprite.rotation += casing.spin * delta
		if casing.velocity.y > 0.0:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to + Vector2(0.0, 2.0), GroundProbe.GROUND_MASK))
			if not hit.is_empty() and (hit.normal as Vector2).y < -0.5:
				to = (hit.position as Vector2) + Vector2(0.0, -2.0)
				casing.bounces += 1
				if casing.bounces > casing_bounces or casing.velocity.y < 120.0:
					casing.resting = true
					sprite.rotation = roundf(sprite.rotation / PI) * PI  # lying on its side
				else:
					casing.velocity = Vector2(casing.velocity.x * 0.5, -casing.velocity.y * casing_bounce)
					casing.spin *= 0.5
		sprite.global_position = to
	return any


## Places the bullet's head where it has got to, its tail cut short near the muzzle; hides
## it once it reaches the end.
func _pose_bullet(bullet: Bullet) -> void:
	var travelled: float = bullet.age * bullet_speed
	if travelled >= bullet.length or bullet.length < 1.0:
		bullet.sprite.visible = false
		bullet.age = INF
		return
	bullet.sprite.global_position = bullet.from + bullet.direction * travelled
	var full: float = bullet_length * bullet_scale
	bullet.sprite.scale = Vector2(bullet_scale * clampf(travelled / full, 0.15, 1.0), bullet_scale)
	bullet.sprite.visible = true
