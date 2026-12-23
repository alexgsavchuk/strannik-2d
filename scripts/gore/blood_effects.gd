class_name BloodEffects
extends Node2D
## Blood from a blow landing on a body ([method bleed]):
## - [b]drops[/b] spray out, most back toward the attacker ([member drop_toward_share]), the
##   rest along the blow; they fall and stretch with their speed. Where one lands on the
##   ground or a wall (at the body's depth) it may leave a [b]soak[/b]; one flying in front of
##   a mesa may splash onto its face behind (a [b]backdrop splash[/b]);
## - a [b]splat[/b] flashes briefly over the wound, growing as it fades;
## - [b]soaks[/b] and backdrop splashes are stains on the landscape, multiplied into it
##   (blood_decal.gdshader: the surface's texture shows through, edges feathered) and
##   clipped to it: each is a child of what it lies on (the chunk of ground or mesa tiles,
##   or a crate's sprite; [method GeneratedWorld.stain_surface]), which clips its children,
##   so no stain shows past the surface's own pixels. On the
##   ground (platform tops only) a soak's top sits on the surface line and it drips down
##   its face; a drop hitting a wall leaves a small round splatter just inside its face. They darken as they dry, stay [member soak_life] s and fade. Above
##   [member max_soaks] the oldest goes.
## Everything is pooled. [method clear] removes it all (a new world).

const DECAL_SHADER: Shader = preload("res://assets/shaders/blood_decal.gdshader")
const SWAY_DECAL_SHADER: Shader = preload("res://assets/shaders/blood_decal_sway.gdshader")

## Blood sprites are painted light red; drops and splats are drawn multiplied by this.
@export var color: Color = Color(0.62, 0.15, 0.15)
@export_group("Drops")
@export var drop_textures: Array[Texture2D] = []
## Drops per blow at amount 0 and 1 (the damage share bleed is given, or its strength),
## varied by ± drop_count_vary.
@export var drops: Vector2i = Vector2i(4, 30)
@export_range(0.0, 1.0) var drop_count_vary: float = 0.15
## Share of drops sprayed back toward the attacker (the rest fly on along the blow, away
## from him). Low, so the spray shows which way the blow came from (0.7 until 2026-12-23).
@export_range(0.0, 1.0) var drop_toward_share: float = 0.2
## Speed (px/s, min and max, at full strength) along their way, spread (rad) either side of
## it, extra upward speed (px/s), gravity (px/s²).
@export var drop_speed: Vector2 = Vector2(140.0, 420.0)  # (100–330, then briefly 145–470, until 2026-12-23)
@export var drop_spread: float = 0.45  # (0.75 until 2026-12-23)
@export var drop_lift: Vector2 = Vector2(130.0, 300.0)  # (200–440 until 2026-12-23: lower, so it follows the blow)
@export var drop_gravity: float = 1900.0  # (1500 until 2026-12-23: more keeps the faster throw short)
## Size (scale of the 32 px sprite; drop_size_bias below 1 favours the high end, above 1
## the low end), opacity, and stretch along the motion per px/s.
@export var drop_scale: Vector2 = Vector2(0.25, 0.85)  # (0.35–1.2 until 2026-12-23)
@export var drop_size_bias: float = 0.75
@export var drop_alpha: Vector2 = Vector2(0.45, 1.0)
@export var drop_stretch: float = 0.0016
## A drop is dropped this long (s) after it flew out, if it hasn't landed.
@export var drop_life: float = 2.5
@export var max_drops: int = 120
@export_group("Splat")
@export var splat_textures: Array[Texture2D] = []
## Size (scale of the 400 px sprite) at strength 0 and 1, opacity, life (s) and growth.
## Each splat is turned and flipped at random.
@export var splat_scale: Vector2 = Vector2(0.26, 0.46)
@export var splat_alpha: float = 0.85
## It also turns a little (rad/s, either way) as it grows.
@export var splat_spin: float = 1.2
@export var splat_life: Vector2 = Vector2(0.18, 0.3)
@export var splat_growth: float = 1.35
## The main splat sits splat_offset px (min/max) off the hit in a random direction (not
## right on the hit spark), at splat_alpha × a random share in splat_alpha_vary.
@export var splat_offset: Vector2 = Vector2(10.0, 30.0)
@export var splat_alpha_vary: Vector2 = Vector2(0.7, 1.0)
## Every blow also throws splat_extra_count more (min at strength 0, max at 1, plus a
## random one now and then), each smaller (splat_extra_scale of the first, min/max), up to
## splat_extra_offset px from the hit, within ±splat_extra_spread (rad) of the blow's
## direction, and fainter at random
## (splat_extra_alpha × splat_alpha).
@export var splat_extra_count: Vector2i = Vector2i(1, 3)
@export var splat_extra_scale: Vector2 = Vector2(0.45, 0.85)
@export var splat_extra_offset: float = 58.0
@export var splat_extra_spread: float = 1.9
@export var splat_extra_alpha: Vector2 = Vector2(0.4, 1.0)
@export_group("Backdrop splashes")
## Chance a drop flies at the scenery behind: if, after backdrop_time (s), it is in front
## of a mesa ([method GeneratedWorld.backdrop_depth_at]), it splashes onto its face (a
## splat_N, small), at most backdrop_per_blow per blow.
@export_range(0.0, 1.0) var backdrop_chance: float = 0.3
@export var backdrop_time: Vector2 = Vector2(0.03, 0.18)
@export var backdrop_per_blow: int = 3
@export var backdrop_scale: Vector2 = Vector2(0.05, 0.15)
## Room (px, sideways and up/down) kept from a mesa's cells' edges.
@export var backdrop_margin: Vector2 = Vector2(8.0, 6.0)
@export_group("Props")
## Blood on trees, bushes and crates near a blow (since 2026-12-16): the body blood's
## blotches (one of prop_textures: patches of blood_overlay.png whose edges fade out, so
## no stain shows a cut edge; made once, see gore.md), multiplied in and
## clipped to the prop's sprite like a soak, lasting like one. Each prop whose drawn rect
## is within prop_reach px of the blow (at the body's depth) has prop_chance of
## prop_stains (min/max) blotches, at most props_per_blow props per blow, placed around the
## point of the prop nearest the blow (± prop_scatter px), at scale prop_scale.
@export var prop_textures: Array[Texture2D] = [preload("res://assets/effects/blood/prop_stain_1.png"), preload("res://assets/effects/blood/prop_stain_2.png"), preload("res://assets/effects/blood/prop_stain_3.png"), preload("res://assets/effects/blood/prop_stain_4.png"), preload("res://assets/effects/blood/prop_stain_5.png"), preload("res://assets/effects/blood/prop_stain_6.png"), preload("res://assets/effects/blood/prop_stain_7.png"), preload("res://assets/effects/blood/prop_stain_8.png")]
@export var prop_reach: float = 110.0
@export_range(0.0, 1.0) var prop_chance: float = 0.55
@export var props_per_blow: int = 2
@export var prop_stains: Vector2i = Vector2i(1, 2)
@export var prop_scatter: float = 30.0
@export var prop_scale: Vector2 = Vector2(0.45, 0.85)
@export_group("Soaks")
@export var soak_textures: Array[Texture2D] = []
## Chance a landing drop leaves a soak, and at most this many soaks per blow.
@export_range(0.0, 1.0) var soak_chance: float = 0.3
@export var soaks_per_blow: int = 2
## No new soak where this many already lie within soak_crowd_distance (px).
@export var soak_crowd: int = 2
@export var soak_crowd_distance: float = 34.0
## Size (scale of the 72 px sprite) on platform tops (favouring the low end by
## soak_size_bias), opacity (how strongly it multiplies).
@export var soak_scale: Vector2 = Vector2(0.28, 1.05)
## Splatters on walls (a splat_N: scale of the 400 px sprite).
@export var wall_splash_scale: Vector2 = Vector2(0.05, 0.14)
@export var soak_size_bias: float = 1.4
@export var soak_alpha: Vector2 = Vector2(0.35, 0.95)
## How far (px) a ground soak's top sits above the surface line.
@export var soak_lift: float = 2.0
## Stains multiply the surface by soak_color when fresh, drying to dry_color over dry_time
## (s); a stain lasts soak_life (s), its last soak_fade (s) fading out.
@export var soak_color: Color = Color(0.74, 0.22, 0.2)
@export var dry_color: Color = Color(0.58, 0.3, 0.27)
@export var dry_time: float = 40.0
@export var soak_life: float = 120.0
@export var soak_fade: float = 25.0
@export var max_soaks: int = 220
## Draw order: drops and splats in front of the body (its z plus this). Stains draw with
## the surface they lie on (as its children).
@export var z_front: int = 176

var _drops: Array[Dictionary] = []  # {sprite, velocity, age, depth, size, alpha, blow, backdrop_at}
var _splats: Array[Dictionary] = []  # {sprite, age, life, size}
var _soaks: Array[Dictionary] = []  # {sprite, age, alpha}, oldest first
## Stains on swaying plants: {sprite, material, plant}; their wind follows the plant's.
var _sway_stains: Array[Dictionary] = []
var _blow_soaks: Dictionary = {}  # blow id -> soaks it has left
var _blow_backdrops: Dictionary = {}  # blow id -> backdrop splashes it has left
var _blow: int = 0
var _rng := RandomNumberGenerator.new()
var _decal_material: ShaderMaterial


func _ready() -> void:
	_rng.randomize()
	_decal_material = ShaderMaterial.new()
	_decal_material.shader = DECAL_SHADER


## Blood from a blow landing at [param at] (world), driven along [param direction], with
## [param strength] 0..1, on a body drawn at [param draw_z] that stands at depth
## [param depth] (its "stand_z": the surfaces its blood can land on). [param splats]
## false: drops only, no splats (blood that isn't an impact, e.g. a beheaded neck's spurts).
## [param amount] 0..1 sets how many drops (the level passes the damage's share of a big
## hit); below 0, strength does.
func bleed(at: Vector2, direction: Vector2, strength: float, draw_z: int, depth: int,
		splats: bool = true, amount: float = -1.0) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	var a: float = clampf(amount, 0.0, 1.0) if amount >= 0.0 else s
	var dir: Vector2 = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
	_blow += 1
	_blow_soaks[_blow] = 0
	_blow_backdrops[_blow] = 0
	var count: int = maxi(roundi(lerpf(drops.x, drops.y, a) * _rng.randf_range(1.0 - drop_count_vary, 1.0 + drop_count_vary)), 1)
	for i: int in count:
		var way: Vector2 = -dir if _rng.randf() < drop_toward_share else dir
		var heading: Vector2 = way.rotated(_rng.randf_range(-drop_spread, drop_spread))
		var speed: float = _rng.randf_range(drop_speed.x, drop_speed.y) * lerpf(0.5, 1.0, s)
		var velocity: Vector2 = heading * speed - Vector2(0.0, _rng.randf_range(drop_lift.x, drop_lift.y))
		_spawn_drop(at + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-8.0, 8.0)), velocity,
			draw_z + z_front, depth)
	_stain_props(at, s, depth)
	if not splats:
		return
	var main_at: Vector2 = at + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(splat_offset.x, splat_offset.y)
	_spawn_splat(main_at, s, draw_z + z_front + 1, 1.0, _rng.randf_range(splat_alpha_vary.x, splat_alpha_vary.y))
	var extras: int = roundi(lerpf(splat_extra_count.x, splat_extra_count.y, s)) + (1 if _rng.randf() < 0.35 else 0)
	for i: int in extras:
		var offset: Vector2 = dir.rotated(_rng.randf_range(-splat_extra_spread, splat_extra_spread)) * _rng.randf_range(0.3, 1.0) * splat_extra_offset
		_spawn_splat(at + offset, s, draw_z + z_front + 1, _rng.randf_range(splat_extra_scale.x, splat_extra_scale.y),
			_rng.randf_range(splat_extra_alpha.x, splat_extra_alpha.y))


func clear() -> void:
	_prune_stains()
	for list: Array in [_drops, _splats, _soaks]:
		for item: Dictionary in list:
			(item.sprite as Sprite2D).visible = false
	_blow_soaks.clear()
	_blow_backdrops.clear()


func _spawn_drop(at: Vector2, velocity: Vector2, z: int, depth: int) -> void:
	if drop_textures.is_empty():
		return
	var drop: Dictionary = _free_item(_drops, max_drops)
	if drop.is_empty():
		return
	var sprite: Sprite2D = drop.sprite
	sprite.texture = drop_textures[_rng.randi() % drop_textures.size()]
	sprite.global_position = at
	sprite.z_index = z
	sprite.modulate = color
	sprite.visible = true
	drop.velocity = velocity
	drop.age = 0.0
	drop.depth = depth
	drop.size = lerpf(drop_scale.x, drop_scale.y, pow(_rng.randf(), drop_size_bias))
	drop.alpha = _rng.randf_range(drop_alpha.x, drop_alpha.y)
	drop.blow = _blow
	drop.backdrop_at = _rng.randf_range(backdrop_time.x, backdrop_time.y) if _rng.randf() < backdrop_chance else INF
	_pose_drop(drop)


func _spawn_splat(at: Vector2, strength: float, z: int, size_share: float = 1.0, alpha_share: float = 1.0) -> void:
	if splat_textures.is_empty():
		return
	var splat: Dictionary = _free_item(_splats, 40)
	if splat.is_empty():
		return
	var sprite: Sprite2D = splat.sprite
	sprite.texture = splat_textures[_rng.randi() % splat_textures.size()]
	sprite.global_position = at
	sprite.rotation = _rng.randf() * TAU
	sprite.flip_h = _rng.randf() < 0.5
	sprite.flip_v = _rng.randf() < 0.5
	sprite.z_index = z
	sprite.visible = true
	splat.age = 0.0
	splat.spin = _rng.randf_range(-splat_spin, splat_spin)
	splat.life = _rng.randf_range(splat_life.x, splat_life.y)
	splat.size = lerpf(splat_scale.x, splat_scale.y, strength) * _rng.randf_range(0.85, 1.15) * size_share
	splat.alpha = splat_alpha * alpha_share
	_pose_splat(splat)


## A drop landed at [param at] on a surface with [param normal]: maybe a soak there.
func _land(drop: Dictionary, at: Vector2, normal: Vector2, collider: Object) -> void:
	var blow: int = drop.blow
	if soak_textures.is_empty() or _rng.randf() >= soak_chance or int(_blow_soaks.get(blow, 0)) >= soaks_per_blow:
		return
	var floor_like: bool = normal.y < -0.6
	if not floor_like and absf(normal.x) < 0.6:
		return  # a ceiling
	if not floor_like:
		_splash_wall(drop, at, normal, collider)
		return
	var texture: Texture2D = soak_textures[_rng.randi() % soak_textures.size()]
	var size: Vector2 = texture.get_size()
	var scale: float = lerpf(soak_scale.x, soak_scale.y, pow(_rng.randf(), soak_size_bias))
	var place: Vector2 = at
	var half: float = size.x * scale * 0.33
	# Not hanging off a ledge: moved in, or none.
	var left: bool = _ground_under(at + Vector2(-half, 0.0), drop.depth)
	var right: bool = _ground_under(at + Vector2(half, 0.0), drop.depth)
	if not left and not right:
		return
	if not left:
		place.x += half
	elif not right:
		place.x -= half
	place.y -= soak_lift
	var found: Dictionary = _stain_surface(collider, at)
	if found.is_empty():
		return
	var width: float = scale * _rng.randf_range(0.85, 1.25)
	# Within its chunk of tiles, so the chunk's edge doesn't cut it.
	var span: Vector2 = found.span
	var half_width: float = size.x * width * 0.5
	place.x = clampf(place.x, span.x + half_width, maxf(span.y - half_width, span.x + half_width))
	if _crowded(place):
		return
	_blow_soaks[blow] = int(_blow_soaks.get(blow, 0)) + 1
	var sprite: Sprite2D = _new_stain(texture, place, found.surface)
	sprite.centered = false
	sprite.offset = Vector2(-size.x * 0.5, 0.0)  # hangs from its top middle
	sprite.global_rotation = _rng.randf_range(-0.06, 0.06)
	sprite.flip_h = _rng.randf() < 0.5
	sprite.global_scale = Vector2(width, scale)


## A drop hit a wall at [param at]: a round splatter (a small splat_N, like a backdrop
## splash) just inside the wall's face, not a flat-topped soak (those read as a platform's
## top, so they lie on tops only).
func _splash_wall(drop: Dictionary, at: Vector2, normal: Vector2, collider: Object) -> void:
	if splat_textures.is_empty():
		return
	var texture: Texture2D = splat_textures[_rng.randi() % splat_textures.size()]
	var scale: float = lerpf(wall_splash_scale.x, wall_splash_scale.y, pow(_rng.randf(), soak_size_bias))
	# The splat's blot fills about the middle half of the sprite: its edge at the face.
	var reach: float = texture.get_width() * scale * 0.25
	var place: Vector2 = at - Vector2(signf(normal.x) * reach, 0.0)
	var found: Dictionary = _stain_surface(collider, at)
	if found.is_empty():
		return
	var span: Vector2 = found.span
	if place.x - reach * 2.0 < span.x or place.x + reach * 2.0 > span.y or _crowded(place):
		return
	_blow_soaks[drop.blow] = int(_blow_soaks.get(drop.blow, 0)) + 1
	var sprite: Sprite2D = _new_stain(texture, place, found.surface)
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.global_rotation = _rng.randf() * TAU
	sprite.flip_h = _rng.randf() < 0.5
	sprite.global_scale = Vector2.ONE * scale


## A drop flying at the scenery: if it is in front of a mesa (over its whole footprint), it
## splashes onto the mesa's face. True if it did.
func _splash_backdrop(drop: Dictionary, at: Vector2) -> bool:
	var blow: int = drop.blow
	if splat_textures.is_empty() or int(_blow_backdrops.get(blow, 0)) >= backdrop_per_blow:
		return false
	var texture: Texture2D = splat_textures[_rng.randi() % splat_textures.size()]
	var scale: float = lerpf(backdrop_scale.x, backdrop_scale.y, pow(_rng.randf(), soak_size_bias))
	# The splat's blot fills about the middle half of the sprite.
	var reach: float = texture.get_width() * scale * 0.3
	var depth: int = _backdrop_depth(at)
	if depth == GeneratedWorld.NO_BACKDROP or depth >= int(drop.depth):
		return false
	# A mesa's drawn edge lies inside its edge cells (warped, inset), so the whole splash
	# plus backdrop_margin must be over mesa cells.
	var half := Vector2(reach + backdrop_margin.x, reach + backdrop_margin.y)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 0)]:
		if _backdrop_depth(at + corner * half) != depth:
			return false  # would hang over the mesa's edge
	if _crowded(at):
		return false
	var surface: CanvasItem = null
	var span := Vector2(-INF, INF)
	for world: Node in get_tree().get_nodes_in_group(&"generated_world"):
		surface = (world as GeneratedWorld).backdrop_surface(at)
		if surface != null:
			span = (world as GeneratedWorld).stain_span(surface)
			break
	if surface == null or at.x - reach * 1.6 < span.x or at.x + reach * 1.6 > span.y:
		return false  # none, or it would be cut by the chunk's edge
	_blow_backdrops[blow] = int(_blow_backdrops.get(blow, 0)) + 1
	var sprite: Sprite2D = _new_stain(texture, at, surface)
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.global_rotation = _rng.randf() * TAU
	sprite.flip_h = _rng.randf() < 0.5
	sprite.global_scale = Vector2.ONE * scale
	return true


## Blood on the trees, bushes and crates near a blow at [param at] (strength [param s]) on
## a body at depth [param depth]: see the "Props" exports.
func _stain_props(at: Vector2, s: float, depth: int) -> void:
	if prop_textures.is_empty() or props_per_blow <= 0:
		return
	var stained: int = 0
	for world: Node in get_tree().get_nodes_in_group(&"generated_world"):
		for prop: Sprite2D in (world as GeneratedWorld).blood_props_near(at, prop_reach, depth):
			if stained >= props_per_blow:
				return
			if _rng.randf() >= prop_chance * lerpf(0.7, 1.0, s):
				continue
			stained += 1
			var rect: Rect2 = prop.global_transform * prop.get_rect()
			var near: Vector2 = at.clamp(rect.position, rect.end)
			for i: int in _rng.randi_range(prop_stains.x, prop_stains.y):
				var place: Vector2 = near + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * prop_scatter
				var sprite: Sprite2D = _new_stain(prop_textures[_rng.randi() % prop_textures.size()], place, prop)
				sprite.centered = true
				sprite.offset = Vector2.ZERO
				sprite.global_rotation = _rng.randf() * TAU
				sprite.flip_h = _rng.randf() < 0.5
				sprite.global_scale = Vector2.ONE * _rng.randf_range(prop_scale.x, prop_scale.y)
				_sway_with(sprite, prop)


## If [param plant] sways (its material has the wind), [param sprite] (a stain on it)
## sways the same, and is masked by the plant's texture instead of clipped: its own blood_decal_sway material, given its place on the plant and the
## plant's phase; the wind is copied over each frame (_update_sway_stains).
func _sway_with(sprite: Sprite2D, plant: Sprite2D) -> void:
	var plant_material := plant.material as ShaderMaterial
	if plant_material == null or plant_material.get_shader_parameter(&"wind_force") == null:
		return
	var material := ShaderMaterial.new()
	material.shader = SWAY_DECAL_SHADER
	for name: StringName in [&"lean_degrees", &"rock_degrees", &"sway_rate", &"wind_force", &"wind_phase"]:
		var value: Variant = plant_material.get_shader_parameter(name)
		if value != null:
			material.set_shader_parameter(name, value)
	material.set_shader_parameter(&"plant_phase", plant.self_modulate.r * TAU)
	var to_plant: Transform2D = sprite.transform  # its local space into the plant's
	material.set_shader_parameter(&"to_plant_x", to_plant.x)
	material.set_shader_parameter(&"to_plant_y", to_plant.y)
	material.set_shader_parameter(&"to_plant_origin", to_plant.origin)
	# Masked by the plant's texture in the shader, not clipped: the clip mask is drawn
	# without the sway, leaving a still copy of the plant under the rocking one.
	material.set_shader_parameter(&"plant_texture", plant.texture)
	var rect: Rect2 = plant.get_rect()
	material.set_shader_parameter(&"plant_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	plant.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	sprite.material = material
	_sway_stains.append({"sprite": sprite, "material": material, "plant": plant})


func _update_sway_stains() -> void:
	for i: int in range(_sway_stains.size() - 1, -1, -1):
		var stain: Dictionary = _sway_stains[i]
		# Gone with its plant (a segment unloaded frees both), or reused (the pool gave it
		# the plain material back). Checked untyped first: a freed object can't go into a
		# typed variable.
		if not is_instance_valid(stain.sprite) or not is_instance_valid(stain.plant) \
				or (stain.sprite as Sprite2D).material != stain.material:
			_sway_stains.remove_at(i)
			continue
		var sprite: Sprite2D = stain.sprite
		var plant: Sprite2D = stain.plant
		if not sprite.visible:
			continue
		var source := plant.material as ShaderMaterial
		var material: ShaderMaterial = stain.material
		if source == null:
			continue
		for name: StringName in [&"wind_force", &"wind_phase"]:
			var value: Variant = source.get_shader_parameter(name)
			if value != null:
				material.set_shader_parameter(name, value)


## What a stain on [param collider] at [param at] lies on: {surface, span} (see
## [method GeneratedWorld.stain_surface]), or {} if nothing drawn.
func _stain_surface(collider: Object, at: Vector2) -> Dictionary:
	for world: Node in get_tree().get_nodes_in_group(&"generated_world"):
		var generated: GeneratedWorld = world
		var surface: CanvasItem = generated.stain_surface(collider, at)
		if surface != null:
			return {"surface": surface, "span": generated.stain_span(surface)}
	return {}


## Depth of the nearest mesa behind [param at] in any world segment.
func _backdrop_depth(at: Vector2) -> int:
	for world: Node in get_tree().get_nodes_in_group(&"generated_world"):
		var depth: int = (world as GeneratedWorld).backdrop_depth_at(at)
		if depth != GeneratedWorld.NO_BACKDROP:
			return depth
	return GeneratedWorld.NO_BACKDROP


## A stain sprite (soak or backdrop splash) from the pool, newest last, at [param at] on
## [param surface]: moved under it (drawn with it, just over it) and clipped to its pixels,
## multiplied into it.
func _new_stain(texture: Texture2D, at: Vector2, surface: CanvasItem) -> Sprite2D:
	_prune_stains()
	var soak: Dictionary = _free_item(_soaks, max_soaks)
	if soak.is_empty():
		# Full: the oldest goes.
		soak = _soaks.pop_front()
	else:
		_soaks.erase(soak)
	_soaks.append(soak)
	var sprite: Sprite2D = soak.sprite
	if sprite.get_parent() != surface:
		sprite.reparent(surface, false)
	surface.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	sprite.material = _decal_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.texture = texture
	sprite.region_enabled = false
	sprite.z_index = 0
	sprite.z_as_relative = true
	sprite.global_position = at
	sprite.visible = true
	soak.age = 0.0
	soak.alpha = _rng.randf_range(soak_alpha.x, soak_alpha.y)
	_pose_soak(soak)
	return sprite


## Drops stains whose sprite went with its surface (a world segment rebuilt or freed).
func _prune_stains() -> void:
	for i: int in range(_soaks.size() - 1, -1, -1):
		if not is_instance_valid(_soaks[i].sprite):
			_soaks.remove_at(i)


## [member soak_crowd] soaks already lie near [param at].
func _crowded(at: Vector2) -> bool:
	_prune_stains()
	var near: int = 0
	for soak: Dictionary in _soaks:
		var sprite: Sprite2D = soak.sprite
		if sprite.visible and sprite.global_position.distance_to(at) < soak_crowd_distance:
			near += 1
			if near >= soak_crowd:
				return true
	return false


## Something solid (or a one-way top) at depth [param depth] just under [param at].
func _ground_under(at: Vector2, depth: int) -> bool:
	var hit: Dictionary = _ray(at + Vector2(0.0, -6.0), at + Vector2(0.0, 10.0), depth, true)
	return not hit.is_empty()


## The first surface between [param from] and [param to] at depth [param depth]. One-way
## surfaces count only when moving down onto their top ([param down]).
func _ray(from: Vector2, to: Vector2, depth: int, down: bool) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude: Array[RID] = []
	var start: Vector2 = from
	for attempt: int in 4:
		var query := PhysicsRayQueryParameters2D.create(start, to, GroundProbe.GROUND_MASK, exclude)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var other: CollisionObject2D = hit.collider as CollisionObject2D
		if other != null and int(other.get_meta(&"stand_z", depth)) != depth:
			exclude.append(other.get_rid())  # a surface at another depth
			continue
		if other != null and GroundProbe.is_one_way(other, int(hit.shape)) \
				and not (down and (hit.normal as Vector2).y < -0.6):
			start = (hit.position as Vector2) + (to - from).normalized() * 2.0  # through it
			continue
		return hit
	return {}


## A hidden item of [param list] (or a new one, below [param limit]); {} if none.
func _free_item(list: Array[Dictionary], limit: int) -> Dictionary:
	for item: Dictionary in list:
		if not (item.sprite as Sprite2D).visible:
			return item
	if list.size() >= limit:
		return {}
	var sprite := Sprite2D.new()
	sprite.visible = false
	add_child(sprite)
	var item: Dictionary = {"sprite": sprite}
	list.append(item)
	return item


func _physics_process(delta: float) -> void:
	for drop: Dictionary in _drops:
		var sprite: Sprite2D = drop.sprite
		if not sprite.visible:
			continue
		drop.age += delta
		if drop.age >= drop_life:
			sprite.visible = false
			continue
		if drop.age >= drop.backdrop_at:
			drop.backdrop_at = INF
			if _splash_backdrop(drop, sprite.global_position):
				sprite.visible = false
				continue
		var velocity: Vector2 = drop.velocity
		velocity.y += drop_gravity * delta
		velocity *= exp(-0.4 * delta)
		drop.velocity = velocity
		var from: Vector2 = sprite.global_position
		var to: Vector2 = from + velocity * delta
		var hit: Dictionary = _ray(from, to, drop.depth, velocity.y > 0.0)
		if not hit.is_empty():
			sprite.visible = false
			_land(drop, hit.position, hit.normal, hit.collider)
			continue
		sprite.global_position = to
		_pose_drop(drop)


func _process(delta: float) -> void:
	for splat: Dictionary in _splats:
		var sprite: Sprite2D = splat.sprite
		if not sprite.visible:
			continue
		splat.age += delta
		if splat.age >= splat.life:
			sprite.visible = false
			continue
		sprite.rotation += float(splat.spin) * delta
		_pose_splat(splat)
	_update_sway_stains()
	_prune_stains()
	for soak: Dictionary in _soaks:
		var sprite: Sprite2D = soak.sprite
		if not sprite.visible:
			continue
		var before: float = soak.age
		soak.age += delta
		if soak.age >= soak_life:
			sprite.visible = false
			continue
		# Only drying or fading soaks change.
		if before < dry_time or soak.age > soak_life - soak_fade:
			_pose_soak(soak)


func _pose_drop(drop: Dictionary) -> void:
	var sprite: Sprite2D = drop.sprite
	var velocity: Vector2 = drop.velocity
	var size: float = drop.size
	sprite.rotation = velocity.angle()
	sprite.scale = Vector2(size * (1.0 + velocity.length() * drop_stretch), size)
	# Thins out at the end of its life, if it never landed.
	var a: float = 1.0 - smoothstep(drop_life * 0.7, drop_life, float(drop.age))
	sprite.modulate = Color(color.r, color.g, color.b, a * float(drop.alpha))


func _pose_splat(splat: Dictionary) -> void:
	var sprite: Sprite2D = splat.sprite
	var t: float = float(splat.age) / float(splat.life)
	sprite.scale = Vector2.ONE * float(splat.size) * lerpf(1.0, splat_growth, 1.0 - pow(1.0 - t, 3.0))
	sprite.modulate = Color(color.r, color.g, color.b, float(splat.get("alpha", splat_alpha)) * (1.0 - t * t))


func _pose_soak(soak: Dictionary) -> void:
	var sprite: Sprite2D = soak.sprite
	var age: float = soak.age
	var tint: Color = soak_color.lerp(dry_color, smoothstep(0.0, dry_time, age))
	var a: float = float(soak.alpha) * (1.0 - smoothstep(soak_life - soak_fade, soak_life, age))
	sprite.modulate = Color(tint.r, tint.g, tint.b, a)
