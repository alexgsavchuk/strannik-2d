class_name ItemShimmer
extends Node2D
## Now and then a white shimmer sweeps across a held item (the sword), like the coins'.
## The rig's parts are drawn by its [RigPainter] (the sprites themselves are hidden), so
## this draws the [member target] sprite's texture again on top of the character, through
## shimmer_band.gdshader, only while a sweep is on. [PlayerCombat] sets the target.

@export var interval: Vector2 = Vector2(2.5, 7.0)
@export var sweep_time: float = 0.45
@export_range(0.0, 1.0) var strength: float = 0.75

## The held item's sprite (null: none).
var target: Sprite2D = null

var _material := ShaderMaterial.new()
var _wait: float = 1.0
var _age: float = INF
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_material.shader = preload("res://assets/shaders/shimmer_band.gdshader")
	_material.set_shader_parameter(&"strength", strength)
	material = _material
	_wait = _rng.randf_range(interval.x, interval.y)
	visible = false


func _process(delta: float) -> void:
	if not is_instance_valid(target) or not target.visible or target.texture == null:
		visible = false
		_age = INF
		return
	if _age == INF:
		_wait -= delta
		if _wait > 0.0:
			visible = false
			return
		_age = 0.0
	_age += delta
	var t: float = _age / maxf(sweep_time, 0.01)
	if t >= 1.0:
		_age = INF
		_wait = _rng.randf_range(interval.x, interval.y)
		visible = false
		return
	visible = true
	global_transform = target.global_transform
	_material.set_shader_parameter(&"band", lerpf(-1.2, 1.2, t))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(target) or target.texture == null:
		return
	var texture: Texture2D = target.texture
	var source := Rect2(Vector2.ZERO, texture.get_size())
	if target.region_enabled:
		source = target.region_rect
	var size: Vector2 = texture.get_size()
	_material.set_shader_parameter(&"region", Vector4(source.position.x / size.x, source.position.y / size.y,
		source.size.x / size.x, source.size.y / size.y))
	draw_texture_rect_region(texture, target.get_rect(), source)
