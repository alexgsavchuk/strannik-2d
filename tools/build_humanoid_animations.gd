extends SceneTree
## Bakes the humanoid animations (stand, walk, run, backtrack, jump, land) into
## res://resources/characters/humanoid_animations.tres, from the bone layout in
## res://scenes/characters/humanoid_rig.tscn.
##
## Run from the project folder:
##   godot --headless --path . -s res://tools/build_humanoid_animations.gd
##
## WARNING: this overwrites the library. Keyframes edited by hand in the Animation
## panel are lost when it runs; change the numbers below instead, or stop using this tool.
##
## Legs are posed with two-bone IK from foot paths: during a step the planted foot moves
## back at exactly the ground speed, so with the rig advancing walk/run by distance
## (see HumanoidRig) feet never slide. Angles: radians, screen space (+ = clockwise).
## For a limb hanging down, negative swings it forward (the rig faces +x).

const RIG := "res://scenes/characters/humanoid_rig.tscn"
const LIBRARY := "res://resources/characters/humanoid_animations.tres"
const CYCLE_KEYS := 32
## Foot angle relative to the shin that a swinging foot relaxes into (rad from
## perpendicular, + = toes pointing down a little), and how fully it relaxes mid-swing.
const SWING_FOOT_RELAXED := 0.35
const SWING_FOOT_RELAX := 0.55

## Gait tuning. stride: px per full cycle (two steps). speed: the matching movement speed
## (sets the clip length for previewing; in game the rig drives cycles by distance).
## duty: share of the cycle a foot is planted. lift: swing foot height. hip: hip height
## change from the rest pose (px, + = lower) and bob. Arms: swing amplitude, forward bias,
## elbow bend at the back and front of the swing; the forearm trails the upper arm by
## elbow_lag (share of a cycle) for follow-through.
const WALK := {
	"stride": 110.0, "speed": 180.0, "duty": 0.58, "direction": 1.0, "center": 1.0,
	"lift": 13.0, "lift_peak": 0.4, "swing_ease": 1.15,
	"heel_pitch": -0.32, "heel_share": 0.15, "toe_pitch": 0.6, "toe_share": 0.34, "swing_pitch": -0.15,
	"hip": 3.0, "bob": 3.0, "bob_sign": -1.0,
	"lean": 0.07, "lean_wave": 0.012, "head": -0.05,
	"arm_swing": 0.45, "arm_bias": 0.08, "elbow_back": 0.15, "elbow_front": 0.6, "arm_lag": 0.06,
	"elbow_lag": 0.07,
}
const RUN := {
	"stride": 200.0, "speed": 380.0, "duty": 0.3, "direction": 1.0, "center": 0.0,
	"lift": 22.0, "lift_peak": 0.5, "swing_ease": 1.2,
	"heel_pitch": -0.1, "heel_share": 0.1, "toe_pitch": 0.55, "toe_share": 0.4, "swing_pitch": 0.1,
	"hip": 7.0, "bob": 3.5, "bob_sign": 1.0,
	"lean": 0.26, "lean_wave": 0.03, "head": -0.2,
	"arm_swing": 0.62, "arm_bias": 0.05, "elbow_back": 1.1, "elbow_front": 1.4, "arm_lag": 0.05,
	"elbow_lag": 0.06,
}
const BACKTRACK := {
	"stride": 84.0, "speed": 145.0, "duty": 0.62, "direction": -1.0, "center": -1.0,
	"lift": 9.0, "lift_peak": 0.55, "swing_ease": 1.0,
	"heel_pitch": 0.3, "heel_share": 0.18, "toe_pitch": 0.25, "toe_share": 0.25, "swing_pitch": 0.18,
	"hip": 4.5, "bob": 1.8, "bob_sign": -1.0,
	"lean": -0.05, "lean_wave": 0.015, "head": 0.04,
	"arm_swing": 0.22, "arm_bias": 0.22, "elbow_back": 0.35, "elbow_front": 0.6, "arm_lag": 0.05,
	"elbow_lag": 0.05,
}
const CROUCH_WALK := {
	"stride": 76.0, "speed": 120.0, "duty": 0.62, "direction": 1.0, "center": 3.0,
	"lift": 9.0, "lift_peak": 0.45, "swing_ease": 1.0,
	"heel_pitch": -0.2, "heel_share": 0.15, "toe_pitch": 0.35, "toe_share": 0.3, "swing_pitch": -0.1,
	"hip": 18.0, "bob": 1.5, "bob_sign": -1.0,
	"lean": 0.28, "lean_wave": 0.02, "head": -0.22,
	"arm_swing": 0.2, "arm_bias": 0.3, "elbow_back": 0.6, "elbow_front": 0.85, "arm_lag": 0.05,
	"elbow_lag": 0.06,
}

var _paths: Dictionary = {}  # bone name -> NodePath from the rig root
var _rest: Dictionary = {}  # bone name -> rest rotation
var _hip_rest: Vector2
var _hip_joint: Dictionary = {}  # "Front"/"Back" -> thigh origin in hip space
var _thigh: Dictionary = {}
var _shin: Dictionary = {}
var _ankle_height: float  # ankle above the sole
var _heel_x: float  # heel and toe x relative to the ankle, foot flat
var _toe_x: float


func _initialize() -> void:
	_read_rig()
	var library: AnimationLibrary = load(LIBRARY) if ResourceLoader.exists(LIBRARY) else AnimationLibrary.new()
	for anim_name: StringName in library.get_animation_list():
		library.remove_animation(anim_name)
	library.add_animation(&"stand", _bake_stand())
	library.add_animation(&"walk", _bake_cycle(WALK))
	library.add_animation(&"run", _bake_cycle(RUN))
	library.add_animation(&"backtrack", _bake_cycle(BACKTRACK))
	library.add_animation(&"crouch", _bake_crouch())
	library.add_animation(&"crouch_walk", _bake_cycle(CROUCH_WALK))
	library.add_animation(&"jump", _bake_jump())
	library.add_animation(&"land", _bake_pose(_land_pose()))
	var err: int = ResourceSaver.save(library, LIBRARY)
	print("Saved %s (error %d)" % [LIBRARY, err])
	quit()


# --- Rig measurements --------------------------------------------------------

func _read_rig() -> void:
	var rig: Node2D = (load(RIG) as PackedScene).instantiate()
	for bone_name: StringName in HumanoidRig.BONES:
		var bone: Bone2D = rig.find_child(String(bone_name)) as Bone2D
		_paths[bone_name] = NodePath(String(rig.get_path_to(bone)))
		_rest[bone_name] = bone.rotation
	_hip_rest = (rig.find_child("Hip") as Bone2D).position
	for side: String in ["Front", "Back"]:
		var thigh: Bone2D = rig.find_child("Thigh" + side)
		var shin: Bone2D = rig.find_child("Shin" + side)
		var foot: Bone2D = rig.find_child("Foot" + side)
		_hip_joint[side] = thigh.position
		_thigh[side] = shin.position.length()
		_shin[side] = foot.position.length()
	var foot_sprite: Sprite2D = rig.find_child("FootFrontSprite")
	var bounds: Rect2 = _opaque_bounds(foot_sprite)
	_ankle_height = bounds.end.y
	_heel_x = bounds.position.x + 3.0
	_toe_x = bounds.end.x - 4.0
	print("ankle height %.1f, heel %.1f, toe %.1f, leg %.1f + %.1f" % [_ankle_height, _heel_x, _toe_x,
		_thigh["Front"], _shin["Front"]])
	rig.free()


## Opaque area of a sprite in its parent bone's space (the sprite is unrotated there).
func _opaque_bounds(sprite: Sprite2D) -> Rect2:
	var image: Image = sprite.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used: Rect2i = image.get_used_rect()
	var half: Vector2 = Vector2(image.get_size()) * 0.5
	return Rect2(sprite.position + Vector2(used.position) - half, Vector2(used.size))


# --- Poses -------------------------------------------------------------------
# A pose is a Dictionary: bone name -> local rotation, plus "hip" -> Vector2 position.

func _new_pose() -> Dictionary:
	var pose: Dictionary = _rest.duplicate()
	pose["hip"] = _hip_rest
	return pose


## Poses one leg so its ankle reaches [param ankle] (rig space) with the foot pitched by
## [param pitch] (+ = toe down). The knee always bends forward.
func _leg_ik(pose: Dictionary, side: String, ankle: Vector2, pitch: float) -> void:
	var hip_rotation: float = pose["Hip"]
	var joint: Vector2 = (pose["hip"] as Vector2) + (_hip_joint[side] as Vector2).rotated(hip_rotation)
	var l1: float = _thigh[side]
	var l2: float = _shin[side]
	var to_ankle: Vector2 = ankle - joint
	var reach: float = clampf(to_ankle.length(), absf(l1 - l2) + 0.5, l1 + l2 - 0.05)
	var aim: float = to_ankle.angle()
	var bend: float = acos(clampf((l1 * l1 + reach * reach - l2 * l2) / (2.0 * l1 * reach), -1.0, 1.0))
	var thigh_world: float = aim - bend
	var knee: Vector2 = joint + Vector2.from_angle(thigh_world) * l1
	var shin_world: float = (joint + to_ankle.normalized() * reach - knee).angle()
	shin_world = thigh_world + wrapf(shin_world - thigh_world, -PI, PI)
	pose["Thigh" + side] = thigh_world - hip_rotation
	pose["Shin" + side] = shin_world - thigh_world
	pose["Foot" + side] = pitch - shin_world


## Swings an arm: [param swing] + = forward, [param elbow] + = forearm bent forward/up.
func _arm(pose: Dictionary, side: String, swing: float, elbow: float, wrist: float = 0.0) -> void:
	var torso_world: float = float(pose["Hip"]) + float(pose["Torso"])
	pose["UpperArm" + side] = (PI * 0.5 - swing) - torso_world
	pose["Forearm" + side] = -elbow
	pose["Hand" + side] = float(_rest["Hand" + side]) - wrist


func _lean(pose: Dictionary, torso: float, head: float) -> void:
	pose["Torso"] = float(_rest["Torso"]) + torso
	pose["Head"] = float(_rest["Head"]) + head


## Ankle position for a flat foot with its ankle at x, rolled onto the heel or toe.
func _rolled_ankle(x: float, pitch: float, pivot_on_toe: bool) -> Vector2:
	var pivot: Vector2 = Vector2(x + (_toe_x if pivot_on_toe else _heel_x), 0.0)
	var arm: Vector2 = Vector2(x, -_ankle_height) - pivot
	return pivot + arm.rotated(pitch)


# --- Locomotion cycles -------------------------------------------------------

## Foot state for one leg at leg phase [param p] (0 = touch-down). Returns [ankle, pitch,
## swing progress] (swing progress is -1 while the foot is planted).
func _foot(gait: Dictionary, side: String, p: float) -> Array:
	var duty: float = gait["duty"]
	var dir: float = gait["direction"]
	var half: float = float(gait["stride"]) * duty * 0.5
	var center: float = float(_hip_joint[side].x) + _hip_rest.x + float(gait["center"])
	if p < duty:
		return _stance(gait, center, half, dir, p / duty) + [-1.0]
	var v: float = (p - duty) / (1.0 - duty)
	var start: Array = _stance(gait, center, half, dir, 1.0)
	var end: Array = _stance(gait, center, half, dir, 0.0)
	var eased: float = smoothstep(0.0, 1.0, pow(v, float(gait["swing_ease"])))
	var peak: float = gait["lift_peak"]
	var warped: float = 0.5 * v / peak if v < peak else 0.5 + 0.5 * (v - peak) / (1.0 - peak)
	var ankle: Vector2 = Vector2(
		lerpf((start[0] as Vector2).x, (end[0] as Vector2).x, eased),
		lerpf((start[0] as Vector2).y, (end[0] as Vector2).y, v) - float(gait["lift"]) * sin(PI * warped))
	var swing_pitch: float = gait["swing_pitch"]
	var pitch: float = lerpf(start[1], swing_pitch, smoothstep(0.0, 0.5, v)) if v < 0.5 \
		else lerpf(swing_pitch, end[1], smoothstep(0.5, 1.0, v))
	return [ankle, pitch, v]


func _stance(gait: Dictionary, center: float, half: float, dir: float, u: float) -> Array:
	var x: float = center + dir * half * (1.0 - 2.0 * u)
	var heel_share: float = gait["heel_share"]
	var toe_share: float = gait["toe_share"]
	var backward: bool = dir < 0.0
	if u < heel_share:
		# Touch-down: heel first going forward, toe first going backward.
		var pitch: float = lerpf(gait["heel_pitch"], 0.0, smoothstep(0.0, 1.0, u / heel_share))
		return [_rolled_ankle(x, pitch, backward), pitch]
	if u > 1.0 - toe_share:
		var pitch: float = lerpf(0.0, gait["toe_pitch"], smoothstep(0.0, 1.0, (u - 1.0 + toe_share) / toe_share))
		return [_rolled_ankle(x, pitch, true), pitch]
	return [Vector2(x, -_ankle_height), 0.0]


func _cycle_pose(gait: Dictionary, p: float) -> Dictionary:
	var pose: Dictionary = _new_pose()
	var duty: float = gait["duty"]
	# Two bobs per cycle, centered on mid-stance. Walk: highest there; run: lowest there.
	var wave: float = cos(TAU * 2.0 * (p - duty * 0.5))
	pose["hip"] = _hip_rest + Vector2(0.0, float(gait["hip"]) + float(gait["bob_sign"]) * float(gait["bob"]) * wave)
	_lean(pose, float(gait["lean"]) - float(gait["lean_wave"]) * wave * float(gait["bob_sign"]),
		float(gait["head"]) + 0.5 * float(gait["lean_wave"]) * wave)
	var front: Array = _foot(gait, "Front", fposmod(p, 1.0))
	var back: Array = _foot(gait, "Back", fposmod(p + 0.5, 1.0))
	_leg_ik(pose, "Front", front[0], front[1])
	_leg_ik(pose, "Back", back[0], back[1])
	_relax_swing_foot(pose, "Front", front[2])
	_relax_swing_foot(pose, "Back", back[2])
	# Arms swing against the legs: the back arm is forward when the front leg is.
	var dir: float = gait["direction"]
	var swing: float = cos(TAU * (p - float(gait["arm_lag"]))) * dir
	var trail: float = cos(TAU * (p - float(gait["arm_lag"]) - float(gait["elbow_lag"]))) * dir
	_swing_arm(pose, gait, "Back", swing, trail)
	_swing_arm(pose, gait, "Front", -swing, -trail)
	return pose


## [param trail] is the swing a moment earlier: the forearm and hand follow it.
## In the air, a foot follows its shin (a relaxed ankle) instead of keeping a ground angle,
## easing in after toe-off and back out before touch-down.
func _relax_swing_foot(pose: Dictionary, side: String, v: float) -> void:
	if v < 0.0:
		return
	var weight: float = pow(sin(PI * v), 0.7) * SWING_FOOT_RELAX
	pose["Foot" + side] = lerpf(pose["Foot" + side], -PI * 0.5 + SWING_FOOT_RELAXED, weight)


func _swing_arm(pose: Dictionary, gait: Dictionary, side: String, swing: float, trail: float) -> void:
	var forwardness: float = (trail + 1.0) * 0.5
	var elbow: float = lerpf(gait["elbow_back"], gait["elbow_front"], forwardness)
	_arm(pose, side, float(gait["arm_bias"]) + float(gait["arm_swing"]) * swing, elbow, 0.2 * trail)


func _bake_cycle(gait: Dictionary) -> Animation:
	var length: float = float(gait["stride"]) / float(gait["speed"])
	var anim: Animation = _new_animation(length, true)
	for i: int in CYCLE_KEYS + 1:
		var p: float = float(i) / CYCLE_KEYS
		_key_pose(anim, p * length, _cycle_pose(gait, p))
	anim.set_meta(&"stride", gait["stride"])
	anim.set_meta(&"speed", gait["speed"])
	_report_reach(gait)
	return anim


## Prints how far the IK had to stretch past the leg's length (should be ~0).
func _report_reach(gait: Dictionary) -> void:
	var worst: float = 0.0
	for i: int in 64:
		var p: float = i / 64.0
		var pose: Dictionary = _cycle_pose(gait, p)
		for side: String in ["Front", "Back"]:
			var foot: Array = _foot(gait, side, fposmod(p + (0.0 if side == "Front" else 0.5), 1.0))
			var joint: Vector2 = (pose["hip"] as Vector2) + (_hip_joint[side] as Vector2)
			var over: float = (foot[0] as Vector2).distance_to(joint) - _thigh[side] - _shin[side]
			if over > 0.5 and OS.get_environment("RIG_DEBUG") != "":
				print("    p %.2f %s over %.1f" % [p, side, over])
			worst = maxf(worst, over)
	print("  stride %.0f: worst overreach %.1f px" % [gait["stride"], worst])


# --- Stand, jump, land -------------------------------------------------------

func _bake_stand() -> Animation:
	var length: float = 3.6
	var anim: Animation = _new_animation(length, true)
	for i: int in CYCLE_KEYS + 1:
		var t: float = float(i) / CYCLE_KEYS
		var breath: float = sin(TAU * t)
		var sway: float = sin(TAU * t + 0.8)
		var pose: Dictionary = _new_pose()
		pose["hip"] = _hip_rest + Vector2(0.6 * sway, 2.5 + 0.8 * breath)
		_lean(pose, 0.04 + 0.012 * breath, -0.03 - 0.02 * breath)
		_leg_ik(pose, "Front", Vector2(_hip_joint["Front"].x - 8.0, -_ankle_height), 0.0)
		_leg_ik(pose, "Back", Vector2(_hip_joint["Back"].x + 9.0, -_ankle_height), 0.0)
		# Relaxed arms: hanging a little forward, elbows soft, each drifting on its own beat.
		_arm(pose, "Back", 0.2 + 0.03 * sway, 0.55 + 0.06 * breath, 0.25)
		_arm(pose, "Front", 0.04 - 0.03 * sin(TAU * t + 2.0), 0.4 + 0.05 * sin(TAU * t + 1.3), 0.2)
		_key_pose(anim, t * length, pose)
	return anim


func _bake_crouch() -> Animation:
	var length: float = 3.0
	var anim: Animation = _new_animation(length, true)
	for i: int in CYCLE_KEYS + 1:
		var t: float = float(i) / CYCLE_KEYS
		var breath: float = sin(TAU * t)
		var pose: Dictionary = _new_pose()
		pose["hip"] = _hip_rest + Vector2(2.0, 18.0 + 0.8 * breath)
		_lean(pose, 0.3 + 0.012 * breath, -0.24)
		_leg_ik(pose, "Front", Vector2(_hip_joint["Front"].x - 6.0, -_ankle_height), 0.0)
		_leg_ik(pose, "Back", Vector2(_hip_joint["Back"].x + 13.0, -_ankle_height), 0.0)
		_arm(pose, "Back", 0.4 + 0.02 * breath, 0.75, 0.2)
		_arm(pose, "Front", 0.18 - 0.02 * breath, 0.6, 0.2)
		_key_pose(anim, t * length, pose)
	return anim


## Air pose across the arc: 0 = take-off (rising fast), 0.5 = apex, 1 = falling fast.
func _bake_jump() -> Animation:
	var anim: Animation = _new_animation(1.0, false)
	var keys: Array = [[0.0, _jump_rise()], [0.5, _jump_apex()], [1.0, _jump_fall()]]
	for key: Array in keys:
		_key_pose(anim, key[0], key[1])
	return anim


func _air_leg(pose: Dictionary, side: String, offset: Vector2, pitch: float) -> void:
	var joint: Vector2 = (pose["hip"] as Vector2) + (_hip_joint[side] as Vector2)
	_leg_ik(pose, side, joint + offset, pitch)


func _jump_rise() -> Dictionary:
	var pose: Dictionary = _new_pose()
	_lean(pose, 0.1, -0.12)
	_air_leg(pose, "Front", Vector2(17.0, 30.0), 0.2)  # knee driven up
	_air_leg(pose, "Back", Vector2(-15.0, 47.0), 0.75)  # trailing, toe pointed
	_arm(pose, "Back", 1.5, 0.55, 0.2)
	_arm(pose, "Front", -0.55, 0.35, -0.1)
	return pose


func _jump_apex() -> Dictionary:
	var pose: Dictionary = _new_pose()
	_lean(pose, 0.04, -0.04)
	_air_leg(pose, "Front", Vector2(13.0, 33.0), 0.3)
	_air_leg(pose, "Back", Vector2(-4.0, 37.0), 0.55)  # tucked
	_arm(pose, "Back", 1.15, 0.6, 0.1)
	_arm(pose, "Front", 0.55, 0.7, 0.1)
	return pose


func _jump_fall() -> Dictionary:
	var pose: Dictionary = _new_pose()
	_lean(pose, -0.06, 0.12)
	_air_leg(pose, "Front", Vector2(11.0, 50.0), -0.1)  # reaching for the ground
	_air_leg(pose, "Back", Vector2(-9.0, 48.0), 0.25)
	_arm(pose, "Back", 2.1, 0.45, 0.3)  # arms up for balance
	_arm(pose, "Front", 1.45, 0.5, 0.3)
	return pose


func _land_pose() -> Dictionary:
	var pose: Dictionary = _new_pose()
	pose["hip"] = _hip_rest + Vector2(3.0, 17.0)
	_lean(pose, 0.38, -0.28)
	_leg_ik(pose, "Front", Vector2(_hip_joint["Front"].x - 3.0, -_ankle_height), 0.0)
	_leg_ik(pose, "Back", Vector2(_hip_joint["Back"].x + 14.0, -_ankle_height), 0.0)
	_arm(pose, "Back", 0.55, 0.7, 0.2)
	_arm(pose, "Front", 0.25, 0.55, 0.2)
	return pose


func _bake_pose(pose: Dictionary) -> Animation:
	var anim: Animation = _new_animation(0.1, false)
	_key_pose(anim, 0.0, pose)
	return anim


# --- Animation helpers -------------------------------------------------------

func _new_animation(length: float, looping: bool) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	for bone_name: StringName in HumanoidRig.BONES:
		_add_track(anim, NodePath(String(_paths[bone_name]) + ":rotation"))
	_add_track(anim, NodePath(String(_paths[&"Hip"]) + ":position"))
	return anim


func _add_track(anim: Animation, path: NodePath) -> void:
	var track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, path)
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
	anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	anim.track_set_interpolation_loop_wrap(track, true)


func _key_pose(anim: Animation, time: float, pose: Dictionary) -> void:
	for i: int in HumanoidRig.BONES.size():
		anim.track_insert_key(i, time, float(pose[HumanoidRig.BONES[i]]))
	anim.track_insert_key(HumanoidRig.BONES.size(), time, pose["hip"])
