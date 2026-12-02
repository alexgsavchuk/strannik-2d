class_name WorldLayout
extends RefCounted
## Plain data produced by [WorldGenerator]: what the world is, not how it is drawn.

## Surface value of a column with no ground.
const GAP: int = 1 << 20

## A one-way platform column behind the ground. [member tier] 0 is the nearest.
class Mesa:
	var first_column: int
	var width: int
	var top_row: int
	var tier: int

	func last_column() -> int:
		return first_column + width - 1

## A bush or tree standing on the top edge of [member row].
class Plant:
	## Horizontal position in (fractional) tiles.
	var column: float
	var row: int
	var variant_roll: float
	var scale: float
	## -1 on the ground, otherwise the tier of the mesa it stands on.
	var tier: int

var world_seed: int
var bottom_row: int
## Row of the topmost solid tile per column, or [constant GAP].
var surface: PackedInt32Array
## Cells filled with a crate.
var crates: Array[Vector2i] = []
var mesas: Array[Mesa] = []
var bushes: Array[Plant] = []
var trees: Array[Plant] = []


func width() -> int:
	return surface.size()


func has_ground(column: int) -> bool:
	return surface[column] != GAP


## Columns outside the world repeat the end columns, so no edge is drawn there.
func is_solid(column: int, row: int) -> bool:
	return row >= surface[clampi(column, 0, width() - 1)]
