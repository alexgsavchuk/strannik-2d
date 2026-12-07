class_name ScreenBlood
extends CanvasLayer
## A quick flash of blood over the whole screen when the player is hit ([method flash]):
## the blood texture (assets/effects/screen_blood.png) through screen_blood.gdshader, in at
## once, held a moment, faded out; flipped at random each time so it doesn't repeat.
## Over the world and the weather (layer 5), under the HUD.

@export var texture: Texture2D = preload("res://assets/effects/screen_blood.png")
## Strength at a weak hit (0) and a full one (1).
@export var intensity: Vector2 = Vector2(0.3, 0.6)
@export var hold_time: float = 0.05
@export var fade_time: float = 0.4

var _rect: TextureRect
var _material: ShaderMaterial
var _level: float = 0.0
var _peak: float = 0.0
var _age: float = 0.0


func _ready() -> void:
	layer = 5
	_rect = TextureRect.new()
	_rect.name = "Blood"
	_rect.texture = texture
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://assets/shaders/screen_blood.gdshader")
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)


## The player took a blow with [param strength] 0..1.
func flash(strength: float) -> void:
	_peak = maxf(lerpf(intensity.x, intensity.y, clampf(strength, 0.0, 1.0)), _level)
	_age = 0.0
	_rect.flip_h = randf() < 0.5
	_rect.flip_v = randf() < 0.5
	_rect.visible = true
	_set_level(_peak)


func _process(delta: float) -> void:
	if not _rect.visible:
		return
	_age += delta
	var fade: float = clampf((_age - hold_time) / maxf(fade_time, 0.01), 0.0, 1.0)
	_set_level(_peak * (1.0 - fade * fade * (3.0 - 2.0 * fade)))
	if fade >= 1.0:
		_rect.visible = false


func _set_level(level: float) -> void:
	_level = level
	_material.set_shader_parameter(&"intensity", level)
