class_name RigPainter
extends Node2D
## Draws a [HumanoidRig] as one canvas item: its body sprites, gear and held items (every
## [Sprite2D] under its Skeleton) and anything under the rig with a [code]paint(canvas)[/code]
## method (the swing trail), sorted by their z_index within the rig. The rig hides its
## Skeleton, so the sprites themselves never draw.
##
## Why: with each limb drawn at its own z_index, two characters at the same depth sort
## their limbs together, so limbs of one showed between limbs of the other. Drawn by a
## painter, a character takes a single place in the draw order, like any one sprite.
## (A DepthFade ghost is a second painter of the same rig.)
##
## Overlays (sprites with the [constant OVERLAY_META] meta, e.g. a severed neck's blood)
## must not show past the body's outline. The painter skips them and clips its children to
## what it draws (clip_children); a child overlay painter (made when the first overlay
## appears, using the painter's material) draws the overlays and, over them, every part
## with a higher z than the lowest overlay (an arm in front of the neck still covers it).

## z_index (relative to the rig) a rig's own painter draws at: in the middle of the old
## limb range (10..165), so things placed relative to it (dust 5 behind / 175 in front,
## coins 5) stay behind or in front as before.
const RIG_Z: int = 100
## Meta on a Sprite2D under the Skeleton that marks it as an overlay (see above).
const OVERLAY_META: StringName = &"rig_overlay"

## Set on the child that draws the overlays.
var overlay_mode: bool = false

var _rig: Node2D
var _skeleton: Node
var _parts: Array = []  # CanvasItems (untyped: some may be freed between collects)
var _dirty: bool = true
var _min_overlay_z: int = 0
var _has_overlays: bool = false
var _overlay_painter: RigPainter


## Paints [param rig] from now on.
func setup(rig: Node2D) -> void:
	_rig = rig
	_skeleton = rig.get_node_or_null(^"Skeleton")
	_dirty = true


func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_tree_changed):
		get_tree().node_added.connect(_on_tree_changed)
		get_tree().node_removed.connect(_on_tree_changed)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_tree_changed)
	get_tree().node_removed.disconnect(_on_tree_changed)


func _on_tree_changed(node: Node) -> void:
	if is_instance_valid(_rig) and _rig.is_ancestor_of(node):
		_dirty = true


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_rig):
		return
	if _dirty:
		_collect()
	var order: Array = []  # [z, index, part]
	for i: int in _parts.size():
		var entry: Variant = _parts[i]
		if not is_instance_valid(entry):
			continue
		var part: CanvasItem = entry
		if part.is_queued_for_deletion() or not _shown(part):
			continue
		var z: int = _z_in_rig(part)
		var overlay: bool = part.has_meta(OVERLAY_META)
		if overlay_mode:
			if not overlay and z <= _min_overlay_z:
				continue
		elif overlay:
			continue
		order.append([z, i, part])
	order.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var to_local: Transform2D = global_transform.affine_inverse()
	for item: Array in order:
		var part: CanvasItem = item[2]
		draw_set_transform_matrix(to_local * part.get_global_transform())
		if part is Sprite2D:
			_draw_sprite(part)
		else:
			part.call(&"paint", self)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Sprites under the Skeleton (tree order = tie order), and paintable nodes under the rig.
func _collect() -> void:
	_dirty = false
	_parts.clear()
	if _skeleton != null:
		for node: Node in _skeleton.find_children("*", "Sprite2D", true, false):
			_parts.append(node)
	for node: Node in _rig.find_children("*", "CanvasItem", true, false):
		if node.has_method(&"paint") and node != self:
			_parts.append(node)
	_has_overlays = false
	_min_overlay_z = 0
	for entry: Variant in _parts:
		if is_instance_valid(entry) and (entry as Node).has_meta(OVERLAY_META):
			var z: int = _z_in_rig(entry as CanvasItem)
			_min_overlay_z = z if not _has_overlays else mini(_min_overlay_z, z)
			_has_overlays = true
	if _has_overlays and not overlay_mode and _overlay_painter == null:
		_overlay_painter = RigPainter.new()
		_overlay_painter.name = "Overlays"
		_overlay_painter.overlay_mode = true
		# The same shader and uniforms (blood, flash, fade) as the body.
		_overlay_painter.use_parent_material = true
		clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		add_child.call_deferred(_overlay_painter)
		_overlay_painter.setup(_rig)


## Visible, counting its parents up to the rig (but not the hidden Skeleton).
func _shown(part: CanvasItem) -> bool:
	var node: Node = part
	while node != null and node != _rig:
		if node != _skeleton and node is CanvasItem and not (node as CanvasItem).visible:
			return false
		node = node.get_parent()
	return true


## Its z_index within the rig (relative z_indexes add up through its parents).
func _z_in_rig(part: CanvasItem) -> int:
	var z: int = 0
	var node: Node = part
	while node != null and node != _rig and node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z


func _draw_sprite(sprite: Sprite2D) -> void:
	var texture: Texture2D = sprite.texture
	if texture == null:
		return
	var source := Rect2(Vector2.ZERO, texture.get_size())
	if sprite.region_enabled:
		source = sprite.region_rect
	var size: Vector2 = source.size
	var rect := Rect2(sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO), size)
	if sprite.flip_h:
		rect.position.x += size.x
		rect.size.x = -size.x
	if sprite.flip_v:
		rect.position.y += size.y
		rect.size.y = -size.y
	var color: Color = sprite.self_modulate
	var node: Node = sprite
	while node != null and node != _rig and node is CanvasItem:
		color *= (node as CanvasItem).modulate
		node = node.get_parent()
	draw_texture_rect_region(texture, rect, source, color)
