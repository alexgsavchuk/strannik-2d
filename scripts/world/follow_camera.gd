class_name FollowCamera
extends Camera2D
## Follows a target smoothly, looking a little ahead toward the mouse cursor. Zooms with
## the target's movement: slowly in on him while he stands still, out a little while he
## walks and further while he runs, in one seamless motion. Eases out a little while the
## target winds up a swing (its get_windup(), if it has one), and pops in and back out on a
## swing ([method zoom_pop]). Page Up/Down (built-in ui_page_up/ui_page_down)
## scale all of that. Tilts (rolls) ever so slightly the way the target moves: a little
## walking, more running.
##
## Follows the target's drawn position (its get_visual_position(), if it has one), so the
## target never jitters against the view and the world scrolls smoothly at any refresh
## rate. With Godot's physics interpolation on, it follows on physics ticks instead and
## lets Godot smooth both.

@export var target: Node2D
## Aim point relative to the target's origin (its feet): about chest height.
@export var target_offset: Vector2 = Vector2(0.0, -110.0)
## Share of the cursor's distance from the screen center to shift the view by.
@export_range(0.0, 1.0) var look_ahead: float = 0.2
@export var max_look_ahead: Vector2 = Vector2(320.0, 180.0)
## While the target aims a gun (its get_aim_reach(), 0..1, if it has one): the look-ahead
## share and its limit at a full aim.
@export_range(0.0, 1.0) var aim_look_ahead: float = 0.38
@export var aim_max_look_ahead: Vector2 = Vector2(560.0, 320.0)
## How quickly (1/s) the look-ahead eases off and back when look_scale changes.
@export var look_scale_sharpness: float = 4.0
## How quickly the camera catches up (1/s).
@export var follow_sharpness: float = 7.0
## Page Up/Down zoom speed.
@export var zoom_rate: float = 1.5
@export var min_zoom: float = 0.4
@export var max_zoom: float = 2.0

@export_group("Movement zoom")
## Zoom while standing still, walking, and running.
@export var still_zoom: float = 1.65
@export var walk_zoom: float = 1.38
@export var run_zoom: float = 1.22
## Roughly how long (s) the view takes to ease closer (slow) and to pull back (quicker).
## The zoom moves on a spring, so changing between still, walk and run never stops or
## jerks it: it carries its speed into the new goal.
@export var zoom_in_time: float = 2.2
@export var zoom_out_time: float = 0.6
## How quickly (1/s) the speed used for the zoom follows the target's real speed, so a
## brief stop (turning around) barely zooms in.
@export var speed_sharpness: float = 3.0
## Speeds (px/s) that get walk_zoom and run_zoom. The target's own walk_speed and
## run_speed are used instead when it has them.
@export var walk_speed: float = 205.0
@export var run_speed: float = 430.0

@export_group("Movement tilt")
## Roll (degrees) at walk and at run speed, the way he moves (moving right, the view turns
## clockwise; negative values turn it the other way). Eased in and out at tilt_sharpness (1/s).
@export var walk_tilt: float = 0.12
@export var run_tilt: float = 0.3
@export var tilt_sharpness: float = 2.5

@export_group("Combat zoom")
## Share of the zoom given up at a full wind-up (0.08 = 8% wider), and how quickly (1/s)
## the view eases out during the wind-up and back afterwards.
@export var windup_zoom_out: float = 0.08
@export var windup_out_sharpness: float = 1.6
@export var windup_back_sharpness: float = 3.0
## Zoom pop on a swing: share of the zoom added at its peak (full strength), time to the
## peak, and total time back to normal (s).
@export var pop_zoom: float = 0.07
@export var pop_peak_time: float = 0.07
@export var pop_time: float = 0.5
## Pop strength for a quick swing (a heavy swing is 1).
@export_range(0.0, 1.0) var pop_quick_share: float = 0.4

@export_group("Showcase")
## A showcased moment (a kill cam, see [method set_showcase]): at full showcase the view
## is this much closer (0.22 = 22% more zoom) and pulled this share of the way from the
## target toward the showcased point.
@export var showcase_zoom: float = 0.22
@export_range(0.0, 1.0) var showcase_pull: float = 0.4

## Set by others each frame (e.g. Nav widening the view with speed): the zoom × this.
var zoom_scale: float = 1.0
## Set by others each frame (e.g. Nav while the dead hold him, so wiggling the mouse
## doesn't swing the view): the look-ahead × this, eased.
var look_scale: float = 1.0
var _look_scale: float = 1.0
var _user_zoom: float = 1.0
var _move_zoom: float = 1.38
var _zoom_velocity: float = 0.0
var _speed: float = 0.0
var _windup_bias: float = 0.0
var _pop_strength: float = 0.0
var _pop_elapsed: float = INF
var _showcase: float = 0.0
var _aim_reach: float = 0.0
var _showcase_point: Vector2 = Vector2.ZERO
var _tilt: float = 0.0  # degrees


func _ready() -> void:
	ignore_rotation = false  # the view rolls with the tilt


func _process(delta: float) -> void:
	_update_zoom(delta)
	_update_tilt(delta)
	if not get_tree().physics_interpolation:
		_follow(delta)


func _physics_process(delta: float) -> void:
	if get_tree().physics_interpolation:
		_follow(delta)


func _follow(delta: float) -> void:
	if target == null:
		return
	# Screen space, so moving the camera doesn't move the look-ahead point.
	var viewport_size: Vector2 = get_viewport_rect().size
	var from_center: Vector2 = get_viewport().get_mouse_position() - viewport_size * 0.5
	var reach: float = float(target.call(&"get_aim_reach")) if target.has_method(&"get_aim_reach") else 0.0
	_aim_reach = lerpf(_aim_reach, reach, 1.0 - exp(-6.0 * delta))
	var limit: Vector2 = max_look_ahead.lerp(aim_max_look_ahead, _aim_reach)
	_look_scale = lerpf(_look_scale, look_scale, 1.0 - exp(-look_scale_sharpness * delta))
	var ahead: Vector2 = (from_center * lerpf(look_ahead, aim_look_ahead, _aim_reach) / zoom.x).clamp(-limit, limit) * _look_scale
	var goal: Vector2 = _target_position() + target_offset + ahead
	if _showcase > 0.0:
		goal = goal.lerp(_showcase_point, showcase_pull * _showcase)
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))


func _target_position() -> Vector2:
	return target.get_visual_position() if target.has_method(&"get_visual_position") else target.global_position


## A quick zoom in and back out (about pop_time). [param strength] 1 = a heavy swing.
func zoom_pop(strength: float = 1.0) -> void:
	_pop_strength = strength
	_pop_elapsed = 0.0


## Showcases [param point] (world) by [param level] 0..1: zooms in by up to
## [member showcase_zoom] and pulls the view toward it. The caller eases the level in and
## out; 0 is the normal view.
func set_showcase(level: float, point: Vector2) -> void:
	_showcase = clampf(level, 0.0, 1.0)
	_showcase_point = point


## Jumps straight to the target, without easing (e.g. after a respawn).
func snap_to_target() -> void:
	if target != null:
		global_position = target.global_position + target_offset
		reset_smoothing()


func set_bounds(bounds: Rect2) -> void:
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)


func _update_zoom(delta: float) -> void:
	var zoom_input: float = Input.get_axis(&"ui_page_down", &"ui_page_up")
	if zoom_input != 0.0:
		_user_zoom = clampf(_user_zoom * pow(zoom_rate, zoom_input * delta * 2.0), min_zoom, max_zoom)
	var goal: float = _movement_zoom_goal(delta)
	var smooth_time: float = zoom_in_time if goal > _move_zoom else zoom_out_time
	_spring_zoom(goal, smooth_time, delta)
	var level: float = clampf(_user_zoom * _move_zoom * (1.0 + _combat_zoom(delta)) * (1.0 + showcase_zoom * _showcase)
		* zoom_scale, min_zoom, max_zoom)
	zoom = Vector2(level, level)


## Rolls the view toward the target's movement: up to walk_tilt at walk speed, run_tilt
## at run speed (its walk_speed and run_speed, if it has them).
func _update_tilt(delta: float) -> void:
	var goal: float = 0.0
	if target != null:
		var velocity: Variant = target.get(&"velocity")
		var vx: float = (velocity as Vector2).x if velocity is Vector2 else 0.0
		var walk: float = float(target.get(&"walk_speed")) if target.get(&"walk_speed") != null else walk_speed
		var run: float = float(target.get(&"run_speed")) if target.get(&"run_speed") != null else run_speed
		var speed: float = absf(vx)
		var amount: float = lerpf(0.0, walk_tilt, smoothstep(0.0, walk, speed)) if speed < walk \
			else lerpf(walk_tilt, run_tilt, clampf(inverse_lerp(walk, run, speed), 0.0, 1.0))
		goal = signf(vx) * amount
	_tilt = lerpf(_tilt, goal, 1.0 - exp(-tilt_sharpness * delta))
	rotation = deg_to_rad(_tilt)


## Wind-up ease-out plus the swing pop, as a share of the zoom.
func _combat_zoom(delta: float) -> float:
	var windup: Variant = target.get_windup() if target != null and target.has_method(&"get_windup") else 0.0
	var goal: float = -windup_zoom_out * float(windup)
	var sharpness: float = windup_out_sharpness if goal < _windup_bias else windup_back_sharpness
	_windup_bias = lerpf(_windup_bias, goal, 1.0 - exp(-sharpness * delta))
	var pop: float = 0.0
	if _pop_elapsed < pop_time:
		_pop_elapsed += delta
		var envelope: float = smoothstep(0.0, pop_peak_time, _pop_elapsed) 			* (1.0 - smoothstep(pop_peak_time, pop_time, _pop_elapsed))
		pop = pop_zoom * _pop_strength * envelope
	return _windup_bias + pop


## Critically damped spring toward goal (as in "smooth damp"): velocity carries over, so
## the zoom never pauses or snaps when the goal changes.
func _spring_zoom(goal: float, smooth_time: float, delta: float) -> void:
	var omega: float = 2.0 / maxf(smooth_time, 0.001)
	var x: float = omega * delta
	var decay: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: float = _move_zoom - goal
	var temp: float = (_zoom_velocity + omega * change) * delta
	_zoom_velocity = (_zoom_velocity - omega * temp) * decay
	_move_zoom = goal + (change + temp) * decay


func _movement_zoom_goal(delta: float) -> float:
	if target == null:
		return walk_zoom
	var velocity: Variant = target.get(&"velocity")
	var speed: float = absf((velocity as Vector2).x) if velocity is Vector2 else 0.0
	_speed = lerpf(_speed, speed, 1.0 - exp(-speed_sharpness * delta))
	var walk: float = float(target.get(&"walk_speed")) if target.get(&"walk_speed") != null else walk_speed
	var run: float = float(target.get(&"run_speed")) if target.get(&"run_speed") != null else run_speed
	# One continuous curve: still -> walk over 0..walk speed, walk -> run beyond it.
	if _speed < walk:
		return lerpf(still_zoom, walk_zoom, smoothstep(0.0, walk, _speed))
	return lerpf(walk_zoom, run_zoom, clampf(inverse_lerp(walk, run, _speed), 0.0, 1.0))
