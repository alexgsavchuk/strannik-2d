class_name NavPointer
extends Control
## In Nav, where the player's body lies: while it is off screen, a small arrow at the
## edge of the screen points to it, with white words beside it ("Return to your body",
## [member hint_text]) and how far it is after them ("42 m"), arrow and distance in Nav's
## faint subtitle blue ([member color]). While it is on screen, white words float over it ("Return to your body"), their dots appearing one
## after another as on a reload ([method label_at]). (NavRealm.)

## Px per meter, for the distance.
@export var pixels_per_meter: float = 100.0
## How far in from the screen's edges (px) the arrow sits.
@export var margin: float = 48.0
## The arrow's and the distance's colour: the light blue of Nav's subtitles (the level's
## nav_text_color).
@export var color: Color = Color(0.74, 0.83, 0.92, 0.9)
## The words' colour.
@export var hint_color: Color = Color(1.0, 1.0, 1.0, 0.92)
## The secondary grey: the colour the arrow, the distance and the struggle ring's second
## line (smaller, under its words) turn to as the dead hold on (see held_fade).
@export var ring_subtext_color: Color = Color(0.82, 0.82, 0.82, 0.85)
## 0 (free: the arrow, the distance and the ring's second line in [member color], light
## blue) .. 1 (held a while: all three in [member ring_subtext_color], grey). Set by NavRealm.
var held_fade: float = 0.0
## The gap (px) between the ring's top and the baseline of its lowest line of words.
@export var ring_text_gap: float = 26.0
## The arrow's length and width (px), and the text's size.
@export var arrow_size: Vector2 = Vector2(18.0, 16.0)
@export var font_size: int = 18

## The words' dots: how many, one every dot_time s, then none again (as GunReticle's
## "Reloading..."); their colour and outline.
@export var dots: int = 3
@export var dot_time: float = 0.3
@export var label_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var label_outline: Color = Color(0.0, 0.0, 0.0, 0.6)

var _target: Vector2 = Vector2.ZERO
var _label_point: Vector2 = Vector2.ZERO
var _label_text: String = ""
var _label_size: int = 20
var _clock: float = 0.0
var _distance: float = 0.0
var _body_rect: Rect2 = Rect2()
var _font: Font
var _ring_center: Vector2 = Vector2.ZERO
var _ring_radius: float = 0.0
var _ring_life: float = 1.0
var _ring_alpha: float = 0.0
var _ring_text: String = ""
var _ring_text_size: int = 15
var _ring_subtext: String = ""
var _ring_subtext_size: int = 12
var _ring_width: float = 3.0
var _ring_flash: float = 0.0  # 0..1: the arcs brighter (a press)
## The dash's cooldown ring (see cooldown_at).
var _cool_center: Vector2 = Vector2.ZERO
var _cool_radius: float = 0.0
var _cool_fill: float = 1.0
var _cool_alpha: float = 0.0
var _cool_width: float = 2.0
## The life ring's colours: its faint fill, the life left and the life lost.
@export var ring_fill: Color = Color(1.0, 1.0, 1.0, 0.02)
@export var ring_life_color: Color = Color(1.0, 1.0, 1.0, 0.32)
@export var ring_lost_color: Color = Color(1.0, 1.0, 1.0, 0.08)
## The words beside the arrow, before the distance (white; NavRealm sets them).
var hint_text: String = "Return to your body"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


## Points at [param screen_point] (the body, in screen px), [param distance] px away.
## [param body_rect]: the body's bounds on screen (px); if any of it is on screen, no
## arrow (an empty rect: only the point counts).
func point_at(screen_point: Vector2, distance: float, body_rect: Rect2 = Rect2()) -> void:
	_target = screen_point
	_distance = distance
	_body_rect = body_rect
	queue_redraw()


## The words over the body: [param text] centred at [param screen_point] (screen px), at
## [param font_size] px. Shown while the body is on screen.
func label_at(screen_point: Vector2, text: String, font_size_px: int) -> void:
	_label_point = screen_point
	_label_text = text
	_label_size = maxi(font_size_px, 8)


## The life ring: a faint circle around [param center] (screen px), [param radius] px,
## its bright arc the [param life] left (0..1, clockwise from the top), [param text] above
## it, all at [param alpha] (0 hides it). Set every frame.
func ring_at(center: Vector2, radius: float, life: float, alpha: float, text: String, text_size: int,
		width: float, flash: float = 0.0, subtext: String = "", subtext_size: int = 12) -> void:
	_ring_flash = flash
	_ring_subtext = subtext
	_ring_subtext_size = maxi(subtext_size, 8)
	_ring_center = center
	_ring_radius = radius
	_ring_life = clampf(life, 0.0, 1.0)
	_ring_alpha = alpha
	_ring_text = text
	_ring_text_size = maxi(text_size, 8)
	_ring_width = width
	queue_redraw()


## The dash's cooldown ring: a small faint circle around [param center] (screen px),
## [param radius] px, its bright arc the share [param fill] (0..1) recharged, at
## [param alpha] (0 hides it). Drawn as the life ring is, without words. Set every frame.
func cooldown_at(center: Vector2, radius: float, fill: float, alpha: float, width: float) -> void:
	_cool_center = center
	_cool_radius = radius
	_cool_fill = clampf(fill, 0.0, 1.0)
	_cool_alpha = alpha
	_cool_width = width
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta


func _draw() -> void:
	var view := Rect2(Vector2.ZERO, get_viewport_rect().size)  # (its own size isn't laid out on the layer)
	if view.size.x <= margin * 2.0 + 40.0 or view.size.y <= margin * 2.0 + 40.0:
		return  # not laid out yet
	_draw_cooldown()
	_draw_ring()
	var shown: bool = view.intersects(_body_rect) if _body_rect.has_area() else view.grow(-20.0).has_point(_target)
	if shown:
		_draw_label()  # even partly on screen: the words over it instead of the arrow
		return
	var center: Vector2 = view.get_center()
	var direction: Vector2 = (_target - center).normalized()
	# Where the line from the middle to the body leaves the inner rect.
	var half: Vector2 = view.size * 0.5 - Vector2.ONE * margin
	var scale_to_edge: float = minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
	var at: Vector2 = center + direction * scale_to_edge
	var side: Vector2 = Vector2(-direction.y, direction.x)
	var tip: Vector2 = at + direction * arrow_size.x * 0.6
	var back: Vector2 = at - direction * arrow_size.x * 0.4
	var arrow := PackedVector2Array([tip, back + side * arrow_size.y * 0.5, back - side * arrow_size.y * 0.5])
	var tint: Color = _held_color()
	draw_colored_polygon(arrow, tint)
	# "Return to your body  42 m", beside the arrow toward the middle of the screen.
	var words: String = hint_text + "  " if not hint_text.is_empty() else ""
	var meters: String = "(%d m)" % roundi(_distance / maxf(pixels_per_meter, 1.0))
	var words_width: float = _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width: float = words_width + _font.get_string_size(meters, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var label_center: Vector2 = at - direction * (arrow_size.x + width * 0.5 * absf(direction.x) + 14.0)
	if absf(direction.x) > absf(direction.y):
		label_center.y = at.y  # at a side: level with the arrow
	var label_at: Vector2 = label_center - Vector2(width * 0.5, -font_size * 0.35)
	label_at.x = clampf(label_at.x, 10.0, view.size.x - width - 10.0)
	label_at.y = clampf(label_at.y, font_size + 6.0, view.size.y - 10.0)
	label_at = label_at.round()
	var shadow := Color(0, 0, 0, 0.45)
	if not words.is_empty():
		draw_string_outline(_font, label_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, shadow)
		draw_string(_font, label_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, hint_color)
	var meters_at := label_at + Vector2(words_width, 0.0)
	draw_string_outline(_font, meters_at, meters, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, shadow)
	draw_string(_font, meters_at, meters, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


## The light blue turning grey as the dead hold on (see [member held_fade]).
func _held_color() -> Color:
	return color.lerp(ring_subtext_color, clampf(held_fade, 0.0, 1.0))


## The life ring and its words (see [method ring_at]).
func _draw_ring() -> void:
	if _ring_alpha <= 0.0 or _ring_radius <= 1.0:
		return
	var a: float = _ring_alpha
	var r: float = _ring_radius
	draw_circle(_ring_center, r, Color(ring_fill, ring_fill.a * a))
	var points: int = maxi(16, ceili(r * 0.6))
	var split: float = -PI * 0.5 + TAU * _ring_life
	a *= 1.0 + _ring_flash * 1.6  # (the fill and the words stay as they are: see below)
	if _ring_life > 0.0:
		draw_arc(_ring_center, r, -PI * 0.5, split, points, Color(ring_life_color, ring_life_color.a * a), _ring_width, true)
	if _ring_life < 1.0:
		draw_arc(_ring_center, r, split, PI * 1.5, points, Color(ring_lost_color, ring_lost_color.a * a), _ring_width, true)
	a = _ring_alpha
	if _ring_text.is_empty():
		return
	# The words above the ring: the second line just over it, the first over that.
	var base_y: float = -r - ring_text_gap
	if not _ring_subtext.is_empty():
		var sub_width: float = _font.get_string_size(_ring_subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_subtext_size).x
		var sub_at: Vector2 = (_ring_center + Vector2(-sub_width * 0.5, base_y)).round()
		draw_string_outline(_font, sub_at, _ring_subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_subtext_size, 4,
			Color(label_outline, label_outline.a * a))
		var sub_color: Color = _held_color()
		draw_string(_font, sub_at, _ring_subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_subtext_size,
			Color(sub_color, sub_color.a * a))
		base_y -= float(_ring_subtext_size) * 1.3 + 2.0
	var width: float = _font.get_string_size(_ring_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_text_size).x
	var at: Vector2 = (_ring_center + Vector2(-width * 0.5, base_y)).round()
	draw_string_outline(_font, at, _ring_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_text_size, 5, Color(label_outline, label_outline.a * a))
	draw_string(_font, at, _ring_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _ring_text_size, Color(label_color, label_color.a * a))


## The dash's cooldown ring (see [method cooldown_at]).
func _draw_cooldown() -> void:
	if _cool_alpha <= 0.0 or _cool_radius <= 1.0:
		return
	var a: float = _cool_alpha
	var r: float = _cool_radius
	draw_circle(_cool_center, r, Color(ring_fill, ring_fill.a * a))
	var points: int = maxi(16, ceili(r * 0.6))
	var split: float = -PI * 0.5 + TAU * _cool_fill
	if _cool_fill > 0.0:
		draw_arc(_cool_center, r, -PI * 0.5, split, points, Color(ring_life_color, ring_life_color.a * a), _cool_width, true)
	if _cool_fill < 1.0:
		draw_arc(_cool_center, r, split, PI * 1.5, points, Color(ring_lost_color, ring_lost_color.a * a), _cool_width, true)


## "Return to your body" and its dots, centred on the full line so it doesn't shift as
## they come.
func _draw_label() -> void:
	if _label_text.is_empty():
		return
	var count: int = floori(_clock / maxf(dot_time, 0.01)) % (maxi(dots, 0) + 1)
	var text: String = _label_text + ".".repeat(count)
	var full: float = _font.get_string_size(_label_text + ".".repeat(dots), HORIZONTAL_ALIGNMENT_LEFT, -1, _label_size).x
	var at: Vector2 = (_label_point - Vector2(full * 0.5, 0.0)).round()
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label_size, 4, label_outline)
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label_size, label_color)
