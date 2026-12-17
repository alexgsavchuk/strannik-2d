class_name HurtBlur
extends CanvasLayer
## Now and then, when the player is hit ([method hit]), the game blurs for a fraction of a
## second: a full-screen rect through hurt_blur.gdshader, which blurs what is drawn under
## it. Layer 4: over the world, the weather, the vignette and the colour filter; under the
## screen blood, the film grain, the health bars, damage numbers and the HUD, which stay sharp.

## Chance of a blur from a quick blow, and from a heavy one.
@export_range(0.0, 1.0) var chance: float = 0.35
@export_range(0.0, 1.0) var heavy_chance: float = 0.75
## Blur amount (0..1) at a weak hit (strength 0) and a full one (1).
@export var amount: Vector2 = Vector2(0.2, 0.4)
## Seconds: in, held, out.
@export var in_time: float = 0.03
@export var hold_time: float = 0.06
@export var out_time: float = 0.2

var _rect: ColorRect
var _material: ShaderMaterial
var _peak: float = 0.0
var _age: float = INF
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 4
	_rng.randomize()
	_rect = ColorRect.new()
	_rect.name = "Blur"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://assets/shaders/hurt_blur.gdshader")
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)


## The player took a blow of [param strength] 0..1 ([param heavy]: a charged one): maybe blur.
func hit(strength: float, heavy: bool) -> void:
	if _rng.randf() >= (heavy_chance if heavy else chance):
		return
	_peak = maxf(lerpf(amount.x, amount.y, clampf(strength, 0.0, 1.0)), _level())
	_age = 0.0


func _level() -> float:
	if _age < in_time:
		return _peak * _age / maxf(in_time, 0.001)
	if _age < in_time + hold_time:
		return _peak
	return _peak * (1.0 - smoothstep(0.0, out_time, _age - in_time - hold_time))


func _process(delta: float) -> void:
	if _age == INF:
		return
	_age += delta
	if _age >= in_time + hold_time + out_time:
		_age = INF
		_rect.visible = false
		return
	_material.set_shader_parameter(&"amount", _level())
	_rect.visible = true
