class_name DustPuffs
extends Node2D
## Faint, low puffs of dust kicked up under characters' feet: on footsteps (fainter
## walking, stronger running) and a spread of them on landing. Each puff is randomized
## (count, size, width, opacity, place, drift), so they read as loose dust hugging the
## ground rather than identical blobs. Pooled.
## Connect a [HumanoidRig]'s footstep and landed signals with [method watch].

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

var _puffs: Array[Dictionary] = []  # {sprite, velocity, age, life, size, aspect, alpha, spin}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Makes puffs for [param rig]'s footsteps and landings.
func watch(rig: HumanoidRig) -> void:
	rig.footstep.connect(_on_footstep)
	rig.landed.connect(_on_landed)


func _on_footstep(at: Vector2, strength: float, draw_z: int) -> void:
	var t: float = clampf(inverse_lerp(0.4, 1.0, strength), 0.0, 1.0)
	var low: Vector2i = step_puffs_walking
	var high: Vector2i = step_puffs_running
	var count: int = _rng.randi_range(roundi(lerpf(low.x, high.x, t)), roundi(lerpf(low.y, high.y, t)))
	for i: int in count:
		var velocity := Vector2(_rng.randf_range(-25.0, 25.0), -rise_speed * _rng.randf_range(0.2, 1.0))
		_spawn(at + Vector2(_rng.randf_range(-scatter, scatter), 0.0), velocity,
			lerpf(step_scale.x, step_scale.y, t), lerpf(step_alpha.x, step_alpha.y, t), draw_z)


func _on_landed(at: Vector2, strength: float, draw_z: int) -> void:
	var t: float = clampf(inverse_lerp(0.25, 1.0, strength), 0.0, 1.0)
	var count: int = _rng.randi_range(land_puffs.x, maxi(land_puffs.x, roundi(lerpf(land_puffs.x, land_puffs.y, t))))
	for i: int in count:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var velocity := Vector2(side * land_spread_speed * lerpf(0.4, 1.0, t) * _rng.randf_range(0.3, 1.0),
			-rise_speed * _rng.randf_range(0.1, 0.8))
		_spawn(at + Vector2(side * _rng.randf_range(4.0, scatter * 2.0), 0.0), velocity,
			lerpf(land_scale.x, land_scale.y, t), lerpf(land_alpha.x, land_alpha.y, t), draw_z)


func _spawn(at: Vector2, velocity: Vector2, size: float, alpha: float, draw_z: int) -> void:
	if textures.is_empty():
		return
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
	var in_front: bool = _rng.randf() < front_share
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
	_pose(puff, 0.0)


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
		puff.velocity = (puff.velocity as Vector2) * exp(-3.0 * delta)
		sprite.position += (puff.velocity as Vector2) * delta
		sprite.rotation += float(puff.spin) * delta
		_pose(puff, t)


func _pose(puff: Dictionary, t: float) -> void:
	var sprite: Sprite2D = puff.sprite
	var grow: float = float(puff.size) * lerpf(1.0, growth, 1.0 - pow(1.0 - t, 2.0))
	sprite.scale = Vector2(grow * float(puff.aspect), grow)
	# Quick fade in, slow fade out.
	var a: float = float(puff.alpha) * minf(t / 0.15, 1.0) * (1.0 - smoothstep(0.3, 1.0, t))
	sprite.modulate = Color(tint.r, tint.g, tint.b, a)
