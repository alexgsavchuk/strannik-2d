class_name WarpedTiles
extends Node2D
## Draws a [TileMapLayer]'s tiles bent up and down by a lift function (the world's hills,
## see [method WorldLayout.lift_at]): every point of a tile moves up by the lift at its x,
## so a column moves as a whole (walls stay straight) and the top follows the hills. The
## layer itself stays as the data (hidden, its collision off); [GeneratedWorld] builds the
## matching collision.
##
## Tiles are drawn with the tileset's own (padded) atlas, split at column lines so the bend
## is exactly linear between column corners, like the collision. Drawn in chunks of
## [constant CHUNK_COLUMNS] columns, so chunks off screen are culled. Takes the layer's
## z_index and material (mesa haze) as its own.

const CHUNK_COLUMNS: int = 16

var _layer: TileMapLayer
var _lift: Callable
## Optional: func(x: float, y: float) -> float, a brightness for the point (local px,
## before the lift) multiplied into each tile corner's colour (the ground's dark fade).
var shade: Callable


## Draws [param layer]'s current tiles; [param lift] takes a world x (px) and returns how
## far up (px) to move what's there.
func build(layer: TileMapLayer, lift: Callable) -> void:
	_layer = layer
	_lift = lift
	z_index = layer.z_index
	z_as_relative = layer.z_as_relative
	material = layer.material
	light_mask = layer.light_mask
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var chunks: Dictionary = {}  # chunk index -> Array[Vector2i]
	for cell: Vector2i in layer.get_used_cells():
		var index: int = floori(float(cell.x) / CHUNK_COLUMNS)
		if not chunks.has(index):
			chunks[index] = []
		(chunks[index] as Array).append(cell)
	for index: int in chunks:
		var chunk := _Chunk.new()
		chunk.owner_tiles = self
		chunk.cells = chunks[index]
		chunk.index = index
		chunk.use_parent_material = true
		add_child(chunk)


## The chunk drawing the column at [param point] (global), or null. Things that must stay
## within the drawn tiles (blood stains) are added to it as clipped children.
func chunk_at(point: Vector2) -> Node2D:
	if _layer == null:
		return null
	var column: int = floori(to_local(point).x / float(_layer.tile_set.tile_size.x))
	var index: int = floori(float(column) / CHUNK_COLUMNS)
	for child: Node in get_children():
		var chunk := child as _Chunk
		if chunk != null and chunk.index == index and not chunk.is_queued_for_deletion():
			return chunk
	return null


## Global x range (start, end) of the columns [param chunk] draws.
func chunk_span(chunk: Node2D) -> Vector2:
	var width: float = float(_layer.tile_set.tile_size.x) * CHUNK_COLUMNS
	var start: float = to_global(Vector2((chunk as _Chunk).index * width, 0.0)).x
	return Vector2(start, start + width)


## Draws one tile of the layer onto [param canvas].
func _draw_cell(canvas: CanvasItem, cell: Vector2i) -> void:
	var source: TileSetAtlasSource = _layer.tile_set.get_source(_layer.get_cell_source_id(cell)) as TileSetAtlasSource
	if source == null:
		return
	var coords: Vector2i = _layer.get_cell_atlas_coords(cell)
	var data: TileData = source.get_tile_data(coords, _layer.get_cell_alternative_tile(cell))
	var texture: Texture2D = source.get_runtime_texture()
	var region: Rect2 = Rect2(source.get_runtime_tile_texture_region(coords, 0))
	var size: Vector2 = region.size
	var rect := Rect2(_layer.map_to_local(cell) - size * 0.5 - Vector2(data.texture_origin), size)
	var texture_size: Vector2 = texture.get_size()
	var u0: float = region.position.x / texture_size.x
	var u1: float = region.end.x / texture_size.x
	var v0: float = region.position.y / texture_size.y
	var v1: float = region.end.y / texture_size.y
	if data.flip_h:
		var u: float = u0
		u0 = u1
		u1 = u
	if data.flip_v:
		var v: float = v0
		v0 = v1
		v1 = v
	# Split at column lines, so each piece bends linearly.
	var tile_width: float = float(_layer.tile_set.tile_size.x)
	var xs: Array[float] = [rect.position.x]
	var line: float = (floorf(rect.position.x / tile_width) + 1.0) * tile_width
	while line < rect.end.x - 0.001:
		xs.append(line)
		line += tile_width
	xs.append(rect.end.x)
	for i: int in xs.size() - 1:
		var xa: float = xs[i]
		var xb: float = xs[i + 1]
		var la: float = _lift.call(xa)
		var lb: float = _lift.call(xb)
		var ua: float = lerpf(u0, u1, (xa - rect.position.x) / rect.size.x)
		var ub: float = lerpf(u0, u1, (xb - rect.position.x) / rect.size.x)
		var colors := PackedColorArray([data.modulate, data.modulate, data.modulate, data.modulate])
		if shade.is_valid():
			colors = PackedColorArray([
				_shaded(data.modulate, xa, rect.position.y), _shaded(data.modulate, xb, rect.position.y),
				_shaded(data.modulate, xb, rect.end.y), _shaded(data.modulate, xa, rect.end.y)])
		canvas.draw_primitive(PackedVector2Array([
				Vector2(xa, rect.position.y - la), Vector2(xb, rect.position.y - lb),
				Vector2(xb, rect.end.y - lb), Vector2(xa, rect.end.y - la)]),
			colors,
			PackedVector2Array([Vector2(ua, v0), Vector2(ub, v0), Vector2(ub, v1), Vector2(ua, v1)]),
			texture)


func _shaded(color: Color, x: float, y: float) -> Color:
	var light: float = shade.call(x, y)
	return Color(color.r * light, color.g * light, color.b * light, color.a)


class _Chunk:
	extends Node2D
	var owner_tiles: WarpedTiles
	var cells: Array = []
	var index: int = 0

	func _draw() -> void:
		for cell: Vector2i in cells:
			owner_tiles._draw_cell(self, cell)
