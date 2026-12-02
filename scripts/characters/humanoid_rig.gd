class_name HumanoidRig
extends Node2D
## Drives the shared limb rig (Skeleton2D). Each frame it samples the humanoid animations,
## blends them by how the character moves, flips the rig to face [member look_target], and
## turns the chest and head toward it (mouse look).
##
## Walk, run and backtrack advance by distance moved, not by time, so planted feet don't
## slide at any speed. Each cycle stores its stride (px per cycle) as animation metadata.
## The owner (e.g. [PlayerController]) sets [member velocity], [member on_floor],
## [member crouching] and [member look_target] every physics frame and calls
## [method notify_landed]. All switches between clips fade by weights, never cut.

## Emitted every physics tick once the bones have their final pose.
signal posed
## A foot touched down while walking or running. [param at] is the point on the ground
## under it; [param strength] 0..1 grows with speed (about 0.4 walking, 1 running).
## [param draw_z] is the character's draw depth.
signal footstep(at: Vector2, strength: float, draw_z: int)
## The character landed. [param strength] 0.25..1 grows with the fall speed.
signal landed(at: Vector2, strength: float, draw_z: int)

const LIBRARY := &"humanoid"
## Order of the pose array: one rotation per bone, then the hip position (x, y).
const BONES: Array[StringName] = [
	&"Hip", &"Torso", &"Head",
	&"UpperArmBack", &"ForearmBack", &"HandBack",
	&"UpperArmFront", &"ForearmFront", &"HandFront",
	&"ThighBack", &"ShinBack", &"FootBack",
	&"ThighFront", &"ShinFront", &"FootFront",
]
const HIP_X := 15
const POSE_SIZE := 17

## Ground velocity of the character, px/s.
var velocity: Vector2 = Vector2.ZERO
var on_floor: bool = true
var crouching: bool = false
## Global point the character faces and looks at.
var look_target: Vector2 = Vector2.ZERO
## 1 = facing right, -1 = facing left.
var facing: int = 1
## Extra chest lean (rad, + = forward) on top of the animation, e.g. for sword swings.
var torso_offset: float = 0.0

@export_group("Facing and look")
## The cursor must be this far (px) past the character's center to turn around.
@export var turn_dead_zone: float = 6.0
## Share of the look angle taken by the chest; the head takes the rest.
@export_range(0.0, 1.0) var chest_share: float = 0.3
@export var chest_max_up: float = 0.2
@export var chest_max_down: float = 0.25
@export var head_max: float = 0.9
## How much of the animation's own head motion survives under the mouse look.
@export_range(0.0, 1.0) var head_animation_share: float = 0.35
## How quickly the look follows the cursor (1/s).
@export var look_sharpness: float = 16.0

@export_group("Blending")
## Speed (px/s) at which the legs are fully in the walk cycle; slower blends toward standing.
@export var stand_blend_speed: float = 70.0
## How quickly (1/s) the stand/move and walk/run weights follow the speed.
@export var move_blend_sharpness: float = 9.0
## Rate (1/s) of the forward/backtrack switch.
@export var direction_blend_rate: float = 6.0
## Rate (1/s) of crouching down and standing up.
@export var crouch_blend_rate: float = 6.0
## Air rates (1/s): into the jump pose, back to the ground pose.
@export var air_in_rate: float = 9.0
@export var air_out_rate: float = 10.0
## Time off the floor (s) before a fall counts as airborne (skips small steps down).
@export var air_grace: float = 0.08
## Vertical speed (px/s) mapped to the start and end of the jump animation.
@export var jump_rise_speed: float = 900.0
@export var jump_fall_speed: float = 900.0
@export var land_duration: float = 0.34
## Landing speed (px/s) that gives the deepest crouch.
@export var land_hard_speed: float = 1300.0

@export_group("Falling arms")
## While falling, both arms rise up and out (flailing a little). Downward speeds (px/s)
## where they start rising and where they're fully up.
@export var fall_arms_start_speed: float = 120.0
@export var fall_arms_full_speed: float = 650.0
## Raised poses: shoulder (0 = down, + = forward, PI = straight up) and elbow bend, rad.
@export var fall_arms_front: Vector2 = Vector2(1.7, 0.95)
@export var fall_arms_back: Vector2 = Vector2(3.4, 0.5)
## Rates (1/s) of raising the arms and dropping them on landing.
@export var fall_arms_in_rate: float = 4.0
@export var fall_arms_out_rate: float = 9.0
## Flail: swing (rad) and speed (rad/s) of the arms while falling.
@export var fall_arms_flail: float = 0.12
@export var fall_arms_flail_speed: float = 9.0

@export_group("Landing bounce")
## Squash of the whole sprite (share of its height) on the hardest landing; it springs
## back with a small stretch. 0 = off. Scales from the feet.
@export_range(0.0, 0.5) var bounce_squash: float = 0.12
## Spring stiffness (1/s²) and damping ratio (below 1 overshoots into a stretch).
@export var bounce_stiffness: float = 420.0
@export_range(0.05, 1.0) var bounce_damping: float = 0.35

var _bones: Array[Bone2D] = []
var _rest: PackedFloat32Array
var _library: AnimationLibrary
var _tracks: Dictionary = {}  # StringName -> PackedInt32Array (track per pose slot, -1 = none)
var _phase: float = 0.0
var _idle_time: float = 0.0
var _forward_blend: float = 1.0
var _move_weight: float = 0.0
var _run_weight: float = 0.0
var _crouch: float = 0.0
var _air: float = 0.0
var _air_time: float = 0.0
var _fall_arms: float = 0.0
var _land_time: float = INF
var _land_strength: float = 0.0
var _look: float = 0.0
var _squash: float = 0.0
var _squash_velocity: float = 0.0
var _arm_overrides: Dictionary = {}  # &"Front"/&"Back" -> [shoulder, elbow, wrist, weight]
var _walk_speed: float = 130.0
var _run_speed: float = 340.0

@onready var _player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	for bone_name: StringName in BONES:
		_bones.append(find_child(String(bone_name)) as Bone2D)
	_rest = _current_pose()
	_library = _player.get_animation_library(LIBRARY)
	for anim_name: StringName in _library.get_animation_list():
		_index_tracks(anim_name)
	_walk_speed = _meta(&"walk", &"speed", _walk_speed)
	_run_speed = _meta(&"run", &"speed", _run_speed)


## Call when the character runs into a wall: a little squash, like a soft landing.
## [param strength] 0..1.
func notify_bumped(strength: float) -> void:
	_squash_velocity += bounce_squash * 0.35 * clampf(strength, 0.0, 1.0) * sqrt(bounce_stiffness) * 1.4


## Call when the character touches down; [param impact_speed] is the downward speed in px/s.
func notify_landed(impact_speed: float) -> void:
	_land_time = 0.0
	_land_strength = clampf(impact_speed / land_hard_speed, 0.25, 1.0)
	landed.emit(global_position, _land_strength, _draw_z())
	_air_time = 0.0
	# Kick the spring so its first peak is about bounce_squash * strength.
	_squash_velocity += bounce_squash * _land_strength * sqrt(bounce_stiffness) * 1.4


# Posed on physics ticks, right after the owner moves (children run after their parent),
# so planted feet stay locked to the ground at any frame rate.
func _physics_process(delta: float) -> void:
	_update_facing()
	var pose: PackedFloat32Array = _ground_pose(delta)
	pose = _apply_air(pose, delta)
	pose = _apply_fall_arms(pose, delta)
	pose = _apply_landing(pose, delta)
	pose[1] += torso_offset
	_apply_pose(pose)
	_apply_look(delta)
	_apply_arm_overrides()
	posed.emit()


## Poses an arm on top of the animation (for weapons, shields, reaching). [param side] is
## &"Front" (near arm, right hand when facing right) or &"Back". [param shoulder]: angle
## of the upper arm in rig space, 0 = hanging down, + = swung forward (PI/2 points ahead,
## PI straight up, negative behind). [param elbow]: + bends the forearm forward/up.
## [param wrist]: + tips the hand forward. [param weight] 0..1 blends from the animation.
func set_arm_override(side: StringName, shoulder: float, elbow: float, wrist: float, weight: float) -> void:
	_arm_overrides[side] = [shoulder, elbow, wrist, clampf(weight, 0.0, 1.0)]


func clear_arm_override(side: StringName) -> void:
	_arm_overrides.erase(side)


## Smoothed look angle in rig space: 0 = straight ahead, negative = up, positive = down.
## An arm pointing at the look target has shoulder = PI/2 - get_aim_angle().
func get_aim_angle() -> float:
	return _look


func get_hand_bone(side: StringName) -> Bone2D:
	return _bones[BONES.find(StringName("Hand" + side))]


func _apply_arm_overrides() -> void:
	var torso_world: float = _bones[0].rotation + _bones[1].rotation
	for side: StringName in _arm_overrides:
		var o: Array = _arm_overrides[side]
		var weight: float = o[3]
		if weight <= 0.0:
			continue
		var upper: Bone2D = _bones[BONES.find(StringName("UpperArm" + side))]
		var forearm: Bone2D = _bones[BONES.find(StringName("Forearm" + side))]
		var hand_index: int = BONES.find(StringName("Hand" + side))
		upper.rotation = lerp_angle(upper.rotation, (PI * 0.5 - float(o[0])) - torso_world, weight)
		forearm.rotation = lerpf(forearm.rotation, -float(o[1]), weight)
		_bones[hand_index].rotation = lerpf(_bones[hand_index].rotation, _rest[hand_index] - float(o[2]), weight)


func _update_facing() -> void:
	var dx: float = look_target.x - global_position.x
	if absf(dx) > turn_dead_zone:
		facing = 1 if dx > 0.0 else -1
	_update_bounce(get_physics_process_delta_time())
	# Squash keeps roughly the same area: shorter and a little wider, from the feet.
	scale = Vector2(float(facing) * (1.0 + 0.5 * _squash), 1.0 - _squash)


## Damped spring: squash after a landing, overshoot into a slight stretch, settle.
func _update_bounce(delta: float) -> void:
	var damping: float = 2.0 * bounce_damping * sqrt(bounce_stiffness)
	_squash_velocity += (-bounce_stiffness * _squash - damping * _squash_velocity) * delta
	_squash += _squash_velocity * delta


func _ground_pose(delta: float) -> PackedFloat32Array:
	var forward_speed: float = velocity.x * float(facing)
	var speed: float = absf(velocity.x)
	var follow: float = 1.0 - exp(-move_blend_sharpness * delta)
	_forward_blend = move_toward(_forward_blend, 1.0 if forward_speed >= 0.0 else 0.0, direction_blend_rate * delta)
	_crouch = move_toward(_crouch, 1.0 if crouching else 0.0, crouch_blend_rate * delta)
	_move_weight = lerpf(_move_weight, clampf(speed / stand_blend_speed, 0.0, 1.0), follow)
	var run_target: float = 0.0 if crouching else clampf(inverse_lerp(_walk_speed, _run_speed, speed), 0.0, 1.0)
	_run_weight = lerpf(_run_weight, run_target, follow)
	var crouch: float = smoothstep(0.0, 1.0, _crouch)

	# Stride of the blended cycle, so cadence matches the distance covered.
	var forward_stride: float = lerpf(_meta(&"walk", &"stride", 90.0), _meta(&"run", &"stride", 180.0), _run_weight)
	var stride: float = lerpf(_meta(&"backtrack", &"stride", 70.0), forward_stride, _forward_blend)
	stride = lerpf(stride, _meta(&"crouch_walk", &"stride", 70.0), crouch)
	if on_floor:
		var previous: float = _phase
		_phase = fposmod(_phase + speed * delta / stride, 1.0)
		_check_footsteps(previous)
	_idle_time += delta

	var moving: PackedFloat32Array = _blend(_sample_cycle(&"walk"), _sample_cycle(&"run"), _run_weight)
	if _forward_blend < 1.0:
		moving = _blend(_sample_cycle(&"backtrack"), moving, _forward_blend)
	var idle: PackedFloat32Array = _sample(&"stand", fmod(_idle_time, _length(&"stand")))
	if crouch > 0.0:
		# Crouched backtracking plays the crouch walk in reverse.
		var crouch_length: float = _length(&"crouch_walk")
		var crouch_moving: PackedFloat32Array = _blend(_sample(&"crouch_walk", (1.0 - _phase) * crouch_length),
			_sample(&"crouch_walk", _phase * crouch_length), _forward_blend)
		moving = _blend(moving, crouch_moving, crouch)
		idle = _blend(idle, _sample(&"crouch", fmod(_idle_time, _length(&"crouch"))), crouch)
	return _blend(idle, moving, smoothstep(0.0, 1.0, _move_weight))


## The near foot touches down at cycle phase 0, the far foot at 0.5.
func _check_footsteps(previous: float) -> void:
	if _move_weight < 0.35:
		return
	var front_down: bool = _phase < previous  # wrapped past 0
	var back_down: bool = previous < 0.5 and _phase >= 0.5
	if not (front_down or back_down):
		return
	var foot: Bone2D = _bones[BONES.find(&"FootFront" if front_down else &"FootBack")]
	var strength: float = _move_weight * lerpf(0.4, 1.0, _run_weight) * lerpf(1.0, 0.6, _crouch)
	footstep.emit(Vector2(foot.global_position.x, global_position.y), strength, _draw_z())


func _draw_z() -> int:
	var parent: CanvasItem = get_parent() as CanvasItem
	return (parent.z_index if parent != null else 0) + z_index


func _apply_air(pose: PackedFloat32Array, delta: float) -> PackedFloat32Array:
	_air_time = 0.0 if on_floor else _air_time + delta
	var airborne: bool = not on_floor and (_air_time > air_grace or velocity.y < -50.0)
	_air = move_toward(_air, 1.0 if airborne else 0.0, (air_in_rate if airborne else air_out_rate) * delta)
	if _air <= 0.0:
		return pose
	var t: float = clampf(inverse_lerp(-jump_rise_speed, jump_fall_speed, velocity.y), 0.0, 1.0)
	return _blend(pose, _sample(&"jump", t * _length(&"jump")), smoothstep(0.0, 1.0, _air))


## Raises both arms while falling, from a jump or off a ledge.
func _apply_fall_arms(pose: PackedFloat32Array, delta: float) -> PackedFloat32Array:
	var goal: float = 0.0
	if not on_floor and _air_time > air_grace:
		goal = smoothstep(fall_arms_start_speed, fall_arms_full_speed, velocity.y)
	var rate: float = fall_arms_in_rate if goal > _fall_arms else fall_arms_out_rate
	_fall_arms = move_toward(_fall_arms, goal, rate * delta)
	if _fall_arms <= 0.0:
		return pose
	var w: float = smoothstep(0.0, 1.0, _fall_arms)
	var torso: float = pose[0] + pose[1]
	var flail: float = sin(_idle_time * fall_arms_flail_speed) * fall_arms_flail
	for side: int in 2:
		var raised: Vector2 = fall_arms_back if side == 0 else fall_arms_front
		var upper: int = 3 + side * 3
		var shoulder: float = raised.x + (flail if side == 0 else -flail)
		pose[upper] = lerp_angle(pose[upper], (PI * 0.5 - shoulder) - torso, w)
		pose[upper + 1] = lerpf(pose[upper + 1], -raised.y, w)
	return pose


func _apply_landing(pose: PackedFloat32Array, delta: float) -> PackedFloat32Array:
	if _land_time >= land_duration:
		return pose
	_land_time += delta
	var attack: float = 0.05
	var weight: float = _land_time / attack if _land_time < attack \
		else 1.0 - smoothstep(attack, land_duration, _land_time)
	return _blend(pose, _sample(&"land", 0.0), weight * _land_strength)


func _apply_pose(pose: PackedFloat32Array) -> void:
	for i: int in _bones.size():
		_bones[i].rotation = pose[i]
	_bones[0].position = Vector2(pose[HIP_X], pose[HIP_X + 1])


## Turns the chest and head toward the look target, on top of the animated pose.
func _apply_look(delta: float) -> void:
	var torso: Bone2D = _bones[1]
	var head: Bone2D = _bones[2]
	var to_target: Vector2 = look_target - head.global_position
	# Rig space: +x is where the character faces, +y is down.
	var angle: float = atan2(to_target.y, maxf(absf(to_target.x), 1.0))
	_look = lerp_angle(_look, angle, 1.0 - exp(-look_sharpness * delta))
	var chest: float = clampf(_look * chest_share, -chest_max_up, chest_max_down)
	torso.rotation += chest
	# The head turns to the full look angle, measured against the chest's current tilt.
	var chest_tilt: float = _bones[0].rotation + torso.rotation - _rest[1]
	var animated_head: float = head.rotation - _rest[2]
	head.rotation = _rest[2] + clampf(_look - chest_tilt, -head_max, head_max) \
		+ animated_head * head_animation_share


func _sample_cycle(anim_name: StringName) -> PackedFloat32Array:
	return _sample(anim_name, _phase * _length(anim_name))


func _sample(anim_name: StringName, time: float) -> PackedFloat32Array:
	var pose: PackedFloat32Array = _rest.duplicate()
	if not _tracks.has(anim_name):
		return pose
	var anim: Animation = _library.get_animation(anim_name)
	var tracks: PackedInt32Array = _tracks[anim_name]
	for i: int in BONES.size():
		if tracks[i] >= 0:
			pose[i] = anim.value_track_interpolate(tracks[i], time)
	if tracks[HIP_X] >= 0:
		var hip: Vector2 = anim.value_track_interpolate(tracks[HIP_X], time)
		pose[HIP_X] = hip.x
		pose[HIP_X + 1] = hip.y
	return pose


func _blend(a: PackedFloat32Array, b: PackedFloat32Array, weight: float) -> PackedFloat32Array:
	if weight <= 0.0:
		return a
	if weight >= 1.0:
		return b
	var out: PackedFloat32Array = a.duplicate()
	for i: int in POSE_SIZE:
		out[i] = lerpf(a[i], b[i], weight)
	return out


func _current_pose() -> PackedFloat32Array:
	var pose := PackedFloat32Array()
	pose.resize(POSE_SIZE)
	for i: int in _bones.size():
		pose[i] = _bones[i].rotation
	pose[HIP_X] = _bones[0].position.x
	pose[HIP_X + 1] = _bones[0].position.y
	return pose


## Finds, for each pose slot, the animation track that drives it.
func _index_tracks(anim_name: StringName) -> void:
	var anim: Animation = _library.get_animation(anim_name)
	var tracks := PackedInt32Array()
	tracks.resize(HIP_X + 1)
	tracks.fill(-1)
	for t: int in anim.get_track_count():
		var path: NodePath = anim.track_get_path(t)
		var bone_name: StringName = path.get_name(path.get_name_count() - 1)
		var property: StringName = path.get_concatenated_subnames()
		var slot: int = BONES.find(bone_name)
		if slot < 0:
			continue
		if property == &"rotation":
			tracks[slot] = t
		elif property == &"position" and slot == 0:
			tracks[HIP_X] = t
	_tracks[anim_name] = tracks


func _length(anim_name: StringName) -> float:
	return _library.get_animation(anim_name).length if _library.has_animation(anim_name) else 1.0


func _meta(anim_name: StringName, key: StringName, fallback: float) -> float:
	if not _library.has_animation(anim_name):
		return fallback
	return float(_library.get_animation(anim_name).get_meta(key, fallback))
