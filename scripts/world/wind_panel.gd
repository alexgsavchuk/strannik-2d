class_name WindPanel
extends PanelContainer
## Debug controls for a [Wind] node: amount slider and left/right buttons.

@export var wind: Wind

@onready var _label: Label = $Rows/Label
@onready var _slider: HSlider = $Rows/Amount
@onready var _left: Button = $Rows/Directions/Left
@onready var _right: Button = $Rows/Directions/Right


func _ready() -> void:
	# Moving the slider takes the wind off the weather (until a new level).
	_slider.value_changed.connect(func(value: float) -> void:
		wind.follow_weather = false
		wind.amount = value)
	_left.pressed.connect(func() -> void: wind.direction = Wind.Direction.LEFT)
	_right.pressed.connect(func() -> void: wind.direction = Wind.Direction.RIGHT)
	wind.wind_changed.connect(_on_wind_changed)
	_on_wind_changed(wind.get_target_force())


func _on_wind_changed(_force: float) -> void:
	var blows_left: bool = wind.direction == Wind.Direction.LEFT
	_slider.set_value_no_signal(wind.amount)
	_left.set_pressed_no_signal(blows_left)
	_right.set_pressed_no_signal(not blows_left)
	var source: String = " (weather)" if wind.follow_weather and wind.weather != null else ""
	_label.text = "Wind: %d%% %s%s" % [roundi(absf(wind.get_target_force()) * 100.0), "left" if blows_left else "right", source]
