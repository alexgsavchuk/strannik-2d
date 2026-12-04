class_name LootPanel
extends HudPanel
## Shows what can be taken from something being looted (a corpse, a chest, a bush...):
## titled "Loot: <name>", one row per stack (icon, name, type), and a "Loot All" button
## (text painted on its sprite) in its bottom band. Rows are [ItemSlot]s; the HUD's
## [ItemHand] handles taking from them.
## Closes itself when the looter walks too far from the source.

signal take_all_requested
## A row was made (the HUD wires its mouse events).
signal slot_added(slot: ItemSlot)

@export var button_texture: Texture2D
@export var button_hover_texture: Texture2D
## Center (texture px) of the "Loot All" button.
@export var button_center: Vector2 = Vector2(129.0, 263.0)
## The list area (texture px): inside the painted inset, with a little padding.
@export var list_rect: Rect2 = Rect2(8.0, 40.0, 242.0, 200.0)
## The panel closes when the looter is farther than this (world px) from the source.
@export var close_distance: float = 420.0

var _source: Node2D
var _looter: Node2D
var _contents: Inventory
var _rows: VBoxContainer
var _empty: Label
## Whether the shown contents had anything (an emptied panel closes itself; one that was
## empty from the start stays open, saying so).
var had_items: bool = false


func _build() -> void:
	var button := TextureButton.new()
	button.texture_normal = button_texture
	button.texture_hover = button_hover_texture
	button.texture_pressed = button_hover_texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	if button_texture != null:
		button.size = button_texture.get_size() * ui_scale
	button.position = px(button_center) - button.size * 0.5
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void: take_all_requested.emit())
	add_child(button)
	var scroll := ScrollContainer.new()
	scroll.position = px(list_rect.position)
	scroll.size = px(list_rect.size)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_empty = make_label("Nothing here.", 12, false, Color(0.62, 0.6, 0.56))
	_empty.position = px(list_rect.position + Vector2(6.0, 6.0))
	add_child(_empty)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", roundi(2.0 * ui_scale))
	scroll.add_child(_rows)


## Shows [param contents] of [param source], called [param source_name]; [param looter]
## is who must stay near it.
func show_source(source_name: String, source: Node2D, looter: Node2D, contents: Inventory) -> void:
	if _contents != null and _contents.changed.is_connected(_refresh):
		_contents.changed.disconnect(_refresh)
	_source = source
	_looter = looter
	_contents = contents
	_contents.changed.connect(_refresh)
	set_title("Loot: %s" % source_name)
	had_items = not contents.is_empty()
	_refresh()


func get_source() -> Node2D:
	return _source


func get_contents() -> Inventory:
	return _contents


func _refresh() -> void:
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_empty.visible = _contents == null or _contents.is_empty()
	if _contents == null:
		return
	had_items = had_items or not _contents.is_empty()
	for i: int in _contents.capacity():
		var stack: ItemStack = _contents.get_stack(i)
		if stack == null:
			continue
		var row := ItemSlot.new()
		row.setup(self, ItemSlot.Kind.LOOT, true, list_rect.size.x)
		row.index = i
		row.set_stack(stack)
		_rows.add_child(row)
		slot_added.emit(row)


func _process(_delta: float) -> void:
	if not visible or _looter == null:
		return
	if not is_instance_valid(_source) or not is_instance_valid(_looter) \
			or _looter.global_position.distance_to(_source.global_position) > close_distance:
		close_requested.emit(self)
