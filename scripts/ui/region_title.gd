class_name RegionTitle
extends Control
## The top middle of the screen: the name of the region the player is in, and under it,
## smaller, the larger area it belongs to. A new region fades the old names out and the
## new ones in, and announces itself large in the middle of the screen ("Entering
## Blackwood", fading in, holding, fading out). Other news is announced the same way, with
## a smaller line under it ([method announce]: a level-up). Takes no mouse input.

@export var name_font_size: int = 26
@export var area_font_size: int = 16
@export var text_color: Color = Color(0.92, 0.89, 0.82)
@export var outline_color: Color = Color(0.05, 0.03, 0.02, 0.85)
@export var outline_size: int = 5
## Gap (screen px) from the top of the screen, and between the two lines.
@export var top_margin: float = 40.0
@export var line_gap: float = 0.0
## Seconds to fade out, and then in, when the region changes.
@export var fade_time: float = 0.6

@export_group("Entering")
@export var banner_font_size: int = 46
@export var banner_color: Color = Color(0.97, 0.96, 0.93)
@export var banner_outline_size: int = 7
## The smaller line under an announcement.
@export var banner_sub_font_size: int = 22
## Colour of the line under an announcement: light gold, set off against the white.
@export var banner_sub_color: Color = Color(1.0, 0.86, 0.52)
## Height of its middle, as a share of the screen's (from the top).
@export_range(0.0, 1.0) var banner_height: float = 0.32
## Seconds: fading in, held, fading out.
@export var banner_times: Vector3 = Vector3(0.9, 2.6, 1.4)

var _name: Label
var _area: Label
var _shown: String = ""
var _tween: Tween
var _banner: Label
var _banner_tween: Tween
var _banner_sub: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	_name = _make_label(name_font_size, true)
	_area = _make_label(area_font_size, false)
	_area.modulate = Color(1.0, 1.0, 1.0, 0.8)
	_name.modulate.a = 0.0
	_area.modulate.a = 0.0
	_banner = _make_label(banner_font_size, false)
	_banner.add_theme_color_override(&"font_color", banner_color)
	_banner.add_theme_constant_override(&"outline_size", banner_outline_size)
	_banner.modulate.a = 0.0
	_banner_sub = _make_label(banner_sub_font_size, false)
	_banner_sub.add_theme_color_override(&"font_color", banner_sub_color)
	_banner_sub.add_theme_constant_override(&"outline_size", maxi(banner_outline_size - 2, 1))
	_banner_sub.modulate.a = 0.0
	get_viewport().size_changed.connect(_layout)
	_layout()


func _make_label(font_size: int, bold: bool) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if bold:
		label.add_theme_font_override(&"font", HudPanel.bold_font())
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", text_color)
	label.add_theme_color_override(&"font_outline_color", outline_color)
	label.add_theme_constant_override(&"outline_size", outline_size)
	add_child(label)
	return label


func _layout() -> void:
	var width: float = get_viewport().get_visible_rect().size.x
	position = Vector2(0.0, top_margin)
	size = Vector2(width, 0.0)
	_name.position = Vector2.ZERO
	_name.size = Vector2(width, name_font_size * 1.4)
	_area.position = Vector2(0.0, _name.size.y + line_gap)
	_area.size = Vector2(width, area_font_size * 1.4)
	var height: float = get_viewport().get_visible_rect().size.y
	_banner.size = Vector2(width, banner_font_size * 1.5)
	_banner.position = Vector2(0.0, height * banner_height - top_margin - _banner.size.y * 0.5)
	_banner_sub.size = Vector2(width, banner_sub_font_size * 1.5)
	_banner_sub.position = Vector2(0.0, _banner.position.y + _banner.size.y)


## Shows [param region] (its name and area), fading over from the last one; a new region
## is also announced in the middle of the screen ([param announce]).
func show_region(region: WorldRegion, announce: bool = true) -> void:
	var key: String = "" if region == null else region.name + "
" + region.area
	if key == _shown:
		return
	_shown = key
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	var shown: float = _name.modulate.a
	if shown > 0.0:
		_tween.tween_method(_set_title_alpha, shown, 0.0, fade_time * shown)
	_tween.tween_callback(func() -> void:
		_name.text = "" if region == null else region.name
		_area.text = "" if region == null else region.area)
	if region != null:
		_tween.tween_method(_set_title_alpha, 0.0, 1.0, fade_time)
	if region != null and announce:
		announce("Entering " + region.name)


## Hides the announcement at once (if one is showing).
func clear_banner() -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_set_banner_alpha(0.0)


func _set_title_alpha(alpha: float) -> void:
	_name.modulate.a = alpha
	_area.modulate.a = alpha * 0.8


## Shows [param text] large in the middle of the screen, with [param subtext] smaller under
## it (if any), fading in, holding and fading out. Replaces one still showing.
## [param subtext_color]: the subtext's colour, if not banner_sub_color (alpha 0: that).
func announce(text: String, subtext: String = "", subtext_color: Color = Color(0, 0, 0, 0)) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.text = text
	_banner_sub.text = subtext
	_banner_sub.add_theme_color_override(&"font_color", subtext_color if subtext_color.a > 0.0 else banner_sub_color)
	_banner_tween = create_tween()
	_banner_tween.tween_method(_set_banner_alpha, _banner.modulate.a, 1.0, banner_times.x).set_trans(Tween.TRANS_SINE)
	_banner_tween.tween_interval(banner_times.y)
	_banner_tween.tween_method(_set_banner_alpha, 1.0, 0.0, banner_times.z).set_trans(Tween.TRANS_SINE)


func _set_banner_alpha(alpha: float) -> void:
	_banner.modulate.a = alpha
	_banner_sub.modulate.a = alpha * 0.9
