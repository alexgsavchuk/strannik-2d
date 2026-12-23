class_name HealthBar
extends Node2D
## A small health bar floating over a character's head, drawn in the world. Hidden at
## full health; shown when the character is hurt ([method set_health]) and faded out
## [member show_time] seconds after the last change. Lost health first shows as a pale
## chip that drains down to the new value a moment later. The character's name
## ([member title]) sits above the bar, and its health in numbers ("35/60") under it.
## It's UI: drawn on its own canvas layer ([member ui_layer], following the camera like the
## world), so the overlays (haze, rain, vignette, colour filter, grain) and the world's
## tint don't cover or dull it. Inspected ([method set_inspected]: the player hovering the
## character close by) it shows even at full health, in a neutral colour unless pinned
## (fighting him), lingering inspect_linger s after.

## Canvas layer drawn on: over the overlays (film grain is 5), under the HUD and tooltip.
@export var ui_layer: int = 6
## Bar size (px, before the character's size) and the gap above the head.
@export var bar_size: Vector2 = Vector2(62.0, 7.0)
## Its corners' radius (px): the back's, and the fill's at the bar's ends.
@export var corner_radius: float = 3.0
@export var fill_color: Color = Color(0.78, 0.1, 0.08)
@export var chip_color: Color = Color(1.0, 0.67, 0.63)
@export var back_color: Color = Color(0.05, 0.03, 0.03, 0.7)
## The fill and chip while inspected and not fighting (see set_inspected): neutral.
@export var neutral_fill_color: Color = Color(0.72, 0.7, 0.64)
@export var neutral_chip_color: Color = Color(0.92, 0.9, 0.86)
## Seconds it stays after an inspection ends (then fades over fade_time).
@export var inspect_linger: float = 0.25
## Seconds shown after the last change, and the fade's length.
@export var show_time: float = 4.0
@export var fade_time: float = 0.5
## The chip waits this long (s), then drains at this rate (share of the bar per second).
@export var chip_delay: float = 0.35
@export var chip_rate: float = 1.2
@export_group("Text")
@export var font: Font
@export var title_size: int = 13
@export var title_color: Color = Color(0.95, 0.92, 0.86)
@export var numbers_size: int = 10
@export var numbers_color: Color = Color(0.95, 0.9, 0.85, 0.85)
@export var text_outline_color: Color = Color(0.05, 0.03, 0.03, 0.85)
@export var text_outline_size: int = 4

## Name shown above the bar.
var title: String = ""

## Followed node (the character's rig): the bar keeps [member offset] above its origin.
var follow: Node2D
var offset: Vector2 = Vector2(0.0, -200.0)

var _share: float = 1.0
var _chip: float = 1.0
var _since: float = INF
## Kept fully shown (even at full health) while pinned: see [method set_pinned].
var _pinned: bool = false
var _unpinning: bool = false  # fading out after a pin, even at full health
var _dead: bool = false
var _inspected: bool = false
var _lingering: bool = false  # just inspected: shown inspect_linger s more
var _health: float = 0.0
var _max_health: float = 1.0
var _canvas: Node2D  # draws the bar, on the UI layer


func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var layer := CanvasLayer.new()
	layer.layer = ui_layer
	layer.follow_viewport_enabled = true
	add_child(layer)
	_canvas = Node2D.new()
	_canvas.visible = false
	_canvas.draw.connect(_on_canvas_draw)
	layer.add_child(_canvas)


## Its canvas is on its own layer, so it doesn't hide with its character: hide it here
## when the character (or what holds it, e.g. the NPCs while in Nav) is hidden.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _canvas != null and not is_visible_in_tree():
		_canvas.visible = false


## Shows [param health] of [param max_health]. [param dead]: fades out quickly.
func set_health(health: float, max_health: float, dead: bool = false) -> void:
	_share = clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
	_health = health
	_max_health = max_health
	_since = 0.0
	_dead = dead
	_lingering = false  # (a change shows it the full show_time)
	if _canvas != null:
		_canvas.queue_redraw()


## Shows it while [param on] (the player hovering the character close by), even at full
## health: [param health] of [param max_health], neutral-coloured unless pinned. Off, it
## lingers inspect_linger s and fades (unless it is showing for another reason).
func set_inspected(on: bool, health: float, max_health: float) -> void:
	if _inspected == on:
		return
	_inspected = on
	if on:
		_share = clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
		_health = health
		_max_health = max_health
		if _since == INF:
			_chip = _share
		_since = 0.0
		_lingering = false
	elif _since != INF:
		_lingering = true
		_since = 0.0
	if _canvas != null:
		_canvas.queue_redraw()


## Keeps it shown while [param on] (an NPC fighting). Unpinned, it fades as after a hit.
func set_pinned(on: bool) -> void:
	if _pinned == on:
		return
	_pinned = on
	_unpinning = not on
	_lingering = false
	_since = 0.0
	if _canvas != null:
		_canvas.queue_redraw()


func _process(delta: float) -> void:
	if follow != null and is_instance_valid(follow):
		position = follow.position + offset
	_canvas.global_position = global_position
	if _since == INF:
		_canvas.visible = false
		return
	_since += delta
	if (_pinned or _inspected) and not _dead:
		_since = minf(_since, chip_delay + 0.001)  # held at full opacity (the chip still drains)
	if _since > chip_delay and _chip > _share:
		_chip = maxf(_chip - chip_rate * delta, _share)
	var hold: float = 0.6 if _dead else (inspect_linger if _lingering else show_time)
	var alpha: float = 1.0 - clampf((_since - hold) / maxf(fade_time, 0.01), 0.0, 1.0)
	_canvas.visible = is_visible_in_tree() and alpha > 0.0 \
		and (_share < 1.0 or _dead or _pinned or _unpinning or _inspected or _lingering)
	_canvas.modulate.a = alpha
	if not _canvas.visible and _since > hold:
		_since = INF
		_chip = _share
		_unpinning = false
		_lingering = false
	_canvas.queue_redraw()


## [param rect] filled with [param color], its left and/or right corners rounded by
## [param radius] (squared where the bar is cut).
func _rounded(rect: Rect2, color: Color, left: bool, right: bool, radius: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r: int = roundi(minf(radius, minf(rect.size.x, rect.size.y) * 0.5))
	if r <= 0 or not (left or right):
		_canvas.draw_rect(rect, color)
		return
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.anti_aliasing = true
	box.corner_radius_top_left = r if left else 0
	box.corner_radius_bottom_left = r if left else 0
	box.corner_radius_top_right = r if right else 0
	box.corner_radius_bottom_right = r if right else 0
	box.corner_detail = 6
	_canvas.draw_style_box(box, rect)


func _on_canvas_draw() -> void:
	var rect := Rect2(-bar_size * 0.5, bar_size)
	# Inspected and not fighting him: neutral colours.
	var neutral: bool = (_inspected or _lingering) and not _pinned and not _unpinning
	var fill_tint: Color = neutral_fill_color if neutral else fill_color
	var chip_tint: Color = neutral_chip_color if neutral else chip_color
	_rounded(rect.grow(1.5), back_color, true, true, corner_radius + 1.5)
	if _chip > _share:
		var chip := Rect2(rect.position + Vector2(rect.size.x * _share, 0.0), Vector2(rect.size.x * (_chip - _share), rect.size.y))
		var to_end: bool = _chip >= 0.999
		_rounded(chip, chip_tint, _share <= 0.0, to_end, corner_radius)
		# The same lighter top edge as the fill, nearly white
		_rounded(Rect2(chip.position, Vector2(chip.size.x, 2.0)), chip_tint.lightened(0.6), _share <= 0.0, to_end, 1.0)
	if _share > 0.0:
		var fill := Rect2(rect.position, Vector2(rect.size.x * _share, rect.size.y))
		var full: bool = _share >= 0.999
		_rounded(fill, fill_tint, true, full, corner_radius)
		# A lighter top edge, so the fill reads as a bar, not a flat line.
		_rounded(Rect2(fill.position, Vector2(fill.size.x, 2.0)), fill_tint.lightened(0.3), true, full, 1.0)
	if not title.is_empty():
		_draw_text(title, Vector2(0.0, rect.position.y - 5.0), title_size, title_color)
	var numbers: String = "%d/%d" % [ceili(_health), roundi(_max_health)]
	_draw_text(numbers, Vector2(0.0, rect.end.y + 3.0 + numbers_size), numbers_size, numbers_color)


## Text centered on x at baseline [param at].
func _draw_text(text: String, at: Vector2, size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var start: Vector2 = (at - Vector2(width * 0.5, 0.0)).round()
	_canvas.draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, text_outline_size, text_outline_color)
	_canvas.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
