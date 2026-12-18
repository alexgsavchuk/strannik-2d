class_name CharacterFrame
extends HudPanel
## The always-shown frame in the top-left: the big circle with the health bar (red) and the
## XP bar (gold, as the level-up) running out of it in painted troughs. The character's name and health
## ("70 / 100 HP") sit above the health bar; the level and XP ("Level 2", "60 / 150 XP") under
## the XP bar.
##
## The bars move like the enemies' health bars: lost value first shows as a pale chip that
## drains down a moment later; gained value first shows as a pale stretch that the fill
## then grows into. The top small circle can show the level (show_level; hidden since
## 2026-12-06). The big circle and the two other small circles are placeholders for now.
## Under the level line, a row of small icons shows the food healing him over time, each
## with its time left ("9m"; see [method set_effects]); [GameHud] shows their tooltips.

## Center (texture px) and font size of the level number in the small circle.
@export var level_center: Vector2 = Vector2(30.0, 29.0)
@export var level_font_size: int = 20
## Show the level number in the small circle (and its "Level N" tooltip).
@export var show_level: bool = false

@export_group("Bars")
@export var health_fill: Texture2D = preload("res://assets/ui/hud/health_fill.png")
@export var xp_fill: Texture2D = preload("res://assets/ui/hud/xp_fill_gold.png")
## The inside of each painted trough (texture px): the fill is stretched over it.
@export var health_rect: Rect2 = Rect2(141.0, 60.0, 227.0, 14.0)
@export var xp_rect: Rect2 = Rect2(141.0, 88.0, 229.0, 8.0)
## The pale chip or stretch, drawn flat over the fill in the bar's light colour, with a
## near-white top edge this tall (texture px), like the enemies' health bars.
@export var health_ghost_color: Color = Color(1.0, 0.67, 0.63)
@export var xp_ghost_color: Color = Color(1.0, 0.9, 0.6)
@export var ghost_emboss: float = 2.0
@export_range(0.0, 1.0) var ghost_alpha: float = 0.95
## The change shows this long (s), then the bar moves at move_rate (share per s): about
## as many screen px per s as an enemy's bar (its 58 px drain at 1.2 a s; these are ~4× as long).
@export var move_delay: float = 0.35
@export var move_rate: float = 0.32

@export_group("Effects")
## The first effect icon's top-left (texture px), each icon's size, and the gap between.
@export var effects_origin: Vector2 = Vector2(141.0, 123.0)
@export var effect_size: float = 26.0
@export var effect_gap: float = 4.0
@export var effect_font_size: int = 9

@export_group("Text")
## Name above the health bar.
@export var character_name: String = "Strannik"
@export var name_font_size: int = 15
## The level line under the XP bar.
@export var level_line_font_size: int = 12
@export var numbers_font_size: int = 10
@export var numbers_color: Color = Color(0.85, 0.82, 0.76)
## Baselines are placed by these lines' tops (texture px): above the health trough, and
## under the XP trough.
@export var top_line_y: float = 31.0
@export var bottom_line_y: float = 103.0
## Gap (texture px) from the trough's ends to the text.
@export var text_inset: float = 4.0

var _level: Label
var _bars: Control
var _name_label: Label
var _health_label: Label
var _level_label: Label
var _xp_label: Label
var _health := BarState.new()
## The effect icons shown (TextureRect, each with its time Label as its child), in
## the order of the effects last given to set_effects.
var _effect_icons: Array[TextureRect] = []
var _xp := BarState.new()


## One bar's motion: what it shows (fill) and the pale chip or stretch (ghost) to its target.
class BarState:
	var target: float = 1.0
	var fill: float = 1.0
	var ghost: float = 1.0
	var since: float = INF

	func set_to(value: float, instant: bool) -> void:
		if instant:
			target = value
			fill = value
			ghost = value
			return
		if value < fill:
			ghost = maxf(ghost, fill)  # a loss: the chip from the new value to the old
			fill = value
		else:
			ghost = value  # a gain: the stretch the fill will grow into
		target = value
		since = 0.0

	## Moves on; returns whether anything changed.
	func step(delta: float, wait: float, rate: float) -> bool:
		if since == INF:
			return false
		since += delta
		if since < wait:
			return true
		var before := Vector2(fill, ghost)
		fill = move_toward(fill, target, rate * delta) if fill < target else fill
		ghost = move_toward(ghost, target, rate * delta) if ghost > target else ghost
		if fill >= target and ghost <= target:
			ghost = target
			since = INF
		return before != Vector2(fill, ghost) or since == INF


func _build() -> void:
	_level = make_label("1", level_font_size)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.size = px(Vector2(40.0, 40.0))
	_level.position = px(level_center) - _level.size * 0.5
	_level.visible = show_level
	add_child(_level)
	if show_level:
		tooltip_text = "Level 1"
	_bars = Control.new()
	_bars.name = "Bars"
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.size = size
	_bars.draw.connect(_draw_bars)
	add_child(_bars)
	_name_label = _text_line(character_name, name_font_size, true, top_line_y, health_rect, HORIZONTAL_ALIGNMENT_LEFT)
	_health_label = _text_line("", numbers_font_size, false, top_line_y + (name_font_size - numbers_font_size) * 0.75,
		health_rect, HORIZONTAL_ALIGNMENT_RIGHT)
	_level_label = _text_line("Level 1", level_line_font_size, true, bottom_line_y, xp_rect, HORIZONTAL_ALIGNMENT_LEFT)
	_xp_label = _text_line("", numbers_font_size, false, bottom_line_y + (level_line_font_size - numbers_font_size) * 0.5,
		xp_rect, HORIZONTAL_ALIGNMENT_RIGHT)


func _text_line(text: String, font_size: int, bold: bool, top: float, bar: Rect2,
		align: HorizontalAlignment) -> Label:
	var label := make_label(text, font_size, bold, text_color if bold else numbers_color)
	label.horizontal_alignment = align
	label.position = px(Vector2(bar.position.x + text_inset, top))
	label.size = px(Vector2(bar.size.x - text_inset * 2.0, font_size * 1.5))
	add_child(label)
	return label


func set_level(level: int) -> void:
	_level.text = str(level)
	_level_label.text = "Level %d" % level
	if show_level:
		tooltip_text = "Level %d" % level


## Health bar: [param current] of [param maximum].
func set_health(current: float, maximum: float, instant: bool = false) -> void:
	_health.set_to(clampf(current / maxf(maximum, 0.001), 0.0, 1.0), instant)
	_health_label.text = "%d / %d HP" % [ceili(current), roundi(maximum)]
	_bars.queue_redraw()


## XP bar: [param current] of the [param needed] for the next level. [param instant]
## jumps there (a level-up starts it over at once).
func set_xp(current: float, needed: float, instant: bool = false) -> void:
	_xp.set_to(clampf(current / maxf(needed, 0.001), 0.0, 1.0), instant)
	_xp_label.text = "%d / %d XP" % [roundi(current), roundi(needed)]
	_bars.queue_redraw()


## Shows an icon for each of [param effects] ([OverTimeEffects.Effect]) under the level
## line, with its time left.
func set_effects(effects: Array) -> void:
	while _effect_icons.size() < effects.size():
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.size = px(Vector2(effect_size, effect_size))
		icon.position = px(effects_origin + Vector2((effect_size + effect_gap) * _effect_icons.size(), 0.0))
		var time := make_label("", effect_font_size, true, Color(0.96, 0.95, 0.92))
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		time.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		time.size = icon.size + px(Vector2(1.0, 3.0))  # its corner a hair past the icon's
		icon.add_child(time)
		add_child(icon)
		_effect_icons.append(icon)
	for i: int in _effect_icons.size():
		var icon: TextureRect = _effect_icons[i]
		icon.visible = i < effects.size()
		if not icon.visible:
			continue
		var effect: OverTimeEffects.Effect = effects[i]
		icon.texture = effect.item.icon
		var time: Label = icon.get_child(0)
		var text: String = ItemDefinition.time_left_short(effect.left)
		if time.text != text:
			time.text = text


## Which shown effect icon is under [param point] (screen px): its index, or -1.
func effect_at(point: Vector2) -> int:
	if not is_visible_in_tree():
		return -1
	for i: int in _effect_icons.size():
		var icon: TextureRect = _effect_icons[i]
		if icon.visible and icon.get_global_rect().has_point(point):
			return i
	return -1


func _process(delta: float) -> void:
	var moved: bool = _health.step(delta, move_delay, move_rate)
	moved = _xp.step(delta, move_delay, move_rate) or moved
	if moved:
		_bars.queue_redraw()


func _draw_bars() -> void:
	_draw_bar(health_fill, health_rect, _health, health_ghost_color)
	_draw_bar(xp_fill, xp_rect, _xp, xp_ghost_color)


func _draw_bar(fill: Texture2D, rect: Rect2, bar: BarState, ghost_color: Color) -> void:
	var tex: Vector2 = fill.get_size()
	var high: float = maxf(bar.fill, bar.ghost)
	if high <= 0.0:
		return
	# The whole lit length (fill and ghost) as the painted fill, cut at its end...
	_bars.draw_texture_rect_region(fill, Rect2(px(rect.position), px(Vector2(rect.size.x * high, rect.size.y))),
		Rect2(Vector2.ZERO, Vector2(tex.x * high, tex.y)))
	# ...with the ghost part in the bar's light colour and a near-white top edge.
	if bar.ghost > bar.fill:
		var from: float = rect.size.x * bar.fill
		var width: float = rect.size.x * bar.ghost - from
		var color := Color(ghost_color, ghost_alpha)
		_bars.draw_rect(Rect2(px(rect.position + Vector2(from, 0.0)), px(Vector2(width, rect.size.y))), color)
		_bars.draw_rect(Rect2(px(rect.position + Vector2(from, 0.0)), px(Vector2(width, ghost_emboss))),
			Color(ghost_color.lightened(0.6), ghost_alpha))
