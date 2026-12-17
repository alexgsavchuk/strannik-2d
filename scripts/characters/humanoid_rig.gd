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
## The body slammed into a surface (knocked into a wall, or a ragdoll part hitting the
## ground): [param at] on the surface, its [param normal], [param strength] 0..1.
signal impacted(at: Vector2, normal: Vector2, strength: float, draw_z: int)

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
## Hit reaction springs, in this order (see "Hit reactions").
enum Spring { TORSO, HEAD, ARM_BACK, ARM_FRONT, FOREARM_BACK, FOREARM_FRONT }
const HIT_FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")
const BLOOD_OVERLAY: Texture2D = preload("res://assets/effects/blood/blood_overlay.png")
## Blood splats for a severed neck (see [method show_decapitation]).
const STUMP_TEXTURES: Array[Texture2D] = [
	preload("res://assets/effects/blood/splat_1.png"), preload("res://assets/effects/blood/splat_2.png"),
	preload("res://assets/effects/blood/splat_3.png"), preload("res://assets/effects/blood/splat_4.png"),
	preload("res://assets/effects/blood/splat_5.png"),
]
## Soaks: a flat top edge with drips hanging off it, laid along the cut.
const CUT_TEXTURES: Array[Texture2D] = [
	preload("res://assets/effects/blood/soak_1.png"), preload("res://assets/effects/blood/soak_2.png"),
	preload("res://assets/effects/blood/soak_3.png"), preload("res://assets/effects/blood/soak_5.png"),
]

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
## Overall scale of the character (1 = the rig's own size). Strides scale with it, so
## feet stay planted; set it through [method PlayerController.set_body_size].
var size: float = 1.0
## Draws the rig as one canvas item (see [RigPainter]).
var painter: RigPainter
## The owner's gravity (px/s²), so free fall doesn't count as being shoved (hit reactions).
var gravity: float = 2400.0
## Knocked into the air by a hit: 0 = not, else the hit's strength (0..1), which sets how
## hard the knocked-back pose is; [member knock_direction] is the way it flies (world x
## sign). Set by the owner every tick. Replaces the raised jump/fall arms.
var knocked: float = 0.0
## Stops posing (a ragdoll moves the bones; see [Ragdoll]).
var frozen: bool = false
var knock_direction: float = 0.0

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
## In the air the arms go up overhead, elbows bent (flailing a little): an empty arm
## right away, an arm holding something as he falls. Vertical speeds (px/s, + = down)
## where a holding arm starts rising (a little before the apex) and is fully up.
@export var fall_arms_start_speed: float = -150.0
@export var fall_arms_full_speed: float = 650.0
## Raised poses: shoulder (0 = down, + = forward, PI = straight up) and elbow bend, rad.
@export var fall_arms_front: Vector2 = Vector2(2.6, 1.3)
@export var fall_arms_back: Vector2 = Vector2(2.85, 1.15)
## Smoothing (1/s) of raising the arms, and of dropping them on landing.
@export var fall_arms_in_rate: float = 8.0
@export var fall_arms_out_rate: float = 12.0
## Smoothing (1/s) of an empty arm going up on take-off.
@export var fall_arms_empty_in_rate: float = 12.0
## Flail: swing (rad) and speed (rad/s) of the arms while falling.
@export var fall_arms_flail: float = 0.07
@export var fall_arms_flail_speed: float = 9.0

@export_group("Knocked back")
## Flying from a hit, the body bends with the push (rad, at strength 0 and 1; pushed back,
## it bends back) and the arms reach out in front: shoulder (rad, PI/2 = straight ahead)
## per arm at strength 0 and 1, and elbow bend.
@export var knock_lean: Vector2 = Vector2(0.1, 0.3)
@export var knock_head: Vector2 = Vector2(0.06, 0.2)
@export var knock_front_arm: Vector2 = Vector2(1.1, 1.45)
@export var knock_back_arm: Vector2 = Vector2(0.9, 1.3)
@export var knock_elbow: Vector2 = Vector2(0.15, 0.3)
## Smoothing (1/s) into and out of the pose.
## Each knock picks its own arm pose: shoulder and elbow offsets up to these (rad) either
## way per arm, and the arms flail a little (swing in rad, speed range in rad/s).
@export var knock_arm_random: float = 0.45
@export var knock_elbow_random: float = 0.3
@export var knock_flail: float = 0.16
@export var knock_flail_speed: Vector2 = Vector2(9.0, 15.0)
@export var knock_in_rate: float = 16.0
@export var knock_out_rate: float = 7.0

@export_group("Hit reactions")
## Damped springs bend the body on top of the animation when hit: torso, head (whippier),
## upper arms and forearms (looser), as (stiffness 1/s², damping ratio).
@export var torso_spring: Vector2 = Vector2(170.0, 0.4)
@export var head_spring: Vector2 = Vector2(240.0, 0.3)
@export var arm_spring: Vector2 = Vector2(110.0, 0.28)
@export var forearm_spring: Vector2 = Vector2(150.0, 0.3)
## Kick (rad/s per unit of hit strength) given by a hit: the torso bends with the push,
## the head snaps (more for high hits), the arms fling the other way.
@export var hit_torso_kick: float = 7.0
@export var hit_head_kick: Vector2 = Vector2(5.0, 17.0)  # low hit, head hit
@export var hit_arm_kick: Vector2 = Vector2(8.0, 14.0)  # random range
@export var hit_forearm_kick: Vector2 = Vector2(5.0, 12.0)
## While reacting (after a hit, fading over react_time s), the springs also feel the
## body's own acceleration (sliding to a stop, hitting a wall, landing): rad/s² per
## px/s², forward/back and vertical. Accelerations are capped at react_max_accel.
@export var react_time: float = 1.6
@export var react_torso_gain: Vector2 = Vector2(0.018, 0.010)
@export var react_head_gain: Vector2 = Vector2(0.026, 0.016)
@export var react_arm_gain: Vector2 = Vector2(0.03, 0.012)
@export var react_max_accel: float = 12000.0
## White flash on a hit: color, how far toward it (1 = solid), and length (s).
@export var flash_color: Color = Color(1.0, 1.0, 1.0)
@export_range(0.0, 1.0) var flash_amount: float = 0.85
@export var flash_time: float = 0.15
## The running flash's length (s) and strength: flash_time and flash_amount unless flash()
## was given others.
var _flash_length: float = 0.15
var _flash_strength: float = 0.85

@export_group("Landing bounce")
## Squash of the whole sprite (share of its height) on the hardest landing; it springs
## back with a small stretch. 0 = off. Scales from the feet.
@export_range(0.0, 0.5) var bounce_squash: float = 0.12
## Spring stiffness (1/s²) and damping ratio (below 1 overshoots into a stretch).
@export var bounce_stiffness: float = 420.0
@export_range(0.05, 1.0) var bounce_damping: float = 0.35
## A stomp landing (notify_stomped): extra squash (share of height) at full strength, on
## top of the landing's, springing back up into a stretch; for stomp_spring_time s the
## spring is damped only stomp_damping (bouncier: a clearer stretch and settle).
@export_range(0.0, 0.5) var stomp_squash: float = 0.22
@export_range(0.05, 1.0) var stomp_damping: float = 0.2
@export var stomp_spring_time: float = 0.6

var _bones: Array[Bone2D] = []
## Each bone's global transform after the last pose and the one before (BONES order), so a
## ragdoll can start with the bones' motion (see get_bone_motion).
var _bones_now: Array[Transform2D] = []
var _bones_before: Array[Transform2D] = []
var _rest: PackedFloat32Array
## Each bone's position as set up (the rig only turns bones; a ragdoll moves them).
var _rest_positions: PackedVector2Array = []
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
var _fall_arms: PackedFloat32Array = [0.0, 0.0]  # Back, Front
var _knock: float = 0.0  # weight of the knocked-back pose
var _knock_strength: float = 0.0
var _knock_push: float = 0.0  # + = pushed the way it faces
## Per knock, per arm (back, front): shoulder offset, elbow offset, flail speed, flail phase.
var _knock_arms: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _knock_time: float = 0.0
var _land_time: float = INF
var _land_strength: float = 0.0
var _look: float = 0.0
var _squash: float = 0.0
var _squash_velocity: float = 0.0
var _springy: float = 0.0  # s left of the stomp's bouncier spring
var _arm_overrides: Dictionary = {}  # &"Front"/&"Back" -> [shoulder, elbow, wrist, weight]
var _walk_speed: float = 130.0
var _run_speed: float = 340.0
var _spring_x := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _spring_v := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _react: float = 0.0
var _last_velocity: Vector2 = Vector2.ZERO
var _skip_accel: int = 0
var _flash: float = 0.0
var _flash_material: ShaderMaterial
var _blood_tint: float = 0.0
var _blood_amount: float = 0.0
var _fade: float = 1.0

@onready var _player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	# The painter draws every part; the sprites themselves stay hidden under the Skeleton.
	$Skeleton.visible = false
	painter = RigPainter.new()
	painter.name = "Painter"
	painter.z_index = RigPainter.RIG_Z
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	_flash_material.set_shader_parameter(&"flash_color", flash_color)
	_flash_material.set_shader_parameter(&"blood_overlay", BLOOD_OVERLAY)
	_flash_material.set_shader_parameter(&"blood_seed", Vector2(randf(), randf()))
	painter.material = _flash_material
	add_child(painter)
	painter.setup(self)
	for bone_name: StringName in BONES:
		_bones.append(find_child(String(bone_name)) as Bone2D)
	_rest = _current_pose()
	_rest_positions.clear()
	for bone: Bone2D in _bones:
		_rest_positions.append(bone.position)
	_library = _player.get_animation_library(LIBRARY)
	for anim_name: StringName in _library.get_animation_list():
		_index_tracks(anim_name)
	_walk_speed = _meta(&"walk", &"speed", _walk_speed)
	_run_speed = _meta(&"run", &"speed", _run_speed)


## Call when the character runs into a wall: a little squash, like a soft landing.
## [param strength] 0..1.
func notify_bumped(strength: float) -> void:
	_squash_velocity += bounce_squash * 0.35 * clampf(strength, 0.0, 1.0) * sqrt(bounce_stiffness) * 1.4


## Call when a stomp lands, [param strength] 0..1: a deeper squash that springs back into a
## stretch (more the stronger the stomp).
func notify_stomped(strength: float) -> void:
	_squash_velocity += stomp_squash * clampf(strength, 0.0, 1.0) * sqrt(bounce_stiffness) * 1.4
	_springy = stomp_spring_time


## Call when the body slams into a surface (see [signal impacted]).
func notify_impact(at: Vector2, normal: Vector2, strength: float) -> void:
	impacted.emit(at, normal, clampf(strength, 0.0, 1.0), _draw_z())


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
	if frozen:
		return
	_update_facing()
	var pose: PackedFloat32Array = _ground_pose(delta)
	pose = _apply_air(pose, delta)
	_update_knock(delta)
	pose = _apply_fall_arms(pose, delta)
	pose = _apply_knocked(pose)
	pose = _apply_landing(pose, delta)
	pose[1] += torso_offset
	_apply_pose(pose)
	_apply_look(delta)
	_apply_arm_overrides()
	_apply_reactions(delta)
	posed.emit()
	_record_bones()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta / maxf(_flash_length, 0.001), 0.0)
		# Holds near full for a moment, then fades.
		_flash_material.set_shader_parameter(&"flash", smoothstep(0.0, 0.6, _flash) * _flash_strength)
	if _blood_amount > 0.0 or _blood_tint > 0.0:
		# Its own fade (and its owner's), so the shader can tell the faint swing trail apart.
		var fade: float = 1.0
		var node: Node = self
		while node is CanvasItem:
			fade *= (node as CanvasItem).modulate.a
			node = node.get_parent()
		if not is_equal_approx(fade, _fade):
			_fade = fade
			_flash_material.set_shader_parameter(&"fade", fade)


## Flashes the character white ([member flash_color]) for [member flash_time] at
## [member flash_amount], or for [param length] s at [param amount] when given (a
## level-up's softer, longer flash).
func flash(length: float = -1.0, amount: float = -1.0) -> void:
	_flash_length = length if length > 0.0 else flash_time
	_flash_strength = amount if amount >= 0.0 else flash_amount
	_flash = 1.0
	_flash_material.set_shader_parameter(&"flash", _flash_strength)


## Where its head turns from (the Head bone, at the neck), world: the point another
## character looks at to look it in the face, since looks are measured from there too.
func get_head_position() -> Vector2:
	return _bones[2].global_position


## Blood on the body (hit_flash.gdshader): [param tint] 0..1 reddens it, [param amount]
## 0..1 lays more and more blood blotches over it (body, gear and held items).
## Makes the head look cut off. Along each side of the cut, soaks (a flat top edge with
## drips) lie with their edge on the cut and drip away from it (down the chest; onto the
## head); around them, splats of varying size, turn and opacity (their solid middle is
## about a third of their width) spread the wound, some faint and wide, some small, dark
## and opaque. All are drawn by the painter like any part. [param color] multiplies the
## light-red painted textures.
func show_decapitation(color: Color = Color(0.5, 0.06, 0.06)) -> void:
	var torso: Bone2D = find_child("Torso") as Bone2D
	var head: Bone2D = find_child("Head") as Bone2D
	var dark: Color = color.darkened(0.3)
	if torso != null:
		var end: float = torso.get_length()
		# Wide, faint splats down the chest and shoulders.
		for i: int in 3:
			_add_stump(torso, STUMP_TEXTURES, Vector2(end - randf_range(10.0, 26.0), randf_range(-14.0, 14.0)),
					color, randf_range(80.0, 115.0), randf_range(0.3, 0.5), 123)
		# Mid splats around the neck.
		for i: int in 4:
			_add_stump(torso, STUMP_TEXTURES, Vector2(end - randf_range(0.0, 12.0), randf_range(-11.0, 11.0)),
					color, randf_range(50.0, 75.0), randf_range(0.55, 0.85), 124)
		# The cut: soaks dripping down the chest (texture down = the bone's -x), and small
		# dark splats right on it.
		_add_cut(torso, Vector2(end + 1.0, randf_range(-3.0, 3.0)), PI * 0.5, color, randf_range(28.0, 34.0), 0.95, 125)
		_add_cut(torso, Vector2(end - 1.0, randf_range(-6.0, 6.0)), PI * 0.5, dark, randf_range(20.0, 26.0), 0.7, 126)
		for i: int in 2:
			_add_stump(torso, STUMP_TEXTURES, Vector2(end - randf_range(-1.0, 4.0), randf_range(-8.0, 8.0)),
					dark, randf_range(34.0, 48.0), 1.0, 126)
	if head != null:
		# Kept near the cut (the head is small: bigger ones would cover the face).
		for i: int in 2:
			_add_stump(head, STUMP_TEXTURES, Vector2(randf_range(-2.0, 3.0), randf_range(-8.0, 8.0)),
					color, randf_range(30.0, 42.0), randf_range(0.35, 0.55), 124)
		# Dripping onto the head (texture down = the head bone's +x).
		_add_cut(head, Vector2(-2.0, randf_range(-2.0, 2.0)), -PI * 0.5, color, randf_range(20.0, 26.0), 0.9, 125)
		_add_stump(head, STUMP_TEXTURES, Vector2(randf_range(-3.0, 0.0), randf_range(-5.0, 5.0)),
				dark, randf_range(24.0, 32.0), 1.0, 126)


## One splat from [param textures], [param size] px wide, centred at [param at] in
## [param bone]'s frame, turned at random, at [param opacity] and z [param z] (over the
## torso, its gear (115) and the head (120)).
func _add_stump(bone: Bone2D, textures: Array[Texture2D], at: Vector2, color: Color, size: float,
		opacity: float, z: int) -> void:
	var sprite: Sprite2D = _stump_sprite(textures, color, size, opacity, z)
	sprite.position = at
	sprite.rotation = randf() * TAU
	bone.add_child(sprite)


## A soak with its flat top edge at [param at], drips pointing [param turn] (radians from the
## texture's down, in the bone's frame), slightly tilted.
func _add_cut(bone: Bone2D, at: Vector2, turn: float, color: Color, size: float, opacity: float, z: int) -> void:
	var sprite: Sprite2D = _stump_sprite(CUT_TEXTURES, color, size, opacity, z)
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() * 0.5, 0.0)
	sprite.position = at
	sprite.rotation = turn + randf_range(-0.15, 0.15)
	bone.add_child(sprite)


func _stump_sprite(textures: Array[Texture2D], color: Color, size: float, opacity: float, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "Stump"
	# Clipped to the body's outline by the painter (RigPainter overlays).
	sprite.set_meta(RigPainter.OVERLAY_META, true)
	sprite.texture = textures[randi() % textures.size()]
	sprite.flip_h = randf() < 0.5
	var scale_x: float = size / float(sprite.texture.get_width())
	sprite.scale = Vector2(scale_x, scale_x * randf_range(0.85, 1.15))
	sprite.self_modulate = Color(color, opacity)
	sprite.z_index = z
	return sprite


func set_blood(tint: float, amount: float) -> void:
	_blood_tint = clampf(tint, 0.0, 1.0)
	_blood_amount = clampf(amount, 0.0, 1.0)
	_flash_material.set_shader_parameter(&"blood_tint", _blood_tint)
	_flash_material.set_shader_parameter(&"blood_amount", _blood_amount)


func get_blood_amount() -> float:
	return _blood_amount


## Bends the body for a hit pushing along [param direction] (world, unit) with
## [param strength] 0..1, landing at [param point] (world): the torso goes with the push,
## the head snaps (harder the higher the hit), the arms fling the other way, the knees
## give. For a while after, the body also reacts to its own motion (see Hit reactions).
func react_to_hit(direction: Vector2, strength: float, point: Vector2) -> void:
	var s: float = clampf(strength, 0.0, 1.5)
	var push: float = direction.x * float(facing)  # + = pushed the way he faces
	var height: float = clampf((global_position.y - point.y) / (173.0 * size), 0.0, 1.0)
	var head_hit: float = smoothstep(0.6, 0.9, height)
	_spring_v[Spring.TORSO] += (push * hit_torso_kick + maxf(direction.y, 0.0) * 4.0) * s
	_spring_v[Spring.HEAD] += push * lerpf(hit_head_kick.x, hit_head_kick.y, head_hit) * s
	for i: int in [Spring.ARM_BACK, Spring.ARM_FRONT]:
		_spring_v[i] += -push * randf_range(hit_arm_kick.x, hit_arm_kick.y) * s
	for i: int in [Spring.FOREARM_BACK, Spring.FOREARM_FRONT]:
		_spring_v[i] += absf(push) * randf_range(hit_forearm_kick.x, hit_forearm_kick.y) * s
	notify_bumped(s * (0.7 + 0.5 * maxf(direction.y, 0.0)))
	_react = maxf(_react, 0.6 + 0.4 * minf(s, 1.0))
	# The knockback that comes with the hit is a shove, not something the body leans into.
	_skip_accel = 2


## Steps the hit reaction springs and adds them to the bones (after everything else).
func _apply_reactions(delta: float) -> void:
	var accel: Vector2 = (velocity - _last_velocity) / maxf(delta, 0.0001)
	_last_velocity = velocity
	if not on_floor:
		accel.y -= gravity  # falling freely isn't felt
	if _skip_accel > 0:
		_skip_accel -= 1
		accel = Vector2.ZERO
	accel = accel.limit_length(react_max_accel) * _react
	var forward: float = accel.x * float(facing)
	_react = maxf(_react - delta / maxf(react_time, 0.01), 0.0)
	# Inertia: speeding up forward leaves the upper body behind; stopping a fall (or being
	# pushed up) folds it forward.
	var forces := PackedFloat32Array([
		-forward * react_torso_gain.x - accel.y * react_torso_gain.y,
		-forward * react_head_gain.x - accel.y * react_head_gain.y,
		-forward * react_arm_gain.x + accel.y * react_arm_gain.y,
		-forward * react_arm_gain.x * 0.85 + accel.y * react_arm_gain.y,
		absf(forward) * react_arm_gain.x * 0.5, absf(forward) * react_arm_gain.x * 0.4,
	])
	var springs: Array[Vector2] = [torso_spring, head_spring, arm_spring, arm_spring, forearm_spring, forearm_spring]
	var limits: Array[Vector2] = [Vector2(-0.8, 0.8), Vector2(-1.1, 1.1), Vector2(-2.2, 2.2), Vector2(-2.2, 2.2),
		Vector2(-0.3, 1.6), Vector2(-0.3, 1.6)]
	var active: bool = false
	for i: int in _spring_x.size():
		var k: float = springs[i].x
		var c: float = 2.0 * springs[i].y * sqrt(k)
		_spring_v[i] += (forces[i] - k * _spring_x[i] - c * _spring_v[i]) * delta
		_spring_x[i] = clampf(_spring_x[i] + _spring_v[i] * delta, limits[i].x, limits[i].y)
		active = active or absf(_spring_x[i]) > 0.0005 or absf(_spring_v[i]) > 0.0005
	if not active:
		return
	# Torso and head: + leans forward. Arms: + swings forward (bone rotation the other way);
	# forearms: + bends the elbow.
	_bones[1].rotation += _spring_x[Spring.TORSO]
	_bones[2].rotation += _spring_x[Spring.HEAD]
	# Knocked back, the arms hold their reach in front: the springs only shake them a little.
	var arm_share: float = 1.0 - 0.9 * _knock
	_bones[BONES.find(&"UpperArmBack")].rotation -= _spring_x[Spring.ARM_BACK] * arm_share
	_bones[BONES.find(&"UpperArmFront")].rotation -= _spring_x[Spring.ARM_FRONT] * arm_share
	_bones[BONES.find(&"ForearmBack")].rotation -= _spring_x[Spring.FOREARM_BACK] * arm_share
	_bones[BONES.find(&"ForearmFront")].rotation -= _spring_x[Spring.FOREARM_FRONT] * arm_share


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


## How much the character is moving: x = stand (0) to moving (1), y = walk (0) to run (1).
func get_motion() -> Vector2:
	return Vector2(_move_weight, _run_weight)


func get_upper_arm_bone(side: StringName) -> Bone2D:
	return _bones[BONES.find(StringName("UpperArm" + side))]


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
		upper.rotation = _lerp_upper_arm(upper.rotation, float(o[0]), torso_world, weight)
		forearm.rotation = lerpf(forearm.rotation, -float(o[1]), weight)
		_bones[hand_index].rotation = lerpf(_bones[hand_index].rotation, _rest[hand_index] - float(o[2]), weight)


func _update_facing() -> void:
	var dx: float = look_target.x - global_position.x
	if absf(dx) > turn_dead_zone:
		facing = 1 if dx > 0.0 else -1
	_update_bounce(get_physics_process_delta_time())
	# Squash keeps roughly the same area: shorter and a little wider, from the feet.
	scale = Vector2(float(facing) * (1.0 + 0.5 * _squash), 1.0 - _squash) * size


## Damped spring: squash after a landing, overshoot into a slight stretch, settle.
func _update_bounce(delta: float) -> void:
	_springy = maxf(_springy - delta, 0.0)
	var damping: float = 2.0 * (stomp_damping if _springy > 0.0 else bounce_damping) * sqrt(bounce_stiffness)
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
		_phase = fposmod(_phase + speed * delta / (stride * size), 1.0)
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
	var ground: PackedFloat32Array = pose
	pose = _blend(pose, _sample(&"jump", t * _length(&"jump")), smoothstep(0.0, 1.0, _air))
	# The arms keep the ground pose; the falling arms raise them (one smooth motion).
	for i: int in range(3, 9):  # UpperArmBack .. HandFront
		pose[i] = ground[i]
	return pose


## Raises the arms in the air, from a jump or off a ledge. An empty arm (no arm
## override, so not holding anything) goes up as soon as he is airborne; a holding arm
## rises with the falling speed.
func _apply_fall_arms(pose: PackedFloat32Array, delta: float) -> PackedFloat32Array:
	var airborne: bool = not on_floor and (_air_time > air_grace or velocity.y < -50.0)
	var falling: float = smoothstep(fall_arms_start_speed, fall_arms_full_speed, velocity.y) if airborne else 0.0
	var torso: float = pose[0] + pose[1]
	var flail: float = sin(_idle_time * fall_arms_flail_speed) * fall_arms_flail
	for side: int in 2:
		var holding: bool = _arm_overrides.has(&"Back" if side == 0 else &"Front")
		var goal: float = (falling if holding else (1.0 if airborne else 0.0)) * (1.0 - _knock)
		# Eased follow, so there are no fixed-speed starts and stops.
		var rate: float = fall_arms_out_rate if goal < _fall_arms[side] 			else (fall_arms_in_rate if holding else fall_arms_empty_in_rate)
		_fall_arms[side] = lerpf(_fall_arms[side], goal, 1.0 - exp(-rate * delta))
		if _fall_arms[side] < 0.001:
			_fall_arms[side] = 0.0
			continue
		var w: float = _fall_arms[side]
		var raised: Vector2 = fall_arms_back if side == 0 else fall_arms_front
		var upper: int = 3 + side * 3
		var shoulder: float = raised.x + (flail if side == 0 else -flail)
		pose[upper] = _lerp_upper_arm(pose[upper], shoulder, torso, w)
		pose[upper + 1] = lerpf(pose[upper + 1], -raised.y, w)
	return pose


func _update_knock(delta: float) -> void:
	var goal: float = 1.0 if knocked > 0.0 else 0.0
	if knocked > 0.0 and _knock < 0.05:
		# A new knock: its own arm pose.
		for side: int in 2:
			_knock_arms[side] = Vector4(randf_range(-knock_arm_random, knock_arm_random),
				randf_range(-knock_elbow_random, knock_elbow_random),
				randf_range(knock_flail_speed.x, knock_flail_speed.y), randf() * TAU)
	_knock_time += delta
	if knocked > 0.0:
		_knock_strength = knocked
		if knock_direction != 0.0:
			_knock_push = knock_direction * float(facing)
	_knock = lerpf(_knock, goal, 1.0 - exp(-(knock_in_rate if goal > _knock else knock_out_rate) * delta))
	if _knock < 0.001:
		_knock = 0.0


## Knocked into the air: the body bends with the push (back, when pushed away from where
## it faces), head too, and both arms reach out in front, harder for a stronger hit.
func _apply_knocked(pose: PackedFloat32Array) -> PackedFloat32Array:
	if _knock <= 0.0:
		return pose
	var s: float = _knock_strength
	var w: float = smoothstep(0.0, 1.0, _knock)
	var push: float = _knock_push if _knock_push != 0.0 else -1.0
	pose[1] += push * lerpf(knock_lean.x, knock_lean.y, s) * w
	pose[2] += push * lerpf(knock_head.x, knock_head.y, s) * w
	var torso: float = pose[0] + pose[1]
	var elbow: float = lerpf(knock_elbow.x, knock_elbow.y, s)
	for side: int in 2:
		var upper: int = 3 + side * 3
		var arm: Vector2 = knock_back_arm if side == 0 else knock_front_arm
		var own: Vector4 = _knock_arms[side]
		var flail: float = sin(_knock_time * own.z + own.w) * knock_flail
		pose[upper] = _lerp_upper_arm(pose[upper], lerpf(arm.x, arm.y, s) + own.x + flail, torso, w)
		pose[upper + 1] = lerpf(pose[upper + 1], -maxf(elbow + own.y + flail * 0.6, 0.0), w)
	return pose


## How much an arm ([param side] &"Front" or &"Back") is raised for a jump or fall, 0..1.
func get_fall_arms(side: StringName) -> float:
	return _fall_arms[1 if side == &"Front" else 0]


## Blends an upper arm's rotation toward [param shoulder] (rig space, see
## [method set_arm_override]) by [param weight]. Goes through the front: an arm hanging
## behind him swings forward and up to a raised pose, never back over his head.
static func _lerp_upper_arm(rotation: float, shoulder: float, torso: float, weight: float) -> float:
	var current: float = wrapf(PI * 0.5 - rotation - torso, -PI * 0.5, PI * 1.5)
	var target: float = wrapf(shoulder, -PI * 0.5, PI * 1.5)
	return PI * 0.5 - lerpf(current, target, weight) - torso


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


## Every bone back as set up: its rest angle and its rest place (a ragdoll pulls the
## joints about), e.g. getting up from the dead. Also drops any held-item arm poses and
## torso turn (whoever set them sets them again next frame if still holding something).
func reset_to_rest() -> void:
	_arm_overrides.clear()
	torso_offset = 0.0
	for i: int in _bones.size():
		if i < _rest.size():
			_bones[i].rotation = _rest[i]
		if i < _rest_positions.size():
			_bones[i].position = _rest_positions[i]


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


func _record_bones() -> void:
	_bones_before = _bones_now
	var now: Array[Transform2D] = []
	for bone: Bone2D in _bones:
		now.append(bone.global_transform)
	_bones_now = now


## The bones (BONES order), their global transforms after the last pose, and after the
## pose before it: [Array[Bone2D], Array[Transform2D] now, Array[Transform2D] before]. The
## "before" list is empty if the rig has posed only once.
func get_bone_motion() -> Array:
	return [_bones, _bones_now, _bones_before]
