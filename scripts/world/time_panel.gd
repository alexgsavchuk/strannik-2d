class_name TimePanel
extends PanelContainer
## Debug controls for a [DayNight] node: clock, time slider and speed buttons.

@export var day_night: DayNight
## Clock speed for each button, in order.
@export var speeds: Array[float] = [0.0, 1.0, 10.0, 60.0]

@onready var _label: Label = $Rows/Label
@onready var _slider: HSlider = $Rows/Hour
@onready var _buttons: HBoxContainer = $Rows/Speeds


func _ready() -> void:
	_slider.value_changed.connect(day_night.set_hour)
	var group := ButtonGroup.new()
	for speed: float in speeds:
		var button := Button.new()
		button.text = "Pause" if speed == 0.0 else "%dx" % roundi(speed)
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 20)
		button.set_pressed_no_signal(is_equal_approx(speed, day_night.time_scale))
		button.pressed.connect(func() -> void: day_night.time_scale = speed)
		_buttons.add_child(button)


func _process(_delta: float) -> void:
	var hour: float = day_night.get_hour()
	_slider.set_value_no_signal(hour)
	_label.text = "Time: %02d:%02d  (%s)" % [int(hour), int(fmod(hour, 1.0) * 60.0), day_night.get_phase()]
