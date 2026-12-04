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
## Hills: how far (px, + = up) the surface is lifted at each column corner (index c =
## the left side of column c; width() + 1 values). Used by [method lift_at].
var ground_lift: PackedFloat32Array
## The same for mesa tops, per tier (corners outside mesas are 0).
var mesa_lift: Array[PackedFloat32Array] = []
var bushes: Array[Plant] = []
var trees: Array[Plant] = []


func width() -> int:
	return surface.size()


func has_ground(column: int) -> bool:
	return surface[column] != GAP


## Lift (px, + = up) at [param column] (fractional: 0.5 = the middle of column 0) of the
## ground (tier -1) or of mesa tier [param tier]. Linear between corners, which is how
## the tiles are bent, so drawing and collision agree.
func lift_at(column: float, tier: int = -1) -> float:
	var lifts: PackedFloat32Array = ground_lift if tier < 0 else 		(mesa_lift[tier] if tier < mesa_lift.size() else PackedFloat32Array())
	if lifts.size() < 2:
		return 0.0
	var c: float = clampf(column, 0.0, float(lifts.size() - 1))
	var i: int = mini(floori(c), lifts.size() - 2)
	return lerpf(lifts[i], lifts[i + 1], c - float(i))


## Columns outside the world repeat the end columns, so no edge is drawn there.
func is_solid(column: int, row: int) -> bool:
	return row >= surface[clampi(column, 0, width() - 1)]


## This layout mirrored left to right: for a segment joined on the left of another, which
## must end where that one starts (generate it starting there, then mirror it).
func mirrored() -> WorldLayout:
	var w: int = width()
	var copy := WorldLayout.new()
	copy.world_seed = world_seed
	copy.bottom_row = bottom_row
	copy.surface = PackedInt32Array()
	for column: int in w:
		copy.surface.append(surface[w - 1 - column])
	for cell: Vector2i in crates:
		copy.crates.append(Vector2i(w - 1 - cell.x, cell.y))
	for mesa: Mesa in mesas:
		var flipped := Mesa.new()
		flipped.first_column = w - (mesa.first_column + mesa.width)
		flipped.width = mesa.width
		flipped.top_row = mesa.top_row
		flipped.tier = mesa.tier
		copy.mesas.append(flipped)
	copy.ground_lift = _reversed(ground_lift)
	for lifts: PackedFloat32Array in mesa_lift:
		copy.mesa_lift.append(_reversed(lifts))
	for plant: Plant in bushes:
		copy.bushes.append(_flipped_plant(plant, w))
	for plant: Plant in trees:
		copy.trees.append(_flipped_plant(plant, w))
	return copy


static func _flipped_plant(plant: Plant, w: int) -> Plant:
	var flipped := Plant.new()
	flipped.column = float(w) - plant.column
	flipped.row = plant.row
	flipped.variant_roll = plant.variant_roll
	flipped.scale = plant.scale
	flipped.tier = plant.tier
	return flipped


static func _reversed(values: PackedFloat32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i: int in range(values.size() - 1, -1, -1):
		result.append(values[i])
	return result
