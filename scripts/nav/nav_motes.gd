class_name NavMotes
extends Node2D
## In Nav: many small, faint white specks streaming across the screen with the clouds
## (the same way, at the clouds' speeds, shifting against the camera as they do), each
## wandering a little up and down. Screen space: on a CanvasLayer that doesn't follow the
## viewport. NavRealm sets [member direction], [member camera] and the numbers.

## How many, their speed (screen px/s, min..max), size (px, min..max), opacity (min..max),
## how far they wander up and down (px/s) and the share of the camera's movement they
## shift against it (as the clouds' parallax).
var count: int = 420
var speed: Vector2 = Vector2(150.0, 300.0)
var size_range: Vector2 = Vector2(2.5, 5.0)
var alpha_range: Vector2 = Vector2(0.1, 0.3)
var wander: float = 26.0
var parallax: float = 0.4
## 1 right, -1 left.
var direction: float = -1.0
var camera: Camera2D

var _x: PackedFloat32Array = []
var _y: PackedFloat32Array = []
var _speed: PackedFloat32Array = []
var _size: PackedFloat32Array = []
var _alpha: PackedFloat32Array = []
var _phase: PackedFloat32Array = []
var _rate: PackedFloat32Array = []
var _vx: PackedFloat32Array = []  # a stir's extra speed (screen px/s), settling back to 0
var _vy: PackedFloat32Array = []
## Stirring (see [method stir]): how fast a stir settles (1/s).
var settle: float = 1.5
var _time: float = 0.0
var _last_camera: Vector2 = Vector2.ZERO
var _has_camera: bool = false
var _dot: Texture2D


func _ready() -> void:
	_dot = _dot_texture()
	var unshaded := CanvasItemMaterial.new()
	unshaded.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = unshaded


## Spreads the motes across the screen (call when shown).
func fill() -> void:
	var screen: Vector2 = get_viewport_rect().size
	_x.resize(count)
	_y.resize(count)
	_speed.resize(count)
	_size.resize(count)
	_alpha.resize(count)
	_phase.resize(count)
	_rate.resize(count)
	_vx.resize(count)
	_vy.resize(count)
	_vx.fill(0.0)
	_vy.fill(0.0)
	for i: int in count:
		_x[i] = randf() * screen.x
		_reset(i, screen)
	_has_camera = false


func _process(delta: float) -> void:
	if _x.size() != count:
		fill()
	_time += delta
	var screen: Vector2 = get_viewport_rect().size
	var shift: Vector2 = Vector2.ZERO
	if camera != null:
		var at: Vector2 = camera.get_screen_center_position()
		if _has_camera:
			shift = (at - _last_camera) * camera.zoom
		_last_camera = at
		_has_camera = true
		if shift.length() > 400.0:  # a jump, not a move
			shift = Vector2.ZERO
	var keep: float = exp(-settle * delta)
	for i: int in count:
		_x[i] += (direction * _speed[i] + _vx[i]) * delta - shift.x * parallax
		_y[i] += (sin(_time * _rate[i] + _phase[i]) * wander + _vy[i]) * delta - shift.y * parallax
		_vx[i] *= keep
		_vy[i] *= keep
		# Off one side: back in on the other, at a new height.
		if _x[i] < -10.0 or _x[i] > screen.x + 10.0:
			_x[i] = screen.x + 8.0 if _x[i] < -10.0 else -8.0
			_reset(i, screen)
		elif _y[i] < -10.0 or _y[i] > screen.y + 10.0:
			_y[i] = fposmod(_y[i], screen.y)
	queue_redraw()


## Something moving through the motes at [param at] (screen px) with [param velocity]
## (screen px/s) stirs those within [param radius]: they are carried along its motion
## ([param share] of it, more the nearer) and pushed a little out of its way, then settle
## back into the flow. Call every frame it moves.
func stir(at: Vector2, velocity: Vector2, radius: float, share: float, delta: float) -> void:
	if _x.size() != count or velocity.length() < 20.0:
		return
	var speed: float = velocity.length()
	for i: int in count:
		var off := Vector2(_x[i] - at.x, _y[i] - at.y)
		var length: float = off.length()
		if length > radius:
			continue
		var near: float = 1.0 - length / radius
		var want: Vector2 = velocity * share * near + off / maxf(length, 1.0) * speed * 0.35 * near
		# Eased toward that (not added each frame), so a slow pass doesn't fling them.
		var blend: float = minf(delta * 8.0 * near, 1.0)
		_vx[i] = lerpf(_vx[i], want.x, blend) if absf(want.x) > absf(_vx[i]) else _vx[i]
		_vy[i] = lerpf(_vy[i], want.y, blend) if absf(want.y) > absf(_vy[i]) else _vy[i]


func _draw() -> void:
	for i: int in _x.size():
		var half: float = _size[i] * 0.5
		draw_texture_rect(_dot, Rect2(_x[i] - half, _y[i] - half, _size[i], _size[i]), false,
			Color(1.0, 1.0, 1.0, _alpha[i]))


func _reset(i: int, screen: Vector2) -> void:
	_y[i] = randf() * screen.y
	_vx[i] = 0.0
	_vy[i] = 0.0
	_speed[i] = randf_range(speed.x, speed.y)
	_size[i] = randf_range(size_range.x, size_range.y)
	_alpha[i] = randf_range(alpha_range.x, alpha_range.y)
	_phase[i] = randf() * TAU
	_rate[i] = randf_range(0.4, 1.4)


## A soft white dot (16 px).
static func _dot_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 16
	texture.height = 16
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
