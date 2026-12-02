class_name GeneratedWorld
extends Node2D
## Generates a [WorldLayout] and builds it from tiles, crates, bushes and trees.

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

var layout: WorldLayout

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


func _ready() -> void:
	_assign_depth()
	for tier: int in _mesa_layers.size():
		_bush_materials.append(_hazed_copy(bush_material, tier))
		_tree_materials.append(_hazed_copy(tree_material, tier))
		_tile_materials.append(_hazed_copy(haze_material, tier))
		_mesa_layers[tier].material = _tile_materials[tier]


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


func generate(world_seed: int) -> void:
	_clear()
	layout = WorldGenerator.new().generate(settings, world_seed)
	_build_ground()
	_build_mesas()
	_build_crates()
	_build_plants(layout.bushes, bush_textures, bush_material, _bush_materials, BUSH_SINK, _ground_bushes, _mesa_bushes, "Bush")
	_build_plants(layout.trees, tree_textures, tree_material, _tree_materials, TREE_SINK, _ground_trees, _mesa_trees, "")
	generated.emit(layout)


## World-space area covered by the columns, from [param headroom] rows above the highest ground down to the last row.
func get_bounds(headroom: int = 12) -> Rect2:
	var tile: Vector2 = _ground.tile_set.tile_size
	var top: float = (settings.min_row - headroom) * tile.y
	return Rect2(0.0, top, layout.width() * tile.x, (layout.bottom_row + 1) * tile.y - top)


## Column containing world-space [param x]. May be outside the world.
func get_column(x: float) -> int:
	return floori(x / _ground.tile_set.tile_size.x)


## Point on the ground surface at the middle of [param column].
func get_surface_position(column: int) -> Vector2:
	var tile: Vector2 = _ground.tile_set.tile_size
	return Vector2((column + 0.5) * tile.x, layout.surface[column] * tile.y)


## Up to [param count] random resting spots for pickups, on top of the ground and of
## the mesas where their tops show. Each is {"position": point on the surface,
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
			candidates.append({"column": column, "row": layout.surface[column], "stand_z": 0})
	var tiers: Array[int] = [NEAR_MESA_Z, FAR_MESA_Z]
	for mesa: WorldLayout.Mesa in layout.mesas:
		for column: int in range(mesa.first_column, mesa.last_column() + 1):
			if column < 0 or column >= layout.width() or skip_columns.has(column):
				continue
			# Only where the mesa top is above the ground in front of it, so it shows.
			if layout.has_ground(column) and layout.surface[column] <= mesa.top_row:
				continue
			candidates.append({"column": column, "row": mesa.top_row, "stand_z": tiers[mini(mesa.tier, tiers.size() - 1)]})
	# Shuffle with the given generator, so a seed gives the same spots.
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Dictionary = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var spots: Array[Dictionary] = []
	for candidate: Dictionary in candidates.slice(0, count):
		var x: float = (float(candidate.column) + rng.randf_range(0.25, 0.75)) * tile.x
		spots.append({"position": Vector2(x, float(candidate.row) * tile.y), "stand_z": candidate.stand_z})
	return spots


func _clear() -> void:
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


func _build_crates() -> void:
	for cell: Vector2i in layout.crates:
		var crate: Node2D = crate_scene.instantiate()
		crate.position = _ground.map_to_local(cell)
		_crates.add_child(crate)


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
		node.position = Vector2(plant.column * tile.x, plant.row * tile.y + sink * plant.scale)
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
			node.add_to_group(&"interactable")
