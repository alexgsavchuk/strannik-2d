class_name GroundTiles
## Names for the tiles in resources/world/ground_tileset.tres (see docs/tech/world_generation.md).

enum Edge { LEFT, MIDDLE, RIGHT }

## Alternative id of the background version: one-way top, no collision below.
const BACKDROP: int = 1

const _SOURCE_MAIN: int = 0
const _SOURCE_RIGHT: int = 1
const _SOURCE_LIP: int = 2
const _SOURCE_FILL_LEFT: int = 3
const _SOURCE_FILL_RIGHT: int = 4


static func edge_for(left_open: bool, right_open: bool) -> Edge:
	if left_open:
		return Edge.LEFT
	return Edge.RIGHT if right_open else Edge.MIDDLE


static func place(layer: TileMapLayer, cell: Vector2i, edge: Edge, is_top: bool, alternative: int = 0) -> void:
	var y: int = 0 if is_top else 1
	if edge == Edge.RIGHT:
		layer.set_cell(cell, _SOURCE_RIGHT, Vector2i(0, y), alternative)
	else:
		layer.set_cell(cell, _SOURCE_MAIN, Vector2i(1 if edge == Edge.LEFT else 2, y), alternative)


## Closes the inner corner in an interior cell whose upper neighbor is a wall edge.
## [param wall_edge] is the open side of that wall. Wall edge art is inset, so part of the
## cell is a ledge: grass on the open part, plain dirt under the wall, and a rounded grass end.
static func place_corner(ground: TileMapLayer, fill: TileMapLayer, lips: TileMapLayer,
		cell: Vector2i, wall_edge: Edge) -> void:
	place(ground, cell, Edge.MIDDLE, true)
	var wall_is_left_edge: bool = wall_edge == Edge.LEFT
	fill.set_cell(cell, _SOURCE_FILL_LEFT if wall_is_left_edge else _SOURCE_FILL_RIGHT, Vector2i.ZERO)
	lips.set_cell(cell, _SOURCE_LIP, Vector2i(Edge.RIGHT if wall_is_left_edge else Edge.LEFT, 0))
