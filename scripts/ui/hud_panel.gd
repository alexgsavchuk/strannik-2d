class_name HudPanel
extends TextureRect
## A HUD window: a painted panel with a title in its top band and an optional close
## button. Dragging it (by its title band, or anywhere if [member drag_whole]) asks the
## [GameHud] for a spot; the HUD keeps panels on screen and apart.
##
## Layout values (title band, offsets, font sizes) are in the texture's own pixels;
## [method setup] scales them, so text is drawn at its final size and stays crisp.

signal drag_requested(panel: HudPanel, wanted: Vector2)
signal close_requested(panel: HudPanel)
## A mouse button went down on the panel itself (not on a slot or button in it).
signal background_pressed
## [method close] was called and it stays on screen for close_delay s before hiding.
signal closing_started

@export var title: String = ""
## Whether it has an X button and closes with Esc. The character frame doesn't.
@export var closable: bool = true
## Input action that opens and closes it (empty: none).
@export var toggle_action: StringName = &""
## Whether it starts open.
@export var start_open: bool = false
## Where it first appears: a screen corner as 0/1 per axis (0, 1 = bottom-left), and the
## gap (screen px) from that corner's edges.
@export var home_corner: Vector2 = Vector2.ZERO
@export var home_margin: Vector2 = Vector2.ZERO
## Drag by the whole panel (its opaque pixels) instead of the title band.
@export var drag_whole: bool = false
## Always at its home spot (home_corner): it can't be dragged, and goes back there when the
## screen's size or shape changes (the quick bar, the minimap).
@export var fixed: bool = false

@export_group("Title band")
## Height (texture px) of the dark band at the top that holds the title and X.
@export var title_band: float = 33.0
@export var title_indent: float = 8.0
@export var title_font_size: int = 13
@export var text_color: Color = Color(0.92, 0.89, 0.82)
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.85)
@export var close_texture: Texture2D
## Gap (texture px) between the X and the panel's right edge.
@export var close_margin: float = 5.0

## Seconds it stays on screen after [method close] (taking no input) so it can be
## animated out (by whoever listens to closing_started). 0: it hides at once.
var close_delay: float = 0.0
var ui_scale: float = 1.0
## Whether it has been placed yet (it opens at its home corner the first time).
var placed: bool = false

var _title_label: Label
var _close: TextureButton
var _dragging: bool = false
var _grab: Vector2 = Vector2.ZERO
var _alpha: Image
var _closing: bool = false
var _close_token: int = 0
## Mouse filters of it and its controls, kept while closing (they ignore the mouse then).
var _filters: Dictionary = {}


## Builds the title and X at [param scale_factor] (screen px per texture px).
func setup(scale_factor: float) -> void:
	ui_scale = scale_factor
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	if texture != null:
		custom_minimum_size = texture.get_size() * ui_scale
		size = custom_minimum_size
		_alpha = texture.get_image()
	if not title.is_empty():
		_title_label = make_label(title, title_font_size)
		_title_label.position = px(Vector2(title_indent, 0.0))
		_title_label.size = px(Vector2(texture.get_width() - title_indent * 2.0 - 28.0, title_band))
		_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_title_label.clip_text = true
		add_child(_title_label)
	if closable and close_texture != null:
		_close = TextureButton.new()
		_close.texture_normal = close_texture
		_close.ignore_texture_size = true
		_close.stretch_mode = TextureButton.STRETCH_SCALE
		_close.size = close_texture.get_size() * ui_scale
		_close.position = px(Vector2(texture.get_width() - close_margin - close_texture.get_width(),
			(title_band - close_texture.get_height()) * 0.5))
		_close.tooltip_text = "Close"
		_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_close.pressed.connect(func() -> void: close_requested.emit(self))
		_close.mouse_entered.connect(func() -> void: _close.self_modulate = Color(1.25, 1.25, 1.25))
		_close.mouse_exited.connect(func() -> void: _close.self_modulate = Color.WHITE)
		add_child(_close)
	_build()


## For subclasses: adds their own parts (called at the end of [method setup]).
func _build() -> void:
	pass


func set_title(text: String) -> void:
	title = text
	if _title_label != null:
		_title_label.text = text


## Texture px to screen px.
func px(v: Vector2) -> Vector2:
	return v * ui_scale


func screen_rect() -> Rect2:
	return Rect2(position, size)


## A label in the panels' style: [param font_size] in texture px.
func make_label(text: String, font_size: int, bold: bool = false, color: Color = text_color) -> Label:
	return HudPanel.styled_label(text, roundi(font_size * ui_scale), bold, color, shadow_color, ui_scale)


## A label in the HUD's style, at [param font_size] screen px.
static func styled_label(text: String, font_size: int, bold: bool, color: Color,
		shadow: Color, scale_factor: float) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bold:
		label.add_theme_font_override(&"font", bold_font())
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_shadow_color", shadow)
	label.add_theme_constant_override(&"shadow_offset_x", maxi(roundi(scale_factor), 1))
	label.add_theme_constant_override(&"shadow_offset_y", maxi(roundi(scale_factor), 1))
	return label


static var _bold_font: FontVariation


## The default font, emboldened (for item names).
static func bold_font() -> FontVariation:
	if _bold_font == null:
		_bold_font = FontVariation.new()
		_bold_font.base_font = ThemeDB.fallback_font
		_bold_font.variation_embolden = 0.7
	return _bold_font


## Shown and not closing.
func is_open() -> bool:
	return visible and not _closing


## Shows it (calling off a closing in progress).
func open() -> void:
	_end_closing()
	visible = true


## Hides it, at once or after close_delay (see closing_started).
func close() -> void:
	if not visible or _closing:
		return
	if close_delay <= 0.0 or not is_inside_tree():
		visible = false
		return
	_closing = true
	_close_token += 1
	var token: int = _close_token
	_filters.clear()
	_ignore_mouse(self)
	closing_started.emit()
	get_tree().create_timer(close_delay).timeout.connect(func() -> void:
		if _closing and token == _close_token:
			_end_closing()
			visible = false)


func _ignore_mouse(node: Node) -> void:
	var control := node as Control
	if control != null:
		_filters[control] = control.mouse_filter
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)


func _end_closing() -> void:
	if not _closing:
		return
	_closing = false
	for control: Variant in _filters:
		if is_instance_valid(control):
			(control as Control).mouse_filter = _filters[control]
	_filters.clear()


## Clicks on see-through pixels (e.g. around the round character frame) pass to the world.
func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	if _alpha == null:
		return true
	var p := Vector2i((point / ui_scale).floor())
	p = p.clamp(Vector2i.ZERO, _alpha.get_size() - Vector2i.ONE)
	return _alpha.get_pixelv(p).a > 0.1


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		background_pressed.emit()
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and not fixed and (drag_whole or button.position.y < px(Vector2(0.0, title_band)).y):
			_dragging = true
			_grab = button.global_position - position
		elif not button.pressed:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		drag_requested.emit(self, (event as InputEventMouseMotion).global_position - _grab)
		accept_event()
	elif event is InputEventMouseButton:
		accept_event()  # other buttons on a panel don't reach the game either


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_dragging = false
