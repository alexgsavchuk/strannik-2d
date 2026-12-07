class_name TimePanel
extends PanelContainer
## Debug controls for a [DayNight] node: clock, time slider and speed buttons; with a
## [Weather], its current weather and a button that moves it to the next.

@export var day_night: DayNight
## Clock speed for each button, in order.
@export var speeds: Array[float] = [0.0, 1.0, 10.0, 60.0]
@export var weather: Weather

@onready var _label: Label = $Rows/Label
@onready var _slider: HSlider = $Rows/Hour
@onready var _buttons: HBoxContainer = $Rows/Speeds

var _weather_label: Label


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
	if weather:
		_add_weather_row()


func _process(_delta: float) -> void:
	var hour: float = day_night.get_hour()
	_slider.set_value_no_signal(hour)
	_label.text = "Time: %02d:%02d  (%s)" % [int(hour), int(fmod(hour, 1.0) * 60.0), day_night.get_phase()]
	if _weather_label and weather.get_stage():
		_weather_label.text = "Weather: %s  (cover %d%%, rain %d%%)" % [weather.get_stage().display_name,
				roundi(weather.get_cover() * 100.0), roundi(weather.get_rain() * 100.0)]


func _add_weather_row() -> void:
	var row := HBoxContainer.new()
	_weather_label = Label.new()
	_weather_label.add_theme_font_size_override(&"font_size", 20)
	_weather_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_weather_label)
	var next := Button.new()
	next.text = "Next"
	next.tooltip_text = "Move to the next weather (it still blends in gradually)"
	next.focus_mode = Control.FOCUS_NONE
	next.add_theme_font_size_override(&"font_size", 20)
	next.pressed.connect(func() -> void:
		weather.set_stage((weather.get_stage_index() + 1) % weather.stages.size()))
	row.add_child(next)
	$Rows.add_child(row)
