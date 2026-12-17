class_name DebugGameSpeed
extends CanvasLayer
## Testing: `debug_speed_up` / `debug_speed_down` (Up / Down arrows) step the game speed
## through [member steps]. Sets [member Engine.time_scale]; above 1x it also raises the
## physics tick rate by the same factor, so each physics step still covers 1/60 s of game
## time (no bigger steps, no tunnelling). A corner label shows the speed while it isn't 1x.
## Anything else that changes the time scale (KillCam) multiplies by [member speed].

## Game speeds to step through (1 must be one of them).
@export var steps: PackedFloat32Array = [0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0]

## The current debug speed (1 = normal).
static var speed: float = 1.0

var _index: int = 0
var _base_ticks: int = 60
var _label: Label


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base_ticks = Engine.physics_ticks_per_second
	_index = maxi(steps.find(1.0), 0)
	_label = Label.new()
	_label.position = Vector2(24.0, 1080.0 - 60.0)
	_label.add_theme_font_size_override(&"font_size", 28)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_apply()


func _exit_tree() -> void:
	speed = 1.0
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _base_ticks


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_speed_up"):
		_index = mini(_index + 1, steps.size() - 1)
	elif event.is_action_pressed(&"debug_speed_down"):
		_index = maxi(_index - 1, 0)
	else:
		return
	_apply()
	get_viewport().set_input_as_handled()


func _apply() -> void:
	speed = steps[_index]
	Engine.time_scale = speed
	Engine.physics_ticks_per_second = roundi(_base_ticks * maxf(speed, 1.0))
	_label.text = "Speed %sx" % String.num(speed, 2)
	_label.visible = not is_equal_approx(speed, 1.0)
