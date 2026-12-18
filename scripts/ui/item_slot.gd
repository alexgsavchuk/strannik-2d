class_name ItemSlot
extends Control
## One item on the HUD. As a slot (backpack, equipment) it is the item's 40 × 40 icon
## with the stack count in its top-left corner; empty, it draws nothing, so the panel's
## painted slot shows. As a row (the loot list) it is the icon followed by the item's
## name and type line. Mouse presses and hovering go to the [GameHud] (see [ItemHand]).

enum Kind { BACKPACK, EQUIPMENT, LOOT, QUICK }

signal hover_changed(slot: ItemSlot, inside: bool)
signal pressed(slot: ItemSlot, event: InputEventMouseButton)

## Icon size (texture px).
const ICON: float = 40.0

## Whether an item is on the cursor (all slots then show the grabbing hand).
static var holding: bool = false
## The item on the cursor, and the slot under it ([ItemHand] sets both). That slot, if
## empty and able to take the item, is darkened to show where it would be dropped.
static var held_item: ItemDefinition
static var drop_target: ItemSlot
## Darkening of an empty slot the held item would be dropped into.
const DROP_SHADE := Color(0.0, 0.0, 0.0, 0.3)
## How much of an item's cooldown is left (Callable(item: ItemDefinition) -> float, 1 just
## used .. 0 ready; set by the HUD). A slot showing an item on cooldown is covered by
## COOLDOWN_SHADE from that share of the way down to its bottom: the cover's top edge
## sweeps from the top of the icon to the bottom as the cooldown runs out.
static var cooldown_of: Callable
const COOLDOWN_SHADE := Color(0.82, 0.8, 0.76, 0.38)

var kind: Kind = Kind.BACKPACK
var stack: ItemStack
## Its place in the inventory or list it shows.
var index: int = -1
## Equipment slot it shows (equipment panel only).
var equip_slot: StringName = &""
## Lit (a warm frame): its item is in hand (quick belt).
var active: bool = false:
	set(value):
		if value != active:
			active = value
			queue_redraw()
## The frame drawn around an active slot.
const ACTIVE_COLOR := Color(1.0, 0.82, 0.45, 0.9)

var _scale: float = 1.0
var _row: bool = false
var _hovered: bool = false
var _count: Label
## Small text in the bottom-right corner (a gun's ammo on the quick belt; see set_note).
var _note: Label
var _name: Label
var _type: Label
var _cooldown: float = 0.0


## [param panel] supplies the text style; [param row] makes it a loot-list row
## [param row_width] texture px wide.
func setup(panel: HudPanel, slot_kind: Kind, row: bool = false, row_width: float = 0.0) -> void:
	_scale = panel.ui_scale
	kind = slot_kind
	_row = row
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(row_width if row else ICON, ICON + (2.0 if row else 0.0)) * _scale
	size = custom_minimum_size
	_count = panel.make_label("", 10, true)
	_count.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_count.add_theme_constant_override(&"outline_size", maxi(roundi(3.0 * _scale), 1))
	_count.position = Vector2(3.0, 0.0) * _scale + (Vector2(0.0, 1.0) * _scale if row else Vector2.ZERO)
	add_child(_count)
	_note = panel.make_label("", 8, true)
	_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_note.add_theme_constant_override(&"outline_size", maxi(roundi(3.0 * _scale), 1))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_note.position = Vector2.ZERO
	_note.size = Vector2(ICON - 3.0, ICON) * _scale
	add_child(_note)
	if row:
		_name = panel.make_label("", 12, true)
		_name.position = Vector2(ICON + 8.0, 4.0) * _scale
		_type = panel.make_label("", 11, false, Color(0.62, 0.6, 0.56))
		_type.position = Vector2(ICON + 8.0, 21.0) * _scale
		add_child(_name)
		add_child(_type)
	mouse_entered.connect(_on_mouse(true))
	mouse_exited.connect(_on_mouse(false))
	update_cursor()


func set_stack(value: ItemStack) -> void:
	stack = value
	var item: ItemDefinition = stack.item if stack != null else null
	_count.text = str(stack.count) if stack != null and stack.count > 1 else ""
	if _row:
		_name.text = item.display_name if item != null else ""
		_type.text = item.get_type_line() if item != null else ""
	update_cursor()
	queue_redraw()


## Small text in the bottom-right corner, in [param color] (empty: none).
func set_note(text: String, color: Color = Color(0.92, 0.89, 0.82)) -> void:
	_note.text = text
	_note.add_theme_color_override(&"font_color", color)


## Pointing hand over an item, grabbing hand while one is held.
func update_cursor() -> void:
	if holding:
		mouse_default_cursor_shape = Control.CURSOR_DRAG
	else:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if stack != null else Control.CURSOR_ARROW


func _draw() -> void:
	if _row and _hovered:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.07))
	if drop_target == self and stack == null and _takes(held_item):
		draw_rect(Rect2(Vector2.ZERO, Vector2(ICON, ICON) * _scale), DROP_SHADE)
	if stack == null or stack.item.icon == null:
		return
	var offset := Vector2(0.0, 1.0) * _scale if _row else Vector2.ZERO
	draw_texture_rect(stack.item.icon, Rect2(offset, Vector2(ICON, ICON) * _scale), false,
		Color(1.12, 1.12, 1.12) if _hovered and not holding else Color.WHITE)
	if _cooldown > 0.0:
		var inset: float = 2.0 * _scale
		var full := Rect2(offset, Vector2(ICON, ICON) * _scale).grow(-inset)
		var top: float = full.position.y + full.size.y * (1.0 - _cooldown)
		draw_rect(Rect2(full.position.x, top, full.size.x, full.end.y - top), COOLDOWN_SHADE)
	if active:
		draw_rect(Rect2(offset, Vector2(ICON, ICON) * _scale).grow(-1.5 * _scale), ACTIVE_COLOR, false, 2.0 * _scale)


func _process(_delta: float) -> void:
	var share: float = 0.0
	if stack != null and stack.item != null and cooldown_of.is_valid():
		share = float(cooldown_of.call(stack.item))
	if share != _cooldown:
		_cooldown = share
		queue_redraw()


## Whether [param item] could be dropped here.
func _takes(item: ItemDefinition) -> bool:
	if item == null or kind == Kind.LOOT:
		return false
	if kind == Kind.QUICK:
		return PlayerInventory.fits_belt(item)
	return kind == Kind.BACKPACK or equip_slot in item.get_equip_slots()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.pressed:
			pressed.emit(self, button)  # releases are caught by the ItemHand
		accept_event()


func _on_mouse(inside: bool) -> Callable:
	return func() -> void:
		_hovered = inside
		queue_redraw()
		hover_changed.emit(self, inside)
