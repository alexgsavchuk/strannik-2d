class_name WindMotes
extends Node2D
## Faint windblown motes: soft, out-of-focus specks (dust, seeds, spray) carried across the
## screen by the wind, more of them the stronger it blows, none in still air. Screen space,
## on a layer over the world (the level puts it on WeatherFront); each mote is drawn from one
## shared soft-dot texture in [method _draw] (a fixed pool, no node per mote). Nearer
## (bigger, blurrier) motes move faster and shift more against the camera, like the clouds.
## They take the world tint, so they are dimmer at night.

@export var wind: Wind
@export var camera: Camera2D
@export var world_tint: CanvasModulate

## Most motes at once (the pool), reached at a wind force of full_force.
@export_range(1, 200) var max_motes: int = 70
## No motes below this wind force; as many as max_motes from full_force.
@export var start_force: float = 0.2
@export var full_force: float = 0.9
## Size (px across) far to near, and opacity far to near (before the tint).
@export var size_range: Vector2 = Vector2(5.0, 24.0)
@export var opacity_range: Vector2 = Vector2(0.22, 0.4)
## Opacity multiplier at night (by the world tint's brightness; 1 in full daylight).
@export_range(0.0, 1.0) var night_opacity: float = 0.45
## Speed (px/s) along the wind at force 1, far to near (× the force, at least 0.3 of it).
@export var speed_range: Vector2 = Vector2(260.0, 900.0)
## Up-and-down drift: how far (px) and how fast (rad/s); and a slight slant downwind.
@export var bob: float = 26.0
@export var bob_rate: Vector2 = Vector2(0.6, 1.6)
@export var fall_speed: Vector2 = Vector2(-10.0, 30.0)
## Share of the camera's movement they shift against, far to near.
@export var parallax_range: Vector2 = Vector2(0.4, 1.1)
## Seconds to fade in after appearing, and before going when there are too many.
@export var fade_time: float = 1.2

const _OFF: float = 60.0  # px past the screen's edge before a mote is reused

var _texture: Texture2D
var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _near := PackedFloat32Array()  # 0 far .. 1 near
var _phase := PackedFloat32Array()
var _rate := PackedFloat32Array()
var _fall := PackedFloat32Array()
var _alpha := PackedFloat32Array()  # its fade, 0..1
var _alive := PackedByteArray()
var _last_camera: Vector2 = Vector2.ZERO
var _has_camera: bool = false
var _tint: Color = Color.WHITE
var _daylight: float = 1.0


func _ready() -> void:
	var gradient := Gradient.new()
	# A small soft speck: a firm middle easing out to a soft rim.
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.35, Color(1.0, 1.0, 1.0, 0.8))
	gradient.add_point(0.7, Color(1.0, 1.0, 1.0, 0.3))
	var dot := GradientTexture2D.new()
	dot.gradient = gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 64
	dot.height = 64
	_texture = dot
	# (Packed arrays are values: each is resized by name.)
	_x.resize(max_motes)
	_y.resize(max_motes)
	_near.resize(max_motes)
	_phase.resize(max_motes)
	_rate.resize(max_motes)
	_fall.resize(max_motes)
	_alpha.resize(max_motes)
	_alive.resize(max_motes)


func _process(delta: float) -> void:
	var force: float = wind.get_force() if wind != null else 0.0
	var screen: Vector2 = get_viewport_rect().size
	var wanted: int = roundi(max_motes * smoothstep(start_force, full_force, absf(force)))
	var shift: Vector2 = _camera_shift()
	var way: float = signf(force) if force != 0.0 else 1.0
	var strength: float = maxf(absf(force), 0.3)
	var count: int = 0
	for i: int in max_motes:
		if _alive[i] == 0:
			continue
		count += 1
		var near: float = _near[i]
		_phase[i] += _rate[i] * delta
		_x[i] += way * lerpf(speed_range.x, speed_range.y, near) * strength * delta \
			- shift.x * lerpf(parallax_range.x, parallax_range.y, near)
		_y[i] += (_fall[i] + cos(_phase[i]) * bob * _rate[i]) * delta \
			- shift.y * lerpf(parallax_range.x, parallax_range.y, near)
		# Fewer wanted: the extra ones fade out where they are.
		var going: bool = count > wanted
		_alpha[i] = move_toward(_alpha[i], 0.0 if going else 1.0, delta / maxf(fade_time, 0.01))
		var off: float = _OFF + size_range.y
		if (going and _alpha[i] <= 0.0) or _x[i] < -off - 400.0 or _x[i] > screen.x + off + 400.0 \
				or _y[i] < -off - 200.0 or _y[i] > screen.y + off + 200.0:
			_alive[i] = 0
			count -= 1
	# New ones come in from the upwind edge (or anywhere on screen, faded in, when the wind
	# rises, so they don't all arrive as one front).
	var spawns: int = 0
	for i: int in max_motes:
		if count >= wanted or spawns >= 3:
			break
		if _alive[i] == 0:
			_spawn(i, screen, way, randf() < 0.35)
			count += 1
			spawns += 1
	_tint = _tint_now()
	_daylight = smoothstep(0.64, 0.92, world_tint.color.get_luminance()) if world_tint != null else 1.0
	queue_redraw()


func _spawn(i: int, screen: Vector2, way: float, anywhere: bool) -> void:
	_alive[i] = 1
	_near[i] = pow(randf(), 1.3)  # more far (small) ones than near
	var size: float = lerpf(size_range.x, size_range.y, _near[i])
	_x[i] = randf() * screen.x if anywhere else (-size - randf() * _OFF if way > 0.0 else screen.x + size + randf() * _OFF)
	_y[i] = randf_range(-0.05, 1.0) * screen.y
	_phase[i] = randf() * TAU
	_rate[i] = randf_range(bob_rate.x, bob_rate.y)
	_fall[i] = randf_range(fall_speed.x, fall_speed.y)
	_alpha[i] = 0.0


func _draw() -> void:
	for i: int in max_motes:
		if _alive[i] == 0 or _alpha[i] <= 0.0:
			continue
		var near: float = _near[i]
		var size: float = lerpf(size_range.x, size_range.y, near)
		var color := Color(_tint, lerpf(opacity_range.x, opacity_range.y, near) * _alpha[i]
			* lerpf(night_opacity, 1.0, _daylight))
		draw_texture_rect(_texture, Rect2(_x[i] - size * 0.5, _y[i] - size * 0.5, size, size), false, color)


## How far (screen px) the camera moved since last frame (zero after a jump).
func _camera_shift() -> Vector2:
	if camera == null:
		return Vector2.ZERO
	var at: Vector2 = camera.get_screen_center_position()
	var shift: Vector2 = (at - _last_camera) * camera.zoom if _has_camera else Vector2.ZERO
	_last_camera = at
	_has_camera = true
	return shift if shift.length() < 400.0 else Vector2.ZERO


## The world tint, lifted a little (the motes catch some light even at night).
func _tint_now() -> Color:
	if world_tint == null:
		return Color.WHITE
	return world_tint.color.lerp(Color.WHITE, 0.25)
