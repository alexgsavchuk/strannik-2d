lsot lclass_name DamageNumbers
extends Node2D
## Red floating damage numbers ([method spawn]), "−25": each is thrown off where a hit
## landed like the impact sparks (mostly back toward the attacker, some the way the hit
## drives), arcs up and falls with gravity, and fades. A little bigger for heavy hits.
## Also XP popups ([method spawn_xp]), "+25 XP" in light blue, rising gently out of a body
## (and health gained, [method spawn_heal], "+20 HP" in red, the same way),
## and "+1 Green Sash" over things collected ([method spawn_collected]: shoots up, stops,
## holds, fades).
## All drawn by this one node, on its own canvas layer ([member collected_layer], following
## the camera): they're UI, so they sit over the overlays (haze, rain, vignette, colour
## filter, grain) and the world's tint doesn't dull them. At most [member max_count] at once (the
## oldest is dropped).

@export var font: Font
@export var color: Color = Color(0.92, 0.12, 0.08)
@export var outline_color: Color = Color(0.08, 0.02, 0.02, 0.9)
@export var outline_size: int = 4  # screen px
## Font size (screen px, whatever the camera zoom: the tooltip's "Click to ..." line is 15)
## of a quick and of a heavy hit's number.
@export var font_size: Vector2i = Vector2i(15, 17)
## Launch: sideways speed range (px/s), upward speed range (px/s), gravity (px/s²).
@export var side_speed: Vector2 = Vector2(70.0, 170.0)
@export var up_speed: Vector2 = Vector2(260.0, 360.0)
@export var gravity: float = 1100.0
## Share thrown the way the hit drives; the rest fly back toward the attacker.
@export_range(0.0, 1.0) var along_hit_share: float = 0.25
## Lifetime (s), and when (share of it) the fade starts.
@export var life: float = 0.85
@export_range(0.0, 1.0) var fade_from: float = 0.5
@export var max_count: int = 32

@export_group("XP")
@export var xp_color: Color = Color(0.55, 0.82, 1.0)
@export var xp_outline_color: Color = Color(0.02, 0.05, 0.1, 0.9)
## Font size (screen px): a heavy hit's damage number (it pops in at 130% like them).
@export var xp_font_size: int = 17
## Rise speed (px/s) at the start; it slows to rise_end of it (share) by the end.
@export var xp_rise_speed: float = 150.0
@export_range(0.0, 1.0) var xp_rise_end: float = 0.25
@export var xp_life: float = 1.4
@export_range(0.0, 1.0) var xp_fade_from: float = 0.55
## Health gained ([method spawn_heal]): "+20 HP", rising like the XP popups, in these colours.
@export var heal_color: Color = Color(1.0, 0.3, 0.3)
@export var heal_outline_color: Color = Color(0.12, 0.01, 0.01, 0.9)

@export_group("Collected")
## Pure white.
@export var collected_color: Color = Color.WHITE
## The canvas layer every number is drawn on: over the film grain (5), under the tooltip.
@export var collected_layer: int = 6
@export var collected_outline_color: Color = Color(0.06, 0.05, 0.04, 0.9)
@export var collected_font_size: int = 16
## It shoots up collected_rise (world px) in collected_times.x s, slowing to a stop, holds
## collected_times.y s, then fades over collected_times.z s. Lines taken together stack
## downward collected_row_gap screen px apart.
@export var collected_rise: float = 70.0
@export var collected_times: Vector3 = Vector3(0.35, 1.1, 0.5)
@export var collected_row_gap: float = 20.0

## {text, position, velocity, age, size, xp; XP and collected text also: life, color,
## outline; collected text also: settle, start, row}
var _numbers: Array[Dictionary] = []


var _overlay: Node2D


func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var layer := CanvasLayer.new()
	layer.name = "CollectedLayer"
	layer.layer = collected_layer
	layer.follow_viewport_enabled = true
	add_child(layer)
	_overlay = Node2D.new()
	_overlay.draw.connect(_on_overlay_draw)
	layer.add_child(_overlay)


## Shows −[param amount] at [param at] (world), thrown off against [param direction] (the
## hit's direction: mostly back the other way).
func spawn(at: Vector2, amount: int, heavy: bool = false, direction: Vector2 = Vector2.RIGHT) -> void:
	if _numbers.size() >= max_count:
		_numbers.pop_front()
	var side: float = signf(direction.x) if direction.x != 0.0 else 1.0
	if randf() >= along_hit_share:
		side = -side
	_numbers.append({"text": "−%d" % amount, "position": at,
		"velocity": Vector2(side * randf_range(side_speed.x, side_speed.y), -randf_range(up_speed.x, up_speed.y)),
		"age": 0.0, "size": font_size.y if heavy else font_size.x, "xp": false})


## Shows "+[param amount]xp" at [param at] (world), rising and fading.
func spawn_xp(at: Vector2, amount: int) -> void:
	if _numbers.size() >= max_count:
		_numbers.pop_front()
	_numbers.append({"text": "+%d XP" % amount, "position": at,
		"velocity": Vector2(0.0, -xp_rise_speed), "age": 0.0, "size": xp_font_size, "xp": true,
		"life": xp_life, "color": xp_color, "outline": xp_outline_color})


## Shows "+[param amount] HP" at [param at] (world), rising and fading like an XP popup.
func spawn_heal(at: Vector2, amount: int) -> void:
	if _numbers.size() >= max_count:
		_numbers.pop_front()
	_numbers.append({"text": "+%d HP" % amount, "position": at,
		"velocity": Vector2(0.0, -xp_rise_speed), "age": 0.0, "size": xp_font_size, "xp": true,
		"life": xp_life, "color": heal_color, "outline": heal_outline_color})


## Shows "+[param count] [param what]" (something collected) shooting up from [param at],
## stopping, holding and fading; [param row] puts it that many lines under row 0.
func spawn_collected(at: Vector2, what: String, count: int = 1, row: int = 0) -> void:
	if _numbers.size() >= max_count:
		_numbers.pop_front()
	_numbers.append({"text": "+%d %s" % [count, what], "position": at, "start": at, "row": row,
		"velocity": Vector2.ZERO, "age": 0.0, "size": collected_font_size, "xp": false, "settle": true,
		"life": collected_times.x + collected_times.y + collected_times.z,
		"color": collected_color, "outline": collected_outline_color})


func _process(delta: float) -> void:
	if _numbers.is_empty():
		return
	for number: Dictionary in _numbers:
		number.age = float(number.age) + delta
		if number.get("settle", false):
			var rise: float = clampf(float(number.age) / maxf(collected_times.x, 0.01), 0.0, 1.0)
			rise = 1.0 - pow(1.0 - rise, 3.0)  # fast, easing to a stop
			number.position = (number.start as Vector2) + Vector2(0.0, -collected_rise * rise)
			continue
		if number.xp:
			var slow: float = lerpf(1.0, xp_rise_end, smoothstep(0.0, 1.0, float(number.age) / float(number.life)))
			number.position = (number.position as Vector2) + Vector2(0.0, -xp_rise_speed * slow * delta)
			continue
		var velocity: Vector2 = (number.velocity as Vector2) + Vector2(0.0, gravity * delta)
		number.velocity = velocity
		number.position = (number.position as Vector2) + velocity * delta
	_numbers = _numbers.filter(func(number: Dictionary) -> bool:
		return float(number.age) < (float(number.life) if number.xp or number.get("settle", false) else life))
	_overlay.queue_redraw()


func _on_overlay_draw() -> void:
	var canvas: CanvasItem = _overlay
	# Drawn at screen size: the text is scaled down by the camera's zoom.
	var zoom: float = maxf(canvas.get_canvas_transform().get_scale().x, 0.01)
	for number: Dictionary in _numbers:
		var xp: bool = number.xp
		var settle: bool = number.get("settle", false)
		var t: float = float(number.age) / (float(number.life) if xp or settle else life)
		# Pops in a little larger, then settles.
		var pop: float = lerpf(1.3, 1.0, smoothstep(0.0, 0.12, t))
		var size: int = roundi(float(number.size) * pop)
		var text: String = number.text
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var alpha: float = 1.0 - smoothstep(xp_fade_from if xp else fade_from, 1.0, t)
		if xp:
			alpha *= smoothstep(0.0, 0.08, t)  # eases out of the body
		var row_y: float = 0.0
		if settle:
			# Solid until the hold is over, then fades; its row sits under the ones before.
			var age: float = float(number.age)
			alpha = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(collected_times.x + collected_times.y,
				float(number.life), age))
			row_y = float(number.row) * collected_row_gap
		canvas.draw_set_transform(number.position as Vector2, 0.0, Vector2.ONE / zoom)
		var at := Vector2(-width * 0.5, row_y)
		var line: Color = number.outline if xp or settle else outline_color
		var fill: Color = number.color if xp or settle else color
		canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline_size, Color(line, line.a * alpha))
		canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(fill, alpha))
	canvas.draw_set_transform(Vector2.ZERO)
