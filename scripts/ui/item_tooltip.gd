class_name ItemTooltip
extends PanelContainer
## An item's details beside the cursor: name, rarity, type, material, description, stats
## (damage, health restored) and worth in gold. Built once by the [GameHud] and refilled for each item. It can also show
## a plain title and a dimmer line under it ([method show_text]: the time of day), or an
## eaten item's effect ([method show_effect]: name, description, heal over time, time left).

## Rarity line colors, by [enum ItemDefinition.Rarity].
const RARITY_COLORS: Array[Color] = [Color(0.86, 0.85, 0.82), Color(0.35, 0.85, 0.3), Color(0.35, 0.6, 1.0),
	Color(0.56, 0.55, 0.53)]
const NAME_COLOR := Color(0.96, 0.95, 0.92)
const DIM_COLOR := Color(0.6, 0.59, 0.56)
const TEXT_COLOR := Color(0.85, 0.84, 0.8)
## Stat lines: damage warm, health restored green.
const DAMAGE_COLOR := Color(0.95, 0.78, 0.5)
const HEAL_COLOR := Color(0.55, 0.9, 0.5)
const SHADOW := Color(0.0, 0.0, 0.0, 0.8)

## Width of the text (texture px); the description wraps to it.
@export var text_width: float = 132.0
@export var gold_icon: Texture2D

var _scale: float = 1.0
var _name: Label
var _rarity: Label
var _type: Label
var _material: Label
var _description: Label
var _stats: Label
var _stats_gap: Control
var _remaining: Label
var _gaps: Array[Control] = []  # under the name lines, and under the description
var _worth: Label
var _each: Label
var _count: int = 0
var _item: ItemDefinition
## Parts shown only for items (hidden for plain text).
var _item_parts: Array[Control] = []
var _text_key: String = ""


func setup(scale_factor: float) -> void:
	_scale = scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.9)  # near black, a touch see-through
	style.border_color = Color(0.32, 0.32, 0.31, 0.95)
	style.set_border_width_all(maxi(roundi(_scale), 1))
	style.set_corner_radius_all(roundi(3.0 * _scale))
	style.set_content_margin_all(8.0 * _scale)
	add_theme_stylebox_override(&"panel", style)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 0)
	add_child(rows)
	_name = _label(13, true, NAME_COLOR)
	_rarity = _label(11, false, RARITY_COLORS[0])
	_type = _label(11, false, DIM_COLOR)
	_material = _label(11, false, DIM_COLOR)
	_description = _label(11, false, TEXT_COLOR)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.x = text_width * _scale
	for label: Label in [_name, _rarity, _type, _material]:
		rows.add_child(label)
	_gaps.assign([_gap(), _gap()])
	rows.add_child(_gaps[0])
	rows.add_child(_description)
	rows.add_child(_gaps[1])
	_stats = _label(11, false, DAMAGE_COLOR)
	rows.add_child(_stats)
	_remaining = _label(11, false, DIM_COLOR)
	rows.add_child(_remaining)
	_stats_gap = _gap()
	rows.add_child(_stats_gap)
	var worth := HBoxContainer.new()
	worth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	worth.add_theme_constant_override(&"separation", roundi(4.0 * _scale))
	var icon := TextureRect.new()
	icon.texture = gold_icon
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if gold_icon != null:
		icon.custom_minimum_size = gold_icon.get_size() * _scale * 0.8
	worth.add_child(icon)
	_worth = _label(12, false, TEXT_COLOR)
	_worth.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	worth.add_child(_worth)
	_each = _label(11, false, DIM_COLOR)
	_each.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	worth.add_child(_each)
	rows.add_child(worth)
	_item_parts.assign(rows.get_children().filter(func(c: Node) -> bool: return c != _name and c != _rarity))


## Fills it for [param count] of [param item] and shows it. The worth is the stack's,
## with one item's after it in parentheses.
func show_item(item: ItemDefinition, count: int = 1) -> void:
	if item != _item or count != _count:
		_item = item
		_count = count
		_name.text = item.display_name
		_rarity.text = item.get_rarity_name()
		_rarity.add_theme_color_override(&"font_color", RARITY_COLORS[item.rarity])
		_type.text = item.get_type_line()
		_material.text = item.get_material_name()
		_material.visible = item.material != ItemDefinition.ItemMaterial.NONE
		_description.text = item.description
		_stats.text = "
".join(item.get_stat_lines())
		_stats.add_theme_color_override(&"font_color",
			HEAL_COLOR if item.heal_amount > 0 or item.heals_over_time() else DAMAGE_COLOR)
		_worth.text = str(item.worth * count)
		_each.text = "(%d each)" % item.worth
		_each.visible = count > 1
		_text_key = ""
		_rarity.visible = true
		for part: Control in _item_parts:
			if part == _remaining:
				part.visible = false
			elif part == _material:
				part.visible = item.material != ItemDefinition.ItemMaterial.NONE
			elif part == _stats or part == _stats_gap:
				part.visible = not _stats.text.is_empty()
			else:
				part.visible = true
		reset_size()
	visible = true


## Shows [param title] (like an item's name) with [param line] under it, smaller and dimmer.
func show_text(title: String, line: String) -> void:
	var key: String = title + "
" + line
	if key != _text_key:
		_text_key = key
		_item = null
		_count = 0
		_name.text = title
		_rarity.text = line
		_rarity.add_theme_color_override(&"font_color", DIM_COLOR)
		_rarity.visible = true
		for part: Control in _item_parts:
			part.visible = false
		reset_size()
	visible = true


## An eaten [param item]'s effect: its name, description, heal over time, and
## [param remaining] ("9 min 30 sec remaining") under it.
func show_effect(item: ItemDefinition, remaining: String) -> void:
	var key: String = "effect|%s|%s" % [item.resource_path, remaining]
	if key != _text_key:
		_text_key = key
		_item = null
		_count = 0
		_name.text = item.display_name
		_rarity.visible = false
		_description.text = item.description
		_stats.text = item.get_heal_over_time_line()
		_stats.add_theme_color_override(&"font_color", HEAL_COLOR)
		_remaining.text = remaining
		for part: Control in _item_parts:
			part.visible = part == _description or part == _stats or part == _remaining \
				or part in _gaps
		reset_size()
	visible = true


func hide_item() -> void:
	visible = false
	_item = null
	_text_key = ""


## Beside [param mouse], on the side where it fits, inside [param screen].
func place(mouse: Vector2, screen: Rect2) -> void:
	var gap: Vector2 = Vector2(18.0, 10.0) * _scale
	var spot := Vector2(mouse.x + gap.x, mouse.y + gap.y)
	if spot.x + size.x > screen.end.x:
		spot.x = mouse.x - gap.x - size.x
	spot.y = clampf(spot.y, screen.position.y, maxf(screen.end.y - size.y, screen.position.y))
	spot.x = clampf(spot.x, screen.position.x, maxf(screen.end.x - size.x, screen.position.x))
	position = spot


func _label(font_size: int, bold: bool, color: Color) -> Label:
	return HudPanel.styled_label("", roundi(font_size * _scale), bold, color, SHADOW, _scale)


func _gap() -> Control:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = 8.0 * _scale
	return gap
