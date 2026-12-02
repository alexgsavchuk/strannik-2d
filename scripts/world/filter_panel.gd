class_name FilterPanel
extends PanelContainer
## Debug sliders for the camera's look filters: desaturation (0 = full color, max = black
## and white) and film grain (0 = off, max = the grain shader's strongest).

## The color filter's ColorRect (color_filter.gdshader) and the film grain's
## (film_grain.gdshader).
@export var color_filter: CanvasItem
@export var film_grain: CanvasItem
## Grain strength at the slider's max (the shader's own upper limit).
@export var max_grain_strength: float = 0.3

@onready var _desaturation_label: Label = $Rows/DesaturationLabel
@onready var _desaturation: HSlider = $Rows/Desaturation
@onready var _grain_label: Label = $Rows/GrainLabel
@onready var _grain: HSlider = $Rows/Grain


func _ready() -> void:
	var saturation: Variant = _material(color_filter).get_shader_parameter(&"saturation")
	var strength: Variant = _material(film_grain).get_shader_parameter(&"strength")
	_desaturation.set_value_no_signal(1.0 - float(saturation if saturation != null else 1.0))
	_grain.set_value_no_signal(float(strength if strength != null else 0.0) / max_grain_strength)
	_desaturation.value_changed.connect(_on_desaturation_changed)
	_grain.value_changed.connect(_on_grain_changed)
	_on_desaturation_changed(_desaturation.value)
	_on_grain_changed(_grain.value)


func _on_desaturation_changed(value: float) -> void:
	_material(color_filter).set_shader_parameter(&"saturation", 1.0 - value)
	_desaturation_label.text = "Desaturation: %d%%" % roundi(value * 100.0)


func _on_grain_changed(value: float) -> void:
	_material(film_grain).set_shader_parameter(&"strength", value * max_grain_strength)
	_grain_label.text = "Grain: %d%%" % roundi(value * 100.0)


func _material(item: CanvasItem) -> ShaderMaterial:
	return item.material as ShaderMaterial
