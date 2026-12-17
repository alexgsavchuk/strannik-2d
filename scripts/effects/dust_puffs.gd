class_name DustPuffs
extends Node2D
## Faint, low puffs of dust kicked up under characters' feet: on footsteps (fainter
## walking, stronger running) and a spread of them on landing. Each puff is randomized
## (count, size, width, opacity, place, drift), so they read as loose dust hugging the
## ground rather than identical blobs. Pooled.
## Connect a [HumanoidRig]'s footstep and landed signals with [method watch].
## [method puff_steam] makes the same puffs as faint steam (e.g. from droppings),
## [method puff_hit] a cloud off a body struck by a blow, and [method puff_impact] dust
## where a body slams into the ground or a wall (the rig's impacted signal).

## Puff textures; each puff picks one.
@export var textures: Array[Texture2D] = []
## Neutral dust tint (alpha is set per puff).
@export var tint: Color = Color(0.62, 0.62, 0.61)
@export_group("Footsteps")
## Opacity and size at strength 0.4 (walking) and 1 (running), before randomizing.
@export var step_alpha: Vector2 = Vector2(0.15, 0.28)
@export var step_scale: Vector2 = Vector2(0.36, 0.52)
## Puffs per step, min and max, walking and running. Walking sometimes skips a step.
@export var step_puffs_walking: Vector2i = Vector2i(0, 1)
@export var step_puffs_running: Vector2i = Vector2i(1, 3)
@export_group("Landing")
@export var land_puffs: Vector2i = Vector2i(3, 7)
@export var land_alpha: Vector2 = Vector2(0.18, 0.32)
@export var land_scale: Vector2 = Vector2(0.4, 0.62)
## Sideways speed (px/s) of landing puffs at full strength.
@export var land_spread_speed: float = 80.0
@export_group("Hits")
## A cloud shaken out where a blow lands on a body: puffs (min, max, by the blow's
## strength), drawn in front of it, drifting the way the blow drives.
@export var hit_puffs: Vector2i = Vector2i(3, 6)
@export var hit_alpha: Vector2 = Vector2(0.2, 0.34)
@export var hit_scale: Vector2 = Vector2(0.46, 0.74)
## Earthier and darker than footstep dust, so it shows against the sky too.
@export var hit_tint: Color = Color(0.5, 0.46, 0.4)
@export var hit_speed: Vector2 = Vector2(40.0, 130.0)
@export_group("Impacts")
## A body slamming into the ground or a wall (knocked back, or as a ragdoll): puffs (min,
## max, by strength) spreading along the surface.
@export var impact_puffs: Vector2i = Vector2i(2, 6)
@export var impact_alpha: Vector2 = Vector2(0.22, 0.4)
@export var impact_scale: Vector2 = Vector2(0.4, 0.68)
@export var impact_spread_speed: float = 90.0
@export var impact_tint: Color = Color(0.52, 0.48, 0.42)
@export_group("Stomp")
## A stomp landing: a big cloud, many large puffs (min, max, by strength) bursting out
## low along the ground both ways, some rising.
@export var stomp_puffs: Vector2i = Vector2i(8, 16)
@export var stomp_alpha: Vector2 = Vector2(0.3, 0.5)
@export var stomp_scale: Vector2 = Vector2(0.8, 1.2)
## Each puff's opacity is also × a random share in this range (some much fainter).
@export var stomp_alpha_vary: Vector2 = Vector2(0.3, 1.0)
@export var stomp_spread_speed: Vector2 = Vector2(120.0, 340.0)
@export var stomp_width: float = 70.0
## The cloud's size follows the drop: x1 at stomp_size_drop px, within stomp_size_range.
@export var stomp_size_drop: float = 260.0
@export var stomp_size_range: Vector2 = Vector2(0.35, 0.95)
@export_group("Steam")
## Steam puffs: a paler, cooler tint, faint, small and narrow (taller than wide), rising
## slowly with a sway and growing as they thin out.
@export var steam_tint: Color = Color(0.86, 0.88, 0.9)
@export var steam_alpha: Vector2 = Vector2(0.18, 0.3)
@export var steam_scale: Vector2 = Vector2(0.13, 0.2)
@export var steam_aspect: Vector2 = Vector2(0.55, 0.85)
@export var steam_rise: Vector2 = Vector2(16.0, 30.0)
@export var steam_life: Vector2 = Vector2(1.3, 2.3)
@export var steam_growth: float = 2.6
## Sideways sway (px/s) and its speed (rad/s).
@export var steam_sway: float = 7.0
@export var steam_sway_speed: float = 2.2

@export_group("Randomness")
## Each puff's opacity and size are multiplied by a random factor in these ranges.
@export var alpha_jitter: Vector2 = Vector2(0.5, 1.25)
@export var scale_jitter: Vector2 = Vector2(0.7, 1.35)
## Width over height: puffs are flattened, hugging the ground.
@export var aspect: Vector2 = Vector2(1.2, 1.8)
## Random sideways scatter (px) around the foot.
@export var scatter: float = 14.0
@export_group("Motion")
## Lifetime (s, min and max), growth (end size / start size), rise speed (px/s).
@export var life: Vector2 = Vector2(0.5, 1.1)
@export var growth: float = 1.5
@export var rise_speed: float = 6.0
## Share of a puff's drawn height that sits above the ground (lower = closer to it).
@export_range(0.0, 0.5) var ground_offset: float = 0.12
## Draw order relative to the character: most puffs behind the legs, some in front
## (that share, fainter by front_alpha so they don't veil the legs).
@export var z_behind: int = 5
@export var z_front: int = 175
@export_range(0.0, 1.0) var front_share: float = 0.3
@export_range(0.0, 1.0) var front_alpha: float = 0.6

## Ground debris per footstep (share of GroundDebris.count's low end: walking, running).
@export var step_debris: Vector2 = Vector2(0.3, 0.85)
## How hard footstep bits fly (share of GroundDebris' launch speed: walking, running).
@export var step_debris_kick: Vector2 = Vector2(0.75, 1.05)
## Bits of earth kicked up with the floor puffs (landings, impacts on the ground,
## stomps). Optional; the test level sets it.
var debris: GroundDebris
var _puffs: Array[Dictionary] = []  # {sprite, velocity, age, life, size, aspect, alpha, spin}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Makes puffs for [param rig]'s footsteps, landings and impacts (into walls, and its
## ragdoll's hits on the ground).
func watch(rig: HumanoidRig) -> void:
	rig.footstep.connect(_on_footstep)
	rig.landed.connect(_on_landed)
	rig.impacted.connect(puff_impact)


## A cloud of dust shaken out of a body hit at [param at] (world), driven along
## [param direction], with [param strength] 0..1, on something drawn at [param draw_z],
## tinted [param color] (default: hit_tint).
func puff_hit(at: Vector2, direction: Vector2, strength: float, draw_z: int, color: Color = Color(0, 0, 0, 0)) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	var dir: Vector2 = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
	var count: int = _rng.randi_range(hit_puffs.x, maxi(hit_puffs.x, roundi(lerpf(hit_puffs.x, hit_puffs.y, s))))
	for i: int in count:
		var heading: Vector2 = dir.rotated(_rng.randf_range(-0.9, 0.9))
		var velocity: Vector2 = heading * _rng.randf_range(hit_speed.x, hit_speed.y) * lerpf(0.6, 1.0, s) \
			+ Vector2(0.0, -rise_speed * 2.0)
		var puff: Dictionary = _spawn(at, velocity, lerpf(hit_scale.x, hit_scale.y, s),
			lerpf(hit_alpha.x, hit_alpha.y, s), draw_z, false)
		if not puff.is_empty():
			puff.color = color if color.a > 0.0 else hit_tint
		_place_free(puff, at + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-14.0, 14.0)),
			draw_z + z_front, 1.0)


## Dust where a body slams into a surface at [param at] (world) whose normal is
## [param normal] (up for the ground), with [param strength] 0..1, drawn at [param draw_z].
## A [param spray] direction (unit) throws the dust and dirt that way instead of straight
## out along the normal (a shot: back toward the shooter).
func puff_impact(at: Vector2, normal: Vector2, strength: float, draw_z: int,
		spray: Vector2 = Vector2.ZERO) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	var surface_n: Vector2 = normal.normalized() if normal.length() > 0.01 else Vector2.UP
	var n: Vector2 = spray.normalized() if spray != Vector2.ZERO else surface_n
	var along := Vector2(-n.y, n.x)
	var count: int = _rng.randi_range(impact_puffs.x, maxi(impact_puffs.x, roundi(lerpf(impact_puffs.x, impact_puffs.y, s))))
	var floor_like: bool = surface_n.y < -0.6
	if debris != null and floor_like:
		debris.throw(at, surface_n, s, draw_z, 1.0, 1.0, spray)
	for i: int in count:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var velocity: Vector2 = along * side * impact_spread_speed * lerpf(0.4, 1.0, s) * _rng.randf_range(0.3, 1.0) \
			+ n * rise_speed * _rng.randf_range(0.5, 2.5)
		var spot: Vector2 = at + along * side * _rng.randf_range(2.0, scatter * 1.5)
		var puff: Dictionary = _spawn(spot, velocity, lerpf(impact_scale.x, impact_scale.y, s),
			lerpf(impact_alpha.x, impact_alpha.y, s), draw_z, floor_like)
		if not puff.is_empty():
			puff.color = impact_tint
		if not floor_like:
			# Against a wall: centered on the contact, not sunk into a ground line.
			_place_free(puff, spot + surface_n * 6.0, draw_z + (z_front if _rng.randf() < front_share else z_behind), 1.0)


## A stomp landing at [param at] (on the ground) with [param strength] 0..1, after a drop
## of [param drop] px: the cloud's size, reach and puff count grow in proportion to the
## drop (drop ÷ stomp_size_drop, clamped to stomp_size_range).
func puff_stomp(at: Vector2, strength: float, draw_z: int, drop: float = -1.0) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	var grow: float = 1.0 if drop < 0.0 else clampf(drop / maxf(stomp_size_drop, 1.0), stomp_size_range.x, stomp_size_range.y)
	if debris != null:
		debris.throw(at, Vector2.UP, s, draw_z, 2.0 * grow)
	var count: int = roundi(lerpf(stomp_puffs.x, stomp_puffs.y, s) * clampf(grow, 0.6, 1.8))
	for i: int in count:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var out: float = _rng.randf()
		var velocity := Vector2(side * lerpf(stomp_spread_speed.x, stomp_spread_speed.y, out) * lerpf(0.6, 1.0, s) * sqrt(grow),
			-rise_speed * _rng.randf_range(0.5, 3.0))
		var spot: Vector2 = at + Vector2(side * out * stomp_width * grow, 0.0)
		var puff: Dictionary = _spawn(spot, velocity, lerpf(stomp_scale.x, stomp_scale.y, s) * grow * _rng.randf_range(0.8, 1.15),
			lerpf(stomp_alpha.x, stomp_alpha.y, s) * _rng.randf_range(stomp_alpha_vary.x, stomp_alpha_vary.y), draw_z, true)
		if not puff.is_empty():
			puff.color = impact_tint


## Re-places a puff made by _spawn at [param at] (not sunk to a ground line), at z
## [param z], its opacity times [param alpha_scale].
func _place_free(puff: Dictionary, at: Vector2, z: int, alpha_scale: float) -> void:
	if puff.is_empty():
		return
	var sprite: Sprite2D = puff.sprite
	sprite.global_position = at
	sprite.z_index = z
	puff.alpha = float(puff.alpha) * alpha_scale
	_pose(puff, 0.0)


func _on_footstep(at: Vector2, strength: float, draw_z: int) -> void:
	var t: float = clampf(inverse_lerp(0.4, 1.0, strength), 0.0, 1.0)
	var low: Vector2i = step_puffs_walking
	var high: Vector2i = step_puffs_running
	var count: int = _rng.randi_range(roundi(lerpf(low.x, high.x, t)), roundi(lerpf(low.y, high.y, t)))
	for i: int in count:
		var velocity := Vector2(_rng.randf_range(-25.0, 25.0), -rise_speed * _rng.randf_range(0.2, 1.0))
		_spawn(at + Vector2(_rng.randf_range(-scatter, scatter), 0.0), velocity,
			lerpf(step_scale.x, step_scale.y, t), lerpf(step_alpha.x, step_alpha.y, t), draw_z)
	if debris != null:
		# A scuff of dirt: about one bit every other step walking, one or two running.
		debris.throw(at, Vector2.UP, 0.0, draw_z, lerpf(step_debris.x, step_debris.y, t), lerpf(step_debris_kick.x, step_debris_kick.y, t))


func _on_landed(at: Vector2, strength: float, draw_z: int) -> void:
	var t: float = clampf(inverse_lerp(0.25, 1.0, strength), 0.0, 1.0)
	var count: int = _rng.randi_range(land_puffs.x, maxi(land_puffs.x, roundi(lerpf(land_puffs.x, land_puffs.y, t))))
	for i: int in count:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var velocity := Vector2(side * land_spread_speed * lerpf(0.4, 1.0, t) * _rng.randf_range(0.3, 1.0),
			-rise_speed * _rng.randf_range(0.1, 0.8))
		_spawn(at + Vector2(side * _rng.randf_range(4.0, scatter * 2.0), 0.0), velocity,
			lerpf(land_scale.x, land_scale.y, t), lerpf(land_alpha.x, land_alpha.y, t), draw_z)
	if debris != null:
		debris.throw(at, Vector2.UP, t, draw_z)


## One faint puff of steam rising from [param at] (world), drawn at z [param z] (e.g.
## just over what it rises from). [param strength] 0..1 scales its opacity (steam dying
## down).
func puff_steam(at: Vector2, z: int, strength: float = 1.0) -> void:
	var puff: Dictionary = _spawn(at + Vector2(_rng.randf_range(-4.0, 4.0), 0.0),
		Vector2(_rng.randf_range(-4.0, 4.0), -_rng.randf_range(steam_rise.x, steam_rise.y)),
		_rng.randf_range(steam_scale.x, steam_scale.y),
		_rng.randf_range(steam_alpha.x, steam_alpha.y) * clampf(strength, 0.0, 1.0), z, false)
	if puff.is_empty():
		return
	var sprite: Sprite2D = puff.sprite
	sprite.global_position = at  # from its top, not sunk like dust
	sprite.z_index = z
	puff.alpha = _rng.randf_range(steam_alpha.x, steam_alpha.y) * clampf(strength, 0.0, 1.0)
	puff.life = _rng.randf_range(steam_life.x, steam_life.y)
	puff.aspect = _rng.randf_range(steam_aspect.x, steam_aspect.y)
	puff.steam = true
	puff.color = steam_tint
	puff.phase = _rng.randf() * TAU
	_pose(puff, 0.0)


func _spawn(at: Vector2, velocity: Vector2, size: float, alpha: float, draw_z: int,
		may_front: bool = true) -> Dictionary:
	if textures.is_empty():
		return {}
	var puff: Dictionary = {}
	for candidate: Dictionary in _puffs:
		if not (candidate.sprite as Sprite2D).visible:
			puff = candidate
			break
	if puff.is_empty():
		var sprite := Sprite2D.new()
		add_child(sprite)
		puff = {"sprite": sprite}
		_puffs.append(puff)
	var sprite: Sprite2D = puff.sprite
	sprite.texture = textures[_rng.randi() % textures.size()]
	sprite.flip_h = _rng.randf() < 0.5
	sprite.flip_v = _rng.randf() < 0.5
	size *= _rng.randf_range(scale_jitter.x, scale_jitter.y)
	alpha *= _rng.randf_range(alpha_jitter.x, alpha_jitter.y)
	# Sits low: only a small part of it above the ground line.
	sprite.global_position = at - Vector2(0.0, sprite.texture.get_height() * size * ground_offset)
	sprite.rotation = _rng.randf_range(-0.25, 0.25)
	var in_front: bool = may_front and _rng.randf() < front_share
	sprite.z_index = draw_z + (z_front if in_front else z_behind)
	if in_front:
		alpha *= front_alpha
	sprite.visible = true
	puff.velocity = velocity
	puff.age = 0.0
	puff.life = _rng.randf_range(life.x, life.y)
	puff.size = size
	puff.aspect = _rng.randf_range(aspect.x, aspect.y)
	puff.alpha = alpha
	puff.spin = _rng.randf_range(-0.3, 0.3)
	puff.steam = false
	puff.color = tint
	puff.phase = 0.0
	_pose(puff, 0.0)
	return puff


func _process(delta: float) -> void:
	for puff: Dictionary in _puffs:
		var sprite: Sprite2D = puff.sprite
		if not sprite.visible:
			continue
		puff.age += delta
		var t: float = puff.age / puff.life
		if t >= 1.0:
			sprite.visible = false
			continue
		if puff.steam:
			# Keeps rising (slowing a little), swaying side to side.
			puff.velocity = (puff.velocity as Vector2) * exp(-0.6 * delta)
			var sway: float = sin(float(puff.age) * steam_sway_speed + float(puff.phase)) * steam_sway
			sprite.position += ((puff.velocity as Vector2) + Vector2(sway, 0.0)) * delta
		else:
			puff.velocity = (puff.velocity as Vector2) * exp(-3.0 * delta)
			sprite.position += (puff.velocity as Vector2) * delta
		sprite.rotation += float(puff.spin) * delta
		_pose(puff, t)


func _pose(puff: Dictionary, t: float) -> void:
	var sprite: Sprite2D = puff.sprite
	var steam: bool = puff.get("steam", false)
	var grow: float = float(puff.size) * lerpf(1.0, steam_growth if steam else growth, 1.0 - pow(1.0 - t, 2.0))
	sprite.scale = Vector2(grow * float(puff.aspect), grow)
	# Quick fade in, slow fade out (steam fades in more gently).
	var a: float = float(puff.alpha) * minf(t / (0.3 if steam else 0.15), 1.0) * (1.0 - smoothstep(0.3, 1.0, t))
	var color: Color = puff.get("color", tint)
	sprite.modulate = Color(color.r, color.g, color.b, a)
