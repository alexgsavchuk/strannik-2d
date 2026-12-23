class_name GeneratedWorld
extends Node2D
## Generates a [WorldLayout] and builds it from tiles, crates, bushes and trees. One
## segment of the endless world: the level places segments side by side (each at its own
## x), see worldgen_test.gd.
##
## Hills: the tile layers hold the tiles as data only (hidden, no collision). A
## [WarpedTiles] beside each draws them bent by the layout's lift, and a StaticBody2D per
## surface (ground, each mesa tier) gets the tiles' own collision polygons, bent the
## same way.

signal generated(layout: WorldLayout)

## How far bushes reach below the surface. They are drawn over the grass.
const BUSH_SINK: float = 8.0
## How far trunks reach below the surface. They are drawn behind the ground, which hides the round base.
const TREE_SINK: float = 28.0
## Room around a plant for its sway, so it isn't culled while its top is still visible.
const SWAY_MARGIN: float = 120.0
## Rows of mesa drawn below the lowest ground in front of it.
const MESA_OVERLAP_ROWS: int = 2
## Draw depth (z_index) of each depth tier, far to near. A character takes the z of the
## surface it stands on (its "stand_z" metadata, default 0), so on a mesa it draws above
## that mesa and behind everything nearer. Character sprites use z 10–170 above their base.
const FAR_MESA_Z: int = -600
const NEAR_MESA_Z: int = -400
const GROUND_Z: int = -200

@export var settings: WorldGenSettings
@export var crate_scene: PackedScene
@export var bush_textures: Array[Texture2D] = []
@export var tree_textures: Array[Texture2D] = []
@export var bush_material: ShaderMaterial
@export var tree_material: ShaderMaterial
## Background tiles; copied per mesa tier.
@export var haze_material: ShaderMaterial
## How far each mesa tier fades into the sky, nearest first.
@export var mesa_haze: Array[float] = [0.06, 0.13]

@export_group("Forage")
## What bushes can bear (each item's bush_textures are drawn on the bush). A bush has
## some with forage_chance (one item, forage_count of it); one without says "(Empty)"
## from the start. Rolled from the world seed and where it stands, so a segment built
## again grows the same.
@export var bush_forage: Array[ItemDefinition] = []
@export_range(0.0, 1.0) var forage_chance: float = 0.45
@export var forage_count: Vector2i = Vector2i(1, 3)
## The berries' size as a share of the bush's (random in this range; the tighter of width
## and height, so they stay inside it).
@export var forage_width: Vector2 = Vector2(0.68, 0.8)
## Where their centre is, as a share of the bush's visible height up from its visible
## base (its base is sunk BUSH_SINK into the ground). Their top stays at least
## forage_top_margin of the bush's height below its top (its top is rounded).
@export var forage_height: float = 0.45
@export var forage_top_margin: float = 0.12
## Bushes with berries give off this many small rising sparkles at a time, from all over
## the bush (LootSparkles,
## as hearts do), a hint they can be foraged. 0: none.
@export var forage_sparkles: int = 4
## They rise from anywhere over this share of the bush's picture (its padded edges left out).
@export_range(0.0, 1.0) var forage_sparkle_bounds: float = 0.85

@export_group("Crates")
## Each crate's size and lightness, random in these ranges (min, max). Size scales the
## crate around its base, collision included; stacks sit on the crate below.
@export var crate_scale: Vector2 = Vector2(0.88, 1.1)
@export var crate_lightness: Vector2 = Vector2(0.78, 1.06)
## A crate whose top is closer than this (px) to a wall beside it is pushed flush against
## the wall: a gap narrower than a character wedges him between the crate's corner and
## the wall.
@export var crate_wall_snap: float = 44.0
## Crates side by side (neighbouring columns, overlapping in height) with a gap between
## them wider than crate_gap_ignore but narrower than crate_min_gap (px) are slid together
## until they touch: a character's rounded feet (32 px wide) can catch on both corners of
## such a gap (PlayerController.wedge_time). The natural gap between columns is under 10
## px; wider ones come from a crate pushed against a wall (crate_wall_snap).
@export var crate_min_gap: float = 34.0
@export var crate_gap_ignore: float = 10.0

@export_group("Rocks")
## Stones set in the dirt (the user's art), in small clusters over the inner dirt cells of
## the ground and the mesas. Each cell may start a cluster (rock_cluster_chance) of
## rock_cluster_size rocks within rock_cluster_radius px of its middle; each rock has its
## size, shade (its self_modulate grey) and a slight tilt (radians either way: the art's
## light comes from one side, so never mirrored or turned far). Never in a cell beside open
## air (the edges are inset) or in the grass at a top.
@export var rock_textures: Array[Texture2D] = [
	preload("res://assets/world/rocks/rock_1.png"),
	preload("res://assets/world/rocks/rock_2.png"),
	preload("res://assets/world/rocks/rock_3.png")]
@export_range(0.0, 1.0) var rock_cluster_chance: float = 0.025
@export var rock_cluster_size: Vector2i = Vector2i(1, 3)
@export var rock_cluster_radius: float = 58.0
## Space (px) kept between any two rocks' outlines (each taken as a circle round its
## picture's opaque part), so none overlap.
@export var rock_min_gap: float = 4.0
@export var rock_scale: Vector2 = Vector2(0.7, 1.15)
@export var rock_lightness: Vector2 = Vector2(0.84, 1.0)
## Odd ones out: a rock is, by chance, smaller or larger (its size × rock_odd_scale, the
## low or high end at random) and, separately, darker (its shade × rock_dark_shade).
@export_range(0.0, 1.0) var rock_odd_size_chance: float = 0.3
@export var rock_odd_scale: Vector2 = Vector2(0.6, 1.3)
@export_range(0.0, 1.0) var rock_dark_chance: float = 0.3
@export var rock_dark_shade: Vector2 = Vector2(0.58, 0.8)
@export var rock_tilt: float = 0.08
## Big rocks (outline radius at least rock_big_radius px) stay few close together: at
## most rock_big_max within rock_big_reach px of each other; a rock that would be one
## more is made smaller instead.
@export var rock_big_radius: float = 18.0
@export var rock_big_max: int = 2
@export var rock_big_reach: float = 260.0
## How far (px) below the top (the column's surface, or the mesa's top) a rock's middle
## sits at least.
@export var rock_min_depth: float = 96.0
## Mesas get rocks only if they are big: at least this many columns, and this many cells
## deep enough for rocks showing above the ground in front.
@export var rock_mesa_min_columns: int = 5
@export var rock_mesa_min_cells: int = 8

@export_group("Ground fade")
## The ground darkens with depth below its surface, so it isn't one flat shade: from
## ground_fade_start px down it eases to ground_fade_dark (brightness) at
## ground_fade_start + ground_fade_depth px. Depth is measured from the surface smoothed
## over ground_fade_smooth columns either side, so steps and cliffs leave no seams.
@export var ground_fade_start: float = 96.0
@export var ground_fade_depth: float = 600.0
@export_range(0.0, 1.0) var ground_fade_dark: float = 0.35
@export var ground_fade_smooth: int = 3

var layout: WorldLayout
## Set before adding to the tree: reuse this world's per-tier hazed materials instead of
## making new ones (so the wind and the sky reach every segment through one set).
var share_materials_from: GeneratedWorld = null

## Per mesa tier: copies of the plant and tile materials with that tier's haze.
var _bush_materials: Array[ShaderMaterial] = []
var _tree_materials: Array[ShaderMaterial] = []
## Set before building: which tree grows where (e.g. a region's own), as
## func(global_x: float, variant_roll: float, rolls: Vector2) -> Texture2D; null (or no
## picker) means one of [member tree_textures]. [param rolls] are two seeded rolls (0..1)
## of the tree's own. [method refresh_trees] asks again for the trees already built.
var tree_picker: Callable
var _tile_materials: Array[ShaderMaterial] = []

@onready var _ground: TileMapLayer = $Ground
@onready var _corner_fill: TileMapLayer = $CornerFill
@onready var _lips: TileMapLayer = $Lips
@onready var _crates: Node2D = $Crates
@onready var _ground_bushes: Node2D = $GroundBushes
## Indexed by mesa tier (0 = nearest).
@onready var _mesa_layers: Array[TileMapLayer] = [$MesasNear, $MesasFar]
@onready var _mesa_bushes: Array[Node2D] = [$MesaBushesNear, $MesaBushesFar]
@onready var _ground_trees: Node2D = $GroundTrees
@onready var _mesa_trees: Array[Node2D] = [$MesaTreesNear, $MesaTreesFar]

## Bent drawing of each tile layer, and its tier (-1 = ground).
var _warped: Array[WarpedTiles] = []
var _warped_tiers: Array[int] = []
## The ground's surface (px) at each column, smoothed, for the ground fade.
var _fade_surface: PackedFloat32Array = PackedFloat32Array()
## Rocks in the dirt: the ground's, then each mesa tier's (index = tier + 1).
var _rock_holders: Array[Node2D] = []
## Collision of the ground and of each mesa tier (index = tier + 1).
var _bodies: Array[StaticBody2D] = []
## The ground's solid (not one-way) collision polygons by column, for crates' wall checks.
var _solid_by_column: Dictionary = {}  # column -> Array[PackedVector2Array]


func _ready() -> void:
	add_to_group(&"generated_world")
	_assign_depth()
	for tier: int in _mesa_layers.size():
		if share_materials_from != null:
			_bush_materials.append(share_materials_from._bush_materials[tier])
			_tree_materials.append(share_materials_from._tree_materials[tier])
			_tile_materials.append(share_materials_from._tile_materials[tier])
		else:
			_bush_materials.append(_hazed_copy(bush_material, tier))
			_tree_materials.append(_hazed_copy(tree_material, tier))
			_tile_materials.append(_hazed_copy(haze_material, tier))
		_mesa_layers[tier].material = _tile_materials[tier]
	_setup_hills()


func _setup_hills() -> void:
	var layers: Array[TileMapLayer] = [_ground, _corner_fill, _lips]
	var tiers: Array[int] = [-1, -1, -1]
	for tier: int in _mesa_layers.size():
		layers.append(_mesa_layers[tier])
		tiers.append(tier)
	for i: int in layers.size():
		var layer: TileMapLayer = layers[i]
		layer.visible = false
		layer.collision_enabled = false
		var warped := WarpedTiles.new()
		warped.name = String(layer.name) + "Warped"
		layer.add_sibling(warped)
		_warped.append(warped)
		_warped_tiers.append(tiers[i])
		# Rocks draw right over their layer's dirt (the ground's over its last layer, the lips).
		if layer == _lips or tiers[i] >= 0:
			var rocks := Node2D.new()
			rocks.name = ("Ground" if tiers[i] < 0 else String(layer.name)) + "Rocks"
			rocks.z_index = layer.z_index
			rocks.material = layer.material
			warped.add_sibling(rocks)
			if tiers[i] < 0:
				_rock_holders.insert(0, rocks)
			else:
				_rock_holders.append(rocks)
	for tier: int in range(-1, _mesa_layers.size()):
		var body := StaticBody2D.new()
		body.name = "GroundBody" if tier < 0 else String(_mesa_layers[tier].name) + "Body"
		if tier >= 0:
			body.set_meta(&"stand_z", _mesa_layers[tier].get_meta(&"stand_z", 0))
		add_child(body)
		_bodies.append(body)


func _assign_depth() -> void:
	var tiers: Array[int] = [NEAR_MESA_Z, FAR_MESA_Z]
	for tier: int in _mesa_layers.size():
		for node: CanvasItem in [_mesa_trees[tier], _mesa_layers[tier], _mesa_bushes[tier]]:
			node.z_index = tiers[tier]
		_mesa_layers[tier].set_meta(&"stand_z", tiers[tier])
	for node: CanvasItem in [_ground_trees, _crates, _ground, _corner_fill, _lips, _ground_bushes]:
		node.z_index = GROUND_Z


## The self_modulate that gives a plant at [param world_position] its sway phase in
## foliage_sway.gdshader: gusts travel along x, plus a small per-plant offset so
## neighbors don't rock in lockstep. Stored in the red channel as radians / TAU.
static func sway_phase_color(world_position: Vector2, material: ShaderMaterial) -> Color:
	var gust: Variant = material.get_shader_parameter(&"gust_frequency") if material != null else null
	var frequency: float = float(gust) if gust != null else 0.004
	var offset: float = fposmod(sin(world_position.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0) * 1.5
	return Color(fposmod(world_position.x * frequency + offset, TAU) / TAU, 1.0, 1.0, 1.0)


## Every bush sprite (ground and mesas). Each has its base at its origin.
func get_bushes() -> Array[Sprite2D]:
	var bushes: Array[Sprite2D] = []
	var holders: Array[Node2D] = [_ground_bushes]
	holders.append_array(_mesa_bushes)
	for holder: Node2D in holders:
		for child: Node in holder.get_children():
			if child is Sprite2D and not child.is_queued_for_deletion():
				bushes.append(child)
	return bushes


## Mesa plant materials, which need the wind like the originals do.
func get_mesa_plant_materials() -> Array[ShaderMaterial]:
	return _bush_materials + _tree_materials


## Materials that fade into the sky, which need to know what the sky looks like.
func get_hazed_materials() -> Array[ShaderMaterial]:
	return _bush_materials + _tree_materials + _tile_materials


func _hazed_copy(source: ShaderMaterial, tier: int) -> ShaderMaterial:
	var copy: ShaderMaterial = source.duplicate()
	copy.set_shader_parameter(&"haze_amount", mesa_haze[tier])
	return copy


## Generates a segment from [param world_seed] starting at [param start_row] and builds it.
func generate(world_seed: int, start_row: int = 0) -> void:
	build(WorldGenerator.new().generate(settings, world_seed, start_row))


## Builds [param new_layout] (replacing what was built).
func build(new_layout: WorldLayout) -> void:
	_clear()
	layout = new_layout
	for step: Callable in _build_steps():
		step.call()
	generated.emit(layout)


## Builds [param new_layout] over several frames (one step per frame), so adding a segment
## while playing doesn't stall a frame. Await it; [signal generated] comes at the end.
func build_over_frames(new_layout: WorldLayout) -> void:
	_clear()
	layout = new_layout
	for step: Callable in _build_steps():
		step.call()
		await get_tree().process_frame
	generated.emit(layout)


## The build in steps of similar cost (each a few ms to ~15 ms for a 240-column segment).
func _build_steps() -> Array[Callable]:
	var tile: Vector2 = _ground.tile_set.tile_size
	var layers: Array[TileMapLayer] = [_ground, _corner_fill, _lips]
	layers.append_array(_mesa_layers)
	var steps: Array[Callable] = [_build_ground, _build_mesas]
	for i: int in _warped.size():
		var tier: int = _warped_tiers[i]
		if tier < 0:
			_warped[i].shade = _ground_shade
		steps.append(func() -> void:
			_warped[i].build(layers[i], func(x: float) -> float: return layout.lift_at(x / tile.x, tier)))
	# The ground's collision is the biggest piece: in four parts.
	var quarter: int = ceili(layout.width() / 4.0)
	for part: int in 4:
		var first: int = part * quarter
		steps.append(func() -> void:
			_build_collision(_ground, _bodies[0], -1, first, first + quarter - 1 if part < 3 else 1 << 30))
	for tier: int in _mesa_layers.size():
		steps.append(func() -> void: _build_collision(_mesa_layers[tier], _bodies[tier + 1], tier))
	steps.append(_build_rocks)
	steps.append(_build_crates)
	steps.append(func() -> void:
		_build_plants(layout.bushes, bush_textures, bush_material, _bush_materials, BUSH_SINK, _ground_bushes, _mesa_bushes, "Bush")
		_build_plants(layout.trees, tree_textures, tree_material, _tree_materials, TREE_SINK, _ground_trees, _mesa_trees, "", true))
	return steps


## No mesa behind a point ([method backdrop_depth_at]).
const NO_BACKDROP: int = 1


## The draw depth ("stand_z") of the nearest mesa drawn at [param point] (global), the face a
## splash flying past the characters would hit; [constant NO_BACKDROP] if only sky is there.
func backdrop_depth_at(point: Vector2) -> int:
	if layout == null:
		return NO_BACKDROP
	for tier: int in _mesa_layers.size():
		var layer: TileMapLayer = _mesa_layers[tier]
		var local: Vector2 = layer.to_local(point)
		local.y += layout.lift_at(local.x / float(layer.tile_set.tile_size.x), tier)
		if layer.get_cell_source_id(layer.local_to_map(local)) != -1:
			return int(layer.get_meta(&"stand_z", 0))
	return NO_BACKDROP


## What a blood stain on [param collider] (a body a ray hit) at [param point] (global) is
## drawn on and clipped to: the chunk of tiles there (ground or mesa) or the crate's sprite;
## null if none.
func stain_surface(collider: Object, point: Vector2) -> CanvasItem:
	var body: int = _bodies.find(collider)
	if body >= 0:
		# Body 0 is the ground (drawn by the first warped layer), body 1 + t mesa tier t.
		var warped: WarpedTiles = _warped[0] if body == 0 else _warped[_warped_tiers.find(body - 1)]
		return warped.chunk_at(point)
	var node := collider as Node
	if node != null and _crates.is_ancestor_of(node):
		return node.get_node_or_null(^"Sprite") as CanvasItem
	return null


## Trees, bushes and crates (their sprites) at draw depth [param depth] (a "stand_z": 0 the
## ground, else a mesa tier's) whose drawn rect comes within [param reach] px of
## [param point] (global), nearest first: what blood spilled there can stain.
func blood_props_near(point: Vector2, reach: float, depth: int) -> Array[Sprite2D]:
	var holders: Array[Node2D] = []
	var crates: bool = depth == 0
	if crates:
		holders = [_ground_trees, _ground_bushes]
	else:
		var tiers: Array[int] = [NEAR_MESA_Z, FAR_MESA_Z]
		var tier: int = tiers.find(depth)
		if tier < 0:
			return []
		holders = [_mesa_trees[tier], _mesa_bushes[tier]]
	var sprites: Array[Sprite2D] = []
	for holder: Node2D in holders:
		for child: Node in holder.get_children():
			if child is Sprite2D:
				sprites.append(child)
	if crates:
		for crate: Node in _crates.get_children():
			var sprite: Sprite2D = crate.get_node_or_null(^"Sprite") as Sprite2D
			if sprite != null:
				sprites.append(sprite)
	var found: Array[Sprite2D] = []
	var distances: Array[float] = []
	for sprite: Sprite2D in sprites:
		if sprite.is_queued_for_deletion() or sprite.texture == null:
			continue
		var rect: Rect2 = sprite.global_transform * sprite.get_rect()
		var nearest: Vector2 = point.clamp(rect.position, rect.end)
		var distance: float = nearest.distance_to(point)
		if distance > reach:
			continue
		var at: int = distances.bsearch(distance)
		distances.insert(at, distance)
		found.insert(at, sprite)
	return found


## The tiles of the nearest mesa drawn at [param point] (global; see backdrop_depth_at),
## for a stain splashed onto it; null if none.
func backdrop_surface(point: Vector2) -> CanvasItem:
	var depth: int = backdrop_depth_at(point)
	if depth == NO_BACKDROP:
		return null
	for tier: int in _mesa_layers.size():
		if int(_mesa_layers[tier].get_meta(&"stand_z", 0)) == depth:
			return _warped[_warped_tiers.find(tier)].chunk_at(point)
	return null


## Global x range a stain on [param surface] (from stain_surface) stays within, so it isn't
## cut by a chunk edge (INF either way for a crate).
func stain_span(surface: CanvasItem) -> Vector2:
	var tiles := surface.get_parent() as WarpedTiles
	return tiles.chunk_span(surface as Node2D) if tiles != null else Vector2(-INF, INF)


## Area covered by the columns (global), from [param headroom] rows above the highest ground down to the last row.
func get_bounds(headroom: int = 12) -> Rect2:
	var tile: Vector2 = _ground.tile_set.tile_size
	var top: float = (settings.min_row - headroom) * tile.y
	# Hills lift whole columns, so the bottom edge rises by up to hill_height.
	var bottom: float = (layout.bottom_row + 1) * tile.y - settings.hill_height
	return Rect2(global_position.x, top, layout.width() * tile.x, bottom - top)


## Width of the segment (px).
func get_width() -> float:
	return layout.width() * float(_ground.tile_set.tile_size.x) if layout != null else 0.0


## Column containing world-space [param x]. May be outside the world.
func get_column(x: float) -> int:
	return floori(x / _ground.tile_set.tile_size.x)


## Point (global) on the ground surface at the middle of [param column].
func get_surface_position(column: int) -> Vector2:
	var tile: Vector2 = _ground.tile_set.tile_size
	return global_position + Vector2((column + 0.5) * tile.x, layout.surface[column] * tile.y - layout.lift_at(column + 0.5))


## Up to [param count] random resting spots for pickups, on top of the ground and of
## the mesas where their tops show. Each is {"position": point (global) on the surface,
## "stand_z": draw depth of that surface, as characters standing there get}. Skips
## columns with crates and columns in [param skip_columns]; one spot per column at most.
func get_pickup_spots(count: int, rng: RandomNumberGenerator, skip_columns: Array[int] = []) -> Array[Dictionary]:
	var tile: Vector2 = _ground.tile_set.tile_size
	var crate_columns: Dictionary = {}
	for cell: Vector2i in layout.crates:
		crate_columns[cell.x] = true
	var candidates: Array[Dictionary] = []
	for column: int in layout.width():
		if crate_columns.has(column) or skip_columns.has(column):
			continue
		if layout.has_ground(column):
			candidates.append({"column": column, "row": layout.surface[column], "stand_z": 0, "tier": -1})
	var tiers: Array[int] = [NEAR_MESA_Z, FAR_MESA_Z]
	for mesa: WorldLayout.Mesa in layout.mesas:
		for column: int in range(mesa.first_column, mesa.last_column() + 1):
			if column < 0 or column >= layout.width() or skip_columns.has(column):
				continue
			# Only where the mesa top is above the ground in front of it, so it shows.
			if layout.has_ground(column) and layout.surface[column] <= mesa.top_row:
				continue
			candidates.append({"column": column, "row": mesa.top_row, "stand_z": tiers[mini(mesa.tier, tiers.size() - 1)],
				"tier": mesa.tier})
	# Shuffle with the given generator, so a seed gives the same spots.
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Dictionary = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var spots: Array[Dictionary] = []
	for candidate: Dictionary in candidates.slice(0, count):
		var x: float = (float(candidate.column) + rng.randf_range(0.25, 0.75)) * tile.x
		var lift: float = layout.lift_at(x / tile.x, int(candidate.tier))
		spots.append({"position": global_position + Vector2(x, float(candidate.row) * tile.y - lift),
			"stand_z": candidate.stand_z})
	return spots


func _clear() -> void:
	_solid_by_column.clear()
	_ground.clear()
	_corner_fill.clear()
	_lips.clear()
	for mesa_layer: TileMapLayer in _mesa_layers:
		mesa_layer.clear()
	var holders: Array[Node2D] = [_crates, _ground_bushes, _ground_trees]
	holders.append_array(_rock_holders)
	holders.append_array(_mesa_bushes)
	holders.append_array(_mesa_trees)
	for holder: Node2D in holders:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()


func _build_ground() -> void:
	_smooth_surface()
	for column: int in layout.width():
		if not layout.has_ground(column):
			continue
		var top: int = layout.surface[column]
		for row: int in range(top, layout.bottom_row + 1):
			var left_open: bool = not layout.is_solid(column - 1, row)
			var right_open: bool = not layout.is_solid(column + 1, row)
			var cell := Vector2i(column, row)
			GroundTiles.place(_ground, cell, GroundTiles.edge_for(left_open, right_open), row == top)
			if row > top and not left_open and not right_open:
				_place_corner_if_needed(cell)


## The ground's surface smoothed over ground_fade_smooth columns either side (px), for
## [method _ground_shade].
func _smooth_surface() -> void:
	var tile: float = _ground.tile_set.tile_size.y
	var width: int = layout.width()
	_fade_surface.resize(width)
	for column: int in width:
		var sum: float = 0.0
		var count: int = 0
		for near: int in range(column - ground_fade_smooth, column + ground_fade_smooth + 1):
			var at: int = clampi(near, 0, width - 1)
			if layout.has_ground(at):
				sum += layout.surface[at]
				count += 1
		_fade_surface[column] = (sum / count if count > 0 else float(layout.bottom_row)) * tile


## How bright the ground is at a point (local px, before the hills' lift): darker the
## deeper it is below the smoothed surface (the Ground fade settings).
func _ground_shade(x: float, y: float) -> float:
	if _fade_surface.is_empty():
		return 1.0
	var tile: float = _ground.tile_set.tile_size.x
	var at: float = clampf(x / tile - 0.5, 0.0, _fade_surface.size() - 1.0)
	var left: int = floori(at)
	var right: int = mini(left + 1, _fade_surface.size() - 1)
	var surface: float = lerpf(_fade_surface[left], _fade_surface[right], at - left)
	var deep: float = smoothstep(ground_fade_start, ground_fade_start + ground_fade_depth, y - surface)
	return lerpf(1.0, ground_fade_dark, deep)


func _place_corner_if_needed(cell: Vector2i) -> void:
	if not layout.is_solid(cell.x - 1, cell.y - 1):
		GroundTiles.place_corner(_ground, _corner_fill, _lips, cell, GroundTiles.Edge.LEFT)
	elif not layout.is_solid(cell.x + 1, cell.y - 1):
		GroundTiles.place_corner(_ground, _corner_fill, _lips, cell, GroundTiles.Edge.RIGHT)


func _build_mesas() -> void:
	for mesa: WorldLayout.Mesa in layout.mesas:
		var lowest: int = mesa.top_row
		for column: int in range(mesa.first_column, mesa.last_column() + 1):
			lowest = maxi(lowest, layout.surface[column])
		var bottom: int = mini(lowest + MESA_OVERLAP_ROWS, layout.bottom_row)
		for column: int in range(mesa.first_column, mesa.last_column() + 1):
			var edge: GroundTiles.Edge = GroundTiles.edge_for(
				column == mesa.first_column, column == mesa.last_column())
			for row: int in range(mesa.top_row, bottom + 1):
				GroundTiles.place(_mesa_layers[mesa.tier], Vector2i(column, row), edge,
					row == mesa.top_row, GroundTiles.BACKDROP)


## Scatters rock clusters over the dirt of the ground and the mesas (see the Rocks
## settings). Each cell rolls from the world seed and where it is, so a segment built again
## gets the same.
func _build_rocks() -> void:
	if rock_textures.is_empty() or rock_cluster_chance <= 0.0:
		return
	var tile: Vector2 = _ground.tile_set.tile_size
	# Where rocks may go, by tier (-1: ground): Vector2i cell -> the top's y (px) above it.
	var cells: Dictionary = {-1: {}}
	for column: int in layout.width():
		if not layout.has_ground(column):
			continue
		var top: int = layout.surface[column]
		for row: int in range(top, layout.bottom_row + 1):
			# Inner dirt only: solid on both sides here and in the row above (no wall edges,
			# no inner-corner grass).
			var inner: bool = layout.is_solid(column - 1, row) and layout.is_solid(column + 1, row)
			if row > top:
				inner = inner and layout.is_solid(column - 1, row - 1) and layout.is_solid(column + 1, row - 1)
			if inner and _deep_enough(row, top, tile):
				cells[-1][Vector2i(column, row)] = top * tile.y
	for mesa: WorldLayout.Mesa in layout.mesas:
		if mesa.last_column() - mesa.first_column + 1 < rock_mesa_min_columns:
			continue
		if not cells.has(mesa.tier):
			cells[mesa.tier] = {}
		var mesa_cells: Dictionary = {}
		var lowest: int = mesa.top_row
		for column: int in range(mesa.first_column, mesa.last_column() + 1):
			lowest = maxi(lowest, layout.surface[column])
		var bottom: int = mini(lowest + MESA_OVERLAP_ROWS, layout.bottom_row)
		for column: int in range(mesa.first_column + 1, mesa.last_column()):
			# Only what shows above the ground in front.
			for row: int in range(mesa.top_row, mini(bottom, layout.surface[column] - 1) + 1):
				if _deep_enough(row, mesa.top_row, tile):
					mesa_cells[Vector2i(column, row)] = mesa.top_row * tile.y
		# Small mesas get none.
		if mesa_cells.size() >= rock_mesa_min_cells:
			cells[mesa.tier].merge(mesa_cells)
	for tier: int in cells:
		var placed: Array[Vector3] = []  # every rock of this tier so far: x, y, radius
		for cell: Vector2i in cells[tier]:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([layout.world_seed, cell.x, cell.y, tier, "rocks"])
			if rng.randf() < rock_cluster_chance:
				_place_rock_cluster(cell, tier, cells[tier], rng, tile, placed)


## Whether part of [param row] lies rock_min_depth below the top row [param top].
func _deep_enough(row: int, top: int, tile: Vector2) -> bool:
	return (row + 1 - top) * tile.y > rock_min_depth + 12.0


## One cluster around [param cell]'s middle: each rock tries a few spots in reach until one
## lies in a cell rocks may use ([param cells]) and clear of every rock so far
## ([param placed]: x, y, radius), which it joins.
func _place_rock_cluster(cell: Vector2i, tier: int, cells: Dictionary, rng: RandomNumberGenerator,
		tile: Vector2, placed: Array[Vector3]) -> void:
	var middle: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * tile
	for n: int in rng.randi_range(rock_cluster_size.x, rock_cluster_size.y):
		var size: float = rng.randf_range(rock_scale.x, rock_scale.y)
		if rng.randf() < rock_odd_size_chance:  # an odd one: smaller (up to 0.6×) or larger (up to 1.3×)
			size *= lerpf(1.0, rock_odd_scale.x if rng.randf() < 0.5 else rock_odd_scale.y, rng.randf_range(0.5, 1.0))
		var texture: Texture2D = rock_textures[rng.randi_range(0, rock_textures.size() - 1)]
		# Its outline as a circle: half the picture's larger side, less its padding.
		var base: float = maxf(texture.get_width(), texture.get_height()) * 0.5 - 2.0
		for attempt: int in 10:
			var spot: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * rock_cluster_radius
			var at := Vector2i((spot / tile).floor())
			if not cells.has(at):
				continue
			spot.y = maxf(spot.y, float(cells[at]) + rock_min_depth)
			var radius: float = base * size
			if radius >= rock_big_radius and _too_many_big(spot, placed):
				size = minf(size, (rock_big_radius - 0.5) / base)  # too many big ones here
				radius = base * size
			var clear: bool = true
			for other: Vector3 in placed:
				if spot.distance_to(Vector2(other.x, other.y)) < radius + other.z + rock_min_gap:
					clear = false
					break
			if not clear:
				continue
			placed.append(Vector3(spot.x, spot.y, radius))
			var rock := Sprite2D.new()
			rock.texture = texture
			rock.use_parent_material = true
			rock.rotation = rng.randf_range(-rock_tilt, rock_tilt)
			rock.scale = Vector2.ONE * size
			var shade: float = rng.randf_range(rock_lightness.x, rock_lightness.y)
			if rng.randf() < rock_dark_chance:
				shade *= rng.randf_range(rock_dark_shade.x, rock_dark_shade.y)
			if tier < 0:
				shade *= _ground_shade(spot.x, spot.y)  # darker deep down, like the dirt
			rock.self_modulate = Color(shade, shade, shade)
			rock.position = spot - Vector2(0.0, layout.lift_at(spot.x / tile.x, tier))
			_rock_holders[tier + 1].add_child(rock)
			break


## Whether a big rock at [param spot] would leave it, or a big rock near it, with more
## than rock_big_max big rocks (itself included) within rock_big_reach px.
func _too_many_big(spot: Vector2, placed: Array[Vector3]) -> bool:
	var near: Array[Vector2] = _big_rocks_near(spot, placed)
	if near.size() + 1 > rock_big_max:
		return true
	for other: Vector2 in near:
		if _big_rocks_near(other, placed).size() + 1 > rock_big_max:  # counts itself, and the new one
			return true
	return false


## The big rocks (see rock_big_radius) of [param placed] within rock_big_reach px of
## [param spot].
func _big_rocks_near(spot: Vector2, placed: Array[Vector3]) -> Array[Vector2]:
	var near: Array[Vector2] = []
	for other: Vector3 in placed:
		var at := Vector2(other.x, other.y)
		if other.z >= rock_big_radius and spot.distance_to(at) < rock_big_reach:
			near.append(at)
	return near


## Bends the tile layers into the layout's hills: their drawing and their collision.
## [param body] gets the collision polygons of [param layer]'s exposed tiles, bent by the
## lift of [param tier]. Exposed: next to an empty cell, or to a tile that doesn't fill
## its cell (inset wall edges leave part of the cell below or beside them open). Inner
## ones can't be touched.
## Only cells in columns [param first]..[param last] (inclusive), so a big layer can be
## done in parts; the first part (or a whole build) clears the body first.
func _build_collision(layer: TileMapLayer, body: StaticBody2D, tier: int, first: int = -(1 << 30),
		last: int = 1 << 30) -> void:
	if first == -(1 << 30) or first <= 0:
		for shape_owner: int in body.get_shape_owners():
			body.remove_shape_owner(shape_owner)
	var tile: Vector2 = layer.tile_set.tile_size
	for cell: Vector2i in layer.get_used_cells():
		if cell.x < first or cell.x > last or not _is_exposed(layer, cell):
			continue
		var source: TileSetAtlasSource = layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
		if source == null:
			continue
		var data: TileData = source.get_tile_data(layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell))
		var center: Vector2 = layer.map_to_local(cell)
		for i: int in data.get_collision_polygons_count(0):
			var points := PackedVector2Array()
			for point: Vector2 in data.get_collision_polygon_points(0, i):
				var at: Vector2 = center + point
				at.y -= layout.lift_at(at.x / tile.x, tier)
				points.append(at)
			var shape := ConvexPolygonShape2D.new()
			shape.points = points
			if tier < 0 and not data.is_collision_polygon_one_way(0, i):
				if not _solid_by_column.has(cell.x):
					_solid_by_column[cell.x] = []
				(_solid_by_column[cell.x] as Array).append(points)
			var shape_owner: int = body.create_shape_owner(body)
			body.shape_owner_add_shape(shape_owner, shape)
			if data.is_collision_polygon_one_way(0, i):
				# The tile's own margin: shape owners default to 0, which never lets
				# anything land on a one-way shape.
				body.shape_owner_set_one_way_collision(shape_owner, true)
				body.shape_owner_set_one_way_collision_margin(shape_owner, data.get_collision_polygon_one_way_margin(0, i))


static func _is_exposed(layer: TileMapLayer, cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not _fills_cell(layer, cell + offset):
			return true
	return false


## Whether [param cell] holds a tile whose collision is the whole cell.
static func _fills_cell(layer: TileMapLayer, cell: Vector2i) -> bool:
	var source: TileSetAtlasSource = layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource 		if layer.get_cell_source_id(cell) != -1 else null
	if source == null:
		return false
	var data: TileData = source.get_tile_data(layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell))
	if data.get_collision_polygons_count(0) != 1:
		return false
	var half: Vector2 = Vector2(layer.tile_set.tile_size) * 0.5
	var points: PackedVector2Array = data.get_collision_polygon_points(0, 0)
	var box := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)
	return box.position.is_equal_approx(-half) and box.size.is_equal_approx(half * 2.0)


## Crates, stacked bottom-up per column on the (level) ground, each with its own size and
## lightness (random per seed).
func _build_crates() -> void:
	var tile: Vector2 = _ground.tile_set.tile_size
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.world_seed * 131 + 3
	var built: Array[Dictionary] = []  # {crate, column, half (half its width), half_height, snapped}
	var columns: Dictionary = {}  # column -> rows
	for cell: Vector2i in layout.crates:
		if not columns.has(cell.x):
			columns[cell.x] = []
		(columns[cell.x] as Array).append(cell.y)
	for column: int in columns:
		var rows: Array = columns[column]
		rows.sort()
		rows.reverse()  # bottom first
		var x: float = (column + 0.5) * tile.x
		var base: float = layout.surface[column] * tile.y - layout.lift_at(column + 0.5)
		for row: int in rows:
			var size: float = rng.randf_range(crate_scale.x, crate_scale.y)
			var lightness: float = rng.randf_range(crate_lightness.x, crate_lightness.y)
			var crate: Node2D = crate_scene.instantiate()
			crate.position = Vector2(x, base - tile.y * 0.5 * size)
			var sprite: Sprite2D = crate.get_node(^"Sprite")
			sprite.set_meta(&"interact_action", "Click to search")
			sprite.scale = Vector2.ONE * size
			sprite.self_modulate = Color(lightness, lightness, lightness)
			var shape_node: CollisionShape2D = crate.get_node(^"Shape")
			var shape: RectangleShape2D = shape_node.shape.duplicate()
			shape.size *= size
			shape_node.shape = shape
			var snap: float = _wall_snap(crate.position, shape.size)
			crate.position.x += snap
			_crates.add_child(crate)
			built.append({"crate": crate, "column": column, "half": shape.size.x * 0.5,
				"half_height": shape.size.y * 0.5, "snapped": snap != 0.0})
			base -= tile.y * size
	_close_crate_gaps(built)


## Slides crates in neighbouring columns together where the gap between them is between
## crate_gap_ignore and crate_min_gap (see there): the one not pushed against a wall moves
## (the right one if both or neither were), toward the other until they touch. A few passes,
## so a crate moved can pull its own neighbour along.
func _close_crate_gaps(built: Array[Dictionary]) -> void:
	for _pass: int in 4:
		var moved: bool = false
		for a: Dictionary in built:
			for b: Dictionary in built:
				if int(b.column) != int(a.column) + 1:
					continue
				var left: Node2D = a.crate
				var right: Node2D = b.crate
				var overlap: float = minf(left.position.y + float(a.half_height), right.position.y + float(b.half_height)) 					- maxf(left.position.y - float(a.half_height), right.position.y - float(b.half_height))
				if overlap < 8.0:
					continue
				var gap: float = (right.position.x - float(b.half)) - (left.position.x + float(a.half))
				if gap <= crate_gap_ignore or gap >= crate_min_gap:
					continue
				if bool(b.snapped) and not bool(a.snapped):
					left.position.x += gap
				else:
					right.position.x -= gap
				moved = true
		if not moved:
			return


## How far (px, signed) to move a crate at [param center] with collision [param size] so a
## narrow gap between its top and a ground wall beside it closes (0 if none).
func _wall_snap(center: Vector2, size: Vector2) -> float:
	var y: float = center.y - size.y * 0.5 - 3.0
	var best: float = 0.0
	var best_gap: float = INF
	for side: float in [-1.0, 1.0]:
		var edge: float = center.x + side * size.x * 0.5
		var gap: float = _wall_gap(Vector2(edge, y), side, crate_wall_snap)
		if gap > 0.5 and gap < best_gap:
			best_gap = gap
			best = side * gap
	return best


## Distance (px) from [param from] along x toward [param side] to the nearest solid
## (not one-way) ground collision, up to [param reach]; INF if none.
func _wall_gap(from: Vector2, side: float, reach: float) -> float:
	var to: Vector2 = from + Vector2(side * reach, 0.0)
	var low: float = minf(from.x, to.x)
	var high: float = maxf(from.x, to.x)
	var nearest: float = INF
	var tile: float = float(_ground.tile_set.tile_size.x)
	for column: int in range(floori(low / tile) - 1, floori(high / tile) + 2):
		for polygon: Variant in _solid_by_column.get(column, []):
			var points: PackedVector2Array = polygon
			nearest = minf(nearest, _polygon_gap(points, from, to, low, high))
	return nearest


## Distance along x from [param from] to where the segment to [param to] first crosses
## [param points]' edges (INF if it doesn't).
static func _polygon_gap(points: PackedVector2Array, from: Vector2, to: Vector2, low: float, high: float) -> float:
	var nearest: float = INF
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		if maxf(a.x, b.x) < low or minf(a.x, b.x) > high or maxf(a.y, b.y) < from.y or minf(a.y, b.y) > from.y:
			continue
		var hit: Variant = Geometry2D.segment_intersects_segment(from, to, a, b)
		if hit != null:
			nearest = minf(nearest, absf((hit as Vector2).x - from.x))
	return nearest


func _build_plants(plants: Array[WorldLayout.Plant], textures: Array[Texture2D], ground_material: ShaderMaterial,
		mesa_materials: Array[ShaderMaterial], sink: float, ground_holder: Node2D, mesa_holders: Array[Node2D],
		interact_name: String, trees: bool = false) -> void:
	if textures.is_empty():
		return
	var tile: Vector2 = _ground.tile_set.tile_size
	for plant: WorldLayout.Plant in plants:
		var index: int = mini(int(plant.variant_roll * textures.size()), textures.size() - 1)
		var node := Sprite2D.new()
		node.texture = textures[index]
		if trees:
			# Two rolls of its own (seeded by where it stands) for the picker.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([layout.world_seed, roundi(plant.column * 100.0), plant.row, plant.tier, "tree"])
			node.set_meta(&"tree_rolls", Vector3(plant.variant_roll, rng.randf(), rng.randf()))
			node.set_meta(&"tree_x", plant.column * tile.x)
			node.set_meta(&"tree_tier", plant.tier)  # -1: on the ground
			node.add_to_group(&"trees")  # (FallingLeaves)
			node.texture = _picked_tree(node)
		# Base at the origin, which is what the sway shader rocks around.
		node.centered = false
		node.material = ground_material if plant.tier < 0 else mesa_materials[plant.tier]
		node.scale = Vector2.ONE * plant.scale
		node.position = Vector2(plant.column * tile.x,
			plant.row * tile.y + sink * plant.scale - layout.lift_at(plant.column, plant.tier))
		node.self_modulate = sway_phase_color(node.position, node.material as ShaderMaterial)
		# Its red channel is the sway phase, not a color (see InteractionHover's highlight).
		node.set_meta(&"sway_phase_in_red", true)
		_fit_plant(node)
		var holder: Node2D = ground_holder if plant.tier < 0 else mesa_holders[plant.tier]
		holder.add_child(node)
		if not interact_name.is_empty():
			# Hoverable (see InteractionHover); its name shows as a tooltip.
			node.set_meta(&"interact_name", interact_name)
			node.set_meta(&"interact_action", "Click to forage")
			node.add_to_group(&"interactable")
			_grow_forage(node, plant)


## Places [param node]'s picture with its base at the origin (what the sway shader rocks
## around) and gives it room to sway (its drawn rect).
func _fit_plant(node: Sprite2D) -> void:
	var size: Vector2 = node.texture.get_size()
	node.offset = Vector2(-size.x * 0.5, -size.y)
	RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true,
		Rect2(-size.x * 0.5, -size.y, size.x, size.y).grow_individual(SWAY_MARGIN, 0.0, SWAY_MARGIN, 0.0))


## The picture for the tree [param node] (its "tree_rolls" and "tree_x" metadata): what
## [member tree_picker] says, else one of [member tree_textures] by its variant roll.
func _picked_tree(node: Sprite2D) -> Texture2D:
	var rolls: Vector3 = node.get_meta(&"tree_rolls")
	if tree_picker.is_valid():
		var picked: Variant = tree_picker.call(global_position.x + float(node.get_meta(&"tree_x")), rolls.x, Vector2(rolls.y, rolls.z))
		if picked is Texture2D:
			return picked
	return tree_textures[mini(int(rolls.x * tree_textures.size()), tree_textures.size() - 1)]


## Asks [member tree_picker] again for every tree already built (e.g. once the regions
## are known: the first segment is built before the spawn point is).
func refresh_trees() -> void:
	var holders: Array[Node2D] = [_ground_trees]
	holders.append_array(_mesa_trees)
	for holder: Node2D in holders:
		for child: Node in holder.get_children():
			var node := child as Sprite2D
			if node != null and node.has_meta(&"tree_rolls"):
				var texture: Texture2D = _picked_tree(node)
				if texture != node.texture:
					node.texture = texture
					_fit_plant(node)


## Rolls what [param bush] bears (see [member bush_forage]): its "forage_item" and
## "forage_count" metadata (count 0: none, and its note says "Empty"), and the berries
## drawn on it, a child "Forage" (its "forage_sprite" metadata). The child sways with the
## bush: no position or rotation of its own (the sway shader turns it around the bush's
## base, which is its origin too), the bush's material and sway phase.
func _grow_forage(bush: Sprite2D, plant: WorldLayout.Plant) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([layout.world_seed, roundi(plant.column * 100.0), plant.row, plant.tier])
	var item: ItemDefinition = null
	if not bush_forage.is_empty() and rng.randf() < forage_chance:
		item = bush_forage[rng.randi_range(0, bush_forage.size() - 1)]
	var count: int = rng.randi_range(forage_count.x, forage_count.y) if item != null else 0
	bush.set_meta(&"forage_item", item)
	bush.set_meta(&"forage_count", count)
	if count <= 0:
		bush.set_meta(&"interact_note", "Empty")
		return
	if item.bush_textures.is_empty():
		return
	var berries := Sprite2D.new()
	berries.name = "Forage"
	berries.texture = item.bush_textures[rng.randi_range(0, item.bush_textures.size() - 1)]
	berries.use_parent_material = true
	berries.self_modulate = bush.self_modulate  # the sway phase
	berries.set_meta(&"sway_phase_in_red", true)
	berries.flip_h = rng.randf() < 0.5
	var bush_size: Vector2 = bush.texture.get_size()
	var size: Vector2 = berries.texture.get_size()
	var share: float = rng.randf_range(forage_width.x, forage_width.y)
	var fit: float = minf(bush_size.x * share / size.x, bush_size.y * share / size.y)
	berries.scale = Vector2.ONE * fit
	berries.centered = false
	# On the bush's middle (in the bush's space, base at 0), barely off it.
	var visible_height: float = bush_size.y - BUSH_SINK
	var middle_y: float = -(BUSH_SINK + visible_height * forage_height) + bush_size.y * rng.randf_range(0.0, 0.03)
	var highest: float = -bush_size.y * (1.0 - forage_top_margin) + size.y * fit * 0.5
	var middle := Vector2(bush_size.x * rng.randf_range(-0.03, 0.03), maxf(middle_y, highest))
	berries.offset = middle / fit - size * 0.5
	bush.add_child(berries)
	bush.set_meta(&"forage_sprite", berries)
	# Small rising sparkles from all over the bush (as hearts give off), a hint it can be
	# foraged; they stop once it is picked clean (the level's _mark_loot, by "loot_sparkles").
	if forage_sparkles > 0:
		var glints := LootSparkles.new()
		glints.name = "Sparkles"
		# Its visible picture (above the sunk base), a little in from its padded edges.
		var shown := Vector2(bush_size.x, bush_size.y - BUSH_SINK)
		glints.position = Vector2(0.0, -BUSH_SINK - shown.y * 0.5)
		glints.setup(forage_sparkles, shown * 0.5 * forage_sparkle_bounds)
		bush.add_child(glints)
		glints.set_on(true)
		bush.set_meta(&"loot_sparkles", glints)
