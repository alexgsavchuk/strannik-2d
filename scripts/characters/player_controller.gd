class_name PlayerController
extends CharacterBody2D
## Moves the player (walk, run, backtrack, crouch, jump) and feeds the limb rig. The character
## always faces the mouse; moving away from it backtracks at a slower speed.
##
## Walking is the default; holding run runs; holding crouch crouches.
## Actions: move_left, move_right, jump, run, crouch (see [InputDefaults]).

signal fell_out_of_world

@export_group("Ground")
@export var walk_speed: float = 180.0
## Speed while holding the run action.
@export var run_speed: float = 380.0
## Speed when moving away from where the character faces.
@export var backtrack_speed: float = 145.0
## Speed while crouching, either way.
@export var crouch_speed: float = 120.0
## Collision height while crouching (standing: the Body shape's own height).
@export var crouch_height: float = 125.0
@export var ground_acceleration: float = 2200.0
@export var ground_friction: float = 2600.0
## Running into a wall bounces the character back: the speed (px/s) that counts as
## running into it, the bounce back speed, a small hop (px/s), and how long (s) input
## is ignored while bouncing.
@export var wall_bounce_min_speed: float = 300.0
@export var wall_bounce_speed: float = 130.0
@export var wall_bounce_hop: float = 110.0
@export var wall_bounce_lock: float = 0.14

@export_group("Air")
@export var gravity: float = 2400.0
## Take-off speed; 890 px/s with 2400 gravity peaks about 165 px up (2.5 tiles).
@export var jump_speed: float = 890.0
## Releasing jump early cuts the rising speed to this share, for short hops.
@export_range(0.0, 1.0) var jump_cut: float = 0.45
@export var air_acceleration: float = 1500.0
@export var max_fall_speed: float = 1500.0
## Jump still works this long (s) after running off a ledge.
@export var coyote_time: float = 0.1
## A jump pressed this long (s) before landing still happens.
@export var jump_buffer: float = 0.12

## How far below this y (global) counts as falling out of the world. Set by the level.
var kill_y: float = INF

var _coyote: float = 0.0
var _buffer: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _bounce_lock: float = 0.0
var _crouching: bool = false
## Position before this physics tick's move, for drawing between ticks.
var _previous_position: Vector2
var _stand_height: float

@onready var rig: HumanoidRig = $Rig
@onready var _body: CollisionShape2D = $Body
@onready var _combat: PlayerCombat = get_node_or_null(^"Combat")


func _ready() -> void:
	InputDefaults.ensure()
	# A private copy, so resizing it never touches other instances of the scene.
	_body.shape = _body.shape.duplicate()
	_stand_height = (_body.shape as CapsuleShape2D).height
	_previous_position = global_position


# Physics runs at a fixed rate (60 Hz), slower than many screens refresh. Unless Godot's
# own physics interpolation is on, draw the rig where the body is between two ticks, so
# the character and the camera that follows him glide instead of stepping.
func _process(_delta: float) -> void:
	rig.position = get_visual_position() - global_position


## How far a melee swing is wound up (0..1); see [method PlayerCombat.get_windup].
func get_windup() -> float:
	return _combat.get_windup() if _combat != null else 0.0


## Where the character is drawn this frame. Cameras should follow this, not global_position.
func get_visual_position() -> Vector2:
	if get_tree().physics_interpolation:
		return global_position  # Godot interpolates the drawing itself.
	return _previous_position.lerp(global_position, Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	var look: Vector2 = get_look_point()
	var input: float = Input.get_axis(&"move_left", &"move_right")

	_update_crouch()
	var target_speed: float = 0.0
	if input != 0.0:
		var backward: bool = signf(input) != float(rig.facing)
		if _crouching:
			target_speed = crouch_speed
		elif backward:
			target_speed = backtrack_speed
		elif Input.is_action_pressed(&"run") and not (_combat != null and _combat.is_slowing()):
			target_speed = run_speed
		else:
			target_speed = walk_speed
	var target: float = input * target_speed
	var rate: float
	if is_on_floor():
		rate = ground_acceleration if input != 0.0 else ground_friction
	else:
		rate = air_acceleration
	if _bounce_lock > 0.0:
		# Bouncing off a wall: carried back, not steered.
		_bounce_lock -= delta
	else:
		velocity.x = move_toward(velocity.x, target, rate * delta)

	_update_jump(delta)
	_previous_position = global_position
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	if velocity.y > 0.0:
		_fall_speed = velocity.y
	var speed_before: float = velocity.x
	move_and_slide()
	_check_wall_bounce(speed_before)

	var landed: bool = is_on_floor() and not _was_on_floor
	if landed:
		rig.notify_landed(_fall_speed)
	_was_on_floor = is_on_floor()
	if is_on_floor():
		_fall_speed = 0.0
		_update_depth()

	rig.velocity = get_real_velocity() if is_on_floor() else velocity
	rig.on_floor = is_on_floor()
	rig.crouching = _crouching
	rig.look_target = look

	if global_position.y > kill_y:
		fell_out_of_world.emit()


func _check_wall_bounce(speed_before: float) -> void:
	if _bounce_lock > 0.0 or absf(speed_before) < wall_bounce_min_speed or not is_on_wall():
		return
	var normal: Vector2 = get_wall_normal()
	if normal.x * speed_before >= 0.0:
		return  # not moving into it
	velocity.x = signf(normal.x) * wall_bounce_speed
	if is_on_floor():
		velocity.y = -wall_bounce_hop
	_bounce_lock = wall_bounce_lock
	rig.notify_bumped(absf(speed_before) / run_speed)


## Draws the character at the depth of what he stands on (see GeneratedWorld.FAR_MESA_Z):
## on a background mesa he's behind everything nearer. Kept while airborne.
func _update_depth() -> void:
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision2D = get_slide_collision(i)
		if hit.get_normal().y < -0.7:
			var surface: Object = hit.get_collider()
			z_index = int(surface.get_meta(&"stand_z", 0)) if surface != null else 0
			return


func _update_crouch() -> void:
	var wants: bool = Input.is_action_pressed(&"crouch") and is_on_floor()
	if wants == _crouching or (not wants and not _can_stand()):
		return
	_crouching = wants
	var height: float = crouch_height if _crouching else _stand_height
	(_body.shape as CapsuleShape2D).height = height
	_body.position.y = -height * 0.5


## True if there's headroom to stand: the crouched capsule could move up by the
## height difference. One-way platforms overhead don't block it.
func _can_stand() -> bool:
	return not test_move(global_transform, Vector2(0.0, crouch_height - _stand_height))


func _update_jump(delta: float) -> void:
	_coyote = coyote_time if is_on_floor() else maxf(_coyote - delta, 0.0)
	_buffer = jump_buffer if Input.is_action_just_pressed(&"jump") else maxf(_buffer - delta, 0.0)
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = -jump_speed
		_buffer = 0.0
		_coyote = 0.0
	elif velocity.y < -jump_speed * jump_cut and not Input.is_action_pressed(&"jump"):
		velocity.y = -jump_speed * jump_cut


## Global point the character faces and looks at: the mouse cursor.
func get_look_point() -> Vector2:
	return get_global_mouse_position()


## Places the player standing at [param point] (global), at rest.
func spawn_at(point: Vector2) -> void:
	global_position = point
	_previous_position = point
	velocity = Vector2.ZERO
	z_index = 0
	reset_physics_interpolation()
	_was_on_floor = true
	_fall_speed = 0.0
