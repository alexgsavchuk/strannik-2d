class_name HealthBar
extends Node2D
## A small health bar floating over a character's head, drawn in the world. Hidden at
## full health; shown when the character is hurt ([method set_health]) and faded out
## [member show_time] seconds after the last change. Lost health first shows as a pale
## chip that drains down to the new value a moment later. The character's name
## ([member title]) sits above the bar, and its health in numbers ("35/60") under it.

## Bar size (px, before the character's size) and the gap above the head.
@export var bar_size: Vector2 = Vector2(58.0, 7.0)
@export var fill_color: Color = Color(0.78, 0.1, 0.08)
@export var chip_color: Color = Color(1.0, 0.86, 0.72)
@export var back_color: Color = Color(0.05, 0.03, 0.03, 0.7)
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
var _health: float = 0.0
var _max_health: float = 1.0


func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font


## Shows [param health] of [param max_health]. [param dead]: fades out quickly.
func set_health(health: float, max_health: float, dead: bool = false) -> void:
	_share = clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
	_health = health
	_max_health = max_health
	_since = 0.0
	_dead = dead
	queue_redraw()


## Keeps it shown while [param on] (an NPC fighting). Unpinned, it fades as after a hit.
func set_pinned(on: bool) -> void:
	if _pinned == on:
		return
	_pinned = on
	_unpinning = not on
	_since = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if follow != null and is_instance_valid(follow):
		position = follow.position + offset
	if _since == INF:
		visible = false
		return
	_since += delta
	if _pinned and not _dead:
		_since = minf(_since, chip_delay + 0.001)  # held at full opacity (the chip still drains)
	if _since > chip_delay and _chip > _share:
		_chip = maxf(_chip - chip_rate * delta, _share)
	var hold: float = 0.6 if _dead else show_time
	var alpha: float = 1.0 - clampf((_since - hold) / maxf(fade_time, 0.01), 0.0, 1.0)
	visible = alpha > 0.0 and (_share < 1.0 or _dead or _pinned or _unpinning)
	modulate.a = alpha
	if not visible and _since > hold:
		_since = INF
		_chip = _share
		_unpinning = false
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(-bar_size * 0.5, bar_size)
	draw_rect(rect.grow(1.5), back_color)
	if _chip > _share:
		draw_rect(Rect2(rect.position + Vector2(rect.size.x * _share, 0.0),
			Vector2(rect.size.x * (_chip - _share), rect.size.y)), chip_color)
	if _share > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * _share, rect.size.y)), fill_color)
		# A lighter top edge, so the fill reads as a bar, not a flat line.
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * _share, 2.0)), fill_color.lightened(0.3))
	if not title.is_empty():
		_draw_text(title, Vector2(0.0, rect.position.y - 5.0), title_size, title_color)
	var numbers: String = "%d/%d" % [ceili(_health), roundi(_max_health)]
	_draw_text(numbers, Vector2(0.0, rect.end.y + 3.0 + numbers_size), numbers_size, numbers_color)


## Text centered on x at baseline [param at].
func _draw_text(text: String, at: Vector2, size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var start: Vector2 = (at - Vector2(width * 0.5, 0.0)).round()
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, text_outline_size, text_outline_color)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
