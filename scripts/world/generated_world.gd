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

@export_group("Crates")
## Each crate's size and lightness, random in these ranges (min, max). Size scales the
## crate around its base, collision included; stacks sit on the crate below.
@export var crate_scale: Vector2 = Vector2(0.88, 1.1)
@export var crate_lightness: Vector2 = Vector2(0.78, 1.06)
## A crate whose top is closer than this (px) to a wall beside it is pushed flush against
## the wall: a gap narrower than a character wedges him between the crate's corner and
## the wall.
@export var crate_wall_snap: float = 44.0

var layout: WorldLayout
## Set before adding to the tree: reuse this world's per-tier hazed materials instead of
## making new ones (so the wind and the sky reach every segment through one set).
var share_materials_from: GeneratedWorld = null

## Per mesa tier: copies of the plant and tile materials with that tier's haze.
var _bush_materials: Array[ShaderMaterial] = []
var _tree_materials: Array[ShaderMaterial] = []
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
	steps.append(_build_crates)
	steps.append(func() -> void:
		_build_plants(layout.bushes, bush_textures, bush_material, _bush_materials, BUSH_SINK, _ground_bushes, _mesa_bushes, "Bush")
		_build_plants(layout.trees, tree_textures, tree_material, _tree_materials, TREE_SINK, _ground_trees, _mesa_trees, ""))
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
	holders.append_array(_mesa_bushes)
	holders.append_array(_mesa_trees)
	for holder: Node2D in holders:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()


func _build_ground() -> void:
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
			crate.position.x += _wall_snap(crate.position, shape.size)
			_crates.add_child(crate)
			base -= tile.y * size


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
		interact_name: String) -> void:
	if textures.is_empty():
		return
	var tile: Vector2 = _ground.tile_set.tile_size
	for plant: WorldLayout.Plant in plants:
		var index: int = mini(int(plant.variant_roll * textures.size()), textures.size() - 1)
		var node := Sprite2D.new()
		node.texture = textures[index]
		var size: Vector2 = node.texture.get_size()
		# Base at the origin, which is what the sway shader rocks around.
		node.centered = false
		node.offset = Vector2(-size.x * 0.5, -size.y)
		node.material = ground_material if plant.tier < 0 else mesa_materials[plant.tier]
		node.scale = Vector2.ONE * plant.scale
		node.position = Vector2(plant.column * tile.x,
			plant.row * tile.y + sink * plant.scale - layout.lift_at(plant.column, plant.tier))
		node.self_modulate = sway_phase_color(node.position, node.material as ShaderMaterial)
		# Its red channel is the sway phase, not a color (see InteractionHover's highlight).
		node.set_meta(&"sway_phase_in_red", true)
		RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true,
			Rect2(-size.x * 0.5, -size.y, size.x, size.y).grow_individual(SWAY_MARGIN, 0.0, SWAY_MARGIN, 0.0))
		var holder: Node2D = ground_holder if plant.tier < 0 else mesa_holders[plant.tier]
		holder.add_child(node)
		if not interact_name.is_empty():
			# Hoverable (see InteractionHover); its name shows as a tooltip.
			node.set_meta(&"interact_name", interact_name)
			node.set_meta(&"interact_action", "Click to forage")
			node.add_to_group(&"interactable")
