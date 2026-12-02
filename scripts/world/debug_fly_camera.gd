class_name DebugFlyCamera
extends Camera2D
## Free camera for looking around test levels. Uses Godot's built-in ui_* actions.

@export var speed: float = 1400.0
@export var zoom_rate: float = 1.5
@export var min_zoom: float = 0.4
@export var max_zoom: float = 2.0


func _process(delta: float) -> void:
	var zoom_input: float = Input.get_axis(&"ui_page_down", &"ui_page_up")
	if zoom_input != 0.0:
		var level: float = clampf(zoom.x * pow(zoom_rate, zoom_input * delta * 2.0), min_zoom, max_zoom)
		zoom = Vector2(level, level)
	var direction: Vector2 = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	position += direction * speed * delta / zoom.x
	# Keep the position inside the limits, so it never drifts out of view.
	var half: Vector2 = get_viewport_rect().size * 0.5 / zoom
	position.x = _clamp_axis(position.x, limit_left + half.x, limit_right - half.x)
	position.y = _clamp_axis(position.y, limit_top + half.y, limit_bottom - half.y)


func set_bounds(bounds: Rect2) -> void:
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)


func _clamp_axis(value: float, low: float, high: float) -> float:
	return (low + high) * 0.5 if low > high else clampf(value, low, high)
