class_name PlayerCombat
extends Node
## The quick belt (number keys), drawing items from the backpack and putting them back,
## melee swings and blocking. Poses the arms through [method HumanoidRig.set_arm_override];
## sits before the Rig node so its poses land on the same physics tick.
##
## Actions: quick_slot_1 … quick_slot_10 (keys 1–9, 0), attack (left mouse), block (right
## mouse). See [InputDefaults].
##
## Arm poses are Vector3(shoulder, elbow, wrist) in radians (see set_arm_override).
## Shoulder angles marked "relative to the aim" add to PI/2 - aim, which points at the cursor.

## A swing started (for hit detection, sound and stamina later).
signal swing_started(weapon: MeleeWeapon, heavy: bool)
signal item_drawn(item: HandItem)
signal item_stowed(item: HandItem)

enum Task { NONE, DRAW, STOW }
enum Attack { NONE, WINDUP, PREP, SWING, RECOVER }

## Index 0 = key 1 … index 9 = key 0. Empty slots do nothing.
@export var quick_belt: Array[HandItem] = []

@export_group("Backpack")
## Time (s) to draw or put away an item.
@export var draw_time: float = 0.5
## Share of draw_time at which the hand is in the backpack (the item appears or vanishes).
@export_range(0.1, 0.9) var reach_share: float = 0.45
## Arm pose with the hand in the backpack: up over the head, reaching back into its top.
## The arm sweeps forward and up to get there.
@export var reach_pose: Vector3 = Vector3(3.5, 0.9, 0.3)
## An empty hand's pose at the start of a draw and the end of a stow (arm hanging).
@export var hang_pose: Vector3 = Vector3(0.1, 0.25, 0.0)
## Draw order of an item while it is still in or near the pack (behind it).
@export var in_pack_z: int = 62

@export_group("Feel")
## Time (s) to raise the shield, and to lower it.
@export var block_raise_time: float = 0.08
## Time (s) a quick click takes to cock the sword back before swinging.
@export var quick_prep_time: float = 0.06
## Chest lean (rad) at full wind-up (negative = back) and at the end of a heavy swing.
@export var heavy_windup_lean: float = -0.14
@export var heavy_swing_lean: float = 0.3
@export var quick_swing_lean: float = 0.1
## An attack pressed this long (s) before a swing can start still happens (e.g. clicking
## again while the last swing recovers).
@export var attack_buffer_time: float = 0.25

## Per-hand state: what is held, its sprite, and any draw/stow in progress.
class HandState:
	var side: StringName
	var item: HandItem
	var sprite: Sprite2D
	var task: Task = Task.NONE
	var task_item: HandItem
	var task_time: float = 0.0
	## Drawn once the current stow finishes (swapping items in one hand).
	var queued: HandItem
	## The pose and weight sent to the rig last tick.
	var pose: Vector3 = Vector3.ZERO
	var weight: float = 0.0

var _hands: Dictionary = {}  # HandItem.Hand -> HandState
var _attack: Attack = Attack.NONE
var _attack_time: float = 0.0
var _hold_time: float = 0.0
var _heavy: bool = false
var _windup_from: Vector3
var _windup_from_weight: float = 0.0
var _swing_from: Vector3
var _swing_end: Vector3
var _torso_from: float = 0.0
var _block: float = 0.0
var _attack_buffer: float = 0.0

@onready var _rig: HumanoidRig = get_node(^"../Rig")


func _ready() -> void:
	InputDefaults.ensure()
	_rig.posed.connect(_on_rig_posed)
	for hand: HandItem.Hand in [HandItem.Hand.MAIN, HandItem.Hand.OFF]:
		var state := HandState.new()
		state.side = &"Front" if hand == HandItem.Hand.MAIN else &"Back"
		_hands[hand] = state


## True while blocking or winding up a heavy swing: the owner shouldn't let the
## character run.
func is_slowing() -> bool:
	return _block > 0.5 or (_attack == Attack.WINDUP and _weapon() != null and _hold_time > _weapon().hold_threshold)


## How far a swing is wound up: 0 when not winding up, rising to 1 at a full heavy
## wind-up (heavy_charge_time). The camera eases out with it.
func get_windup() -> float:
	var weapon: MeleeWeapon = _weapon()
	if _attack != Attack.WINDUP or weapon == null:
		return 0.0
	return clampf(_hold_time / maxf(weapon.heavy_charge_time, 0.001), 0.0, 1.0)


func get_held(hand: HandItem.Hand) -> HandItem:
	return (_hands[hand] as HandState).item


func _unhandled_input(event: InputEvent) -> void:
	for i: int in 10:
		if event.is_action_pressed(StringName("quick_slot_%d" % (i + 1))):
			_use_slot(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"attack"):
		_attack_buffer = attack_buffer_time


func _physics_process(delta: float) -> void:
	var aim_center: float = PI * 0.5 - _rig.get_aim_angle()
	var main: HandState = _hands[HandItem.Hand.MAIN]
	var off: HandState = _hands[HandItem.Hand.OFF]
	_update_block(delta, main, off)
	if _attack_buffer > 0.0:
		_attack_buffer -= delta
		if _start_windup():
			_attack_buffer = 0.0
	var torso: float = 0.0
	for state: HandState in [main, off]:
		_update_task(state, delta)
	# Off hand: carry, or the shield raised toward the cursor.
	if not _pose_task(off):
		if off.item != null:
			_pose_carry(off, aim_center)
			if off.item is Shield and _block > 0.0:
				var shield: Shield = off.item
				var raised := Vector3(aim_center + shield.block_pose.x, shield.block_pose.y, shield.block_pose.z)
				var e: float = smoothstep(0.0, 1.0, _block)
				off.pose = off.pose.lerp(raised, e)
				off.weight = lerpf(off.weight, 1.0, e)
			_update_shield_sprite(off)
	# Main hand: carry or swings.
	if not _pose_task(main):
		if main.item != null:
			_pose_carry(main, aim_center)
			if _attack != Attack.NONE:
				torso = _pose_attack(main, aim_center, delta)
	for state: HandState in [main, off]:
		if state.weight > 0.0:
			_rig.set_arm_override(state.side, state.pose.x, state.pose.y, state.pose.z, state.weight)
		else:
			_rig.clear_arm_override(state.side)
	_rig.torso_offset = torso


# --- Quick belt, drawing and stowing ------------------------------------------

func _use_slot(index: int) -> void:
	if index >= quick_belt.size() or quick_belt[index] == null:
		return
	var item: HandItem = quick_belt[index]
	var state: HandState = _hands[item.hand]
	if state.task != Task.NONE or (item.hand == HandItem.Hand.MAIN and _attack != Attack.NONE):
		return
	if state.item == item:
		_begin_task(state, Task.STOW, item)
	elif state.item != null:
		state.queued = item
		_begin_task(state, Task.STOW, state.item)
	else:
		_begin_task(state, Task.DRAW, item)


func _begin_task(state: HandState, task: Task, item: HandItem) -> void:
	state.task = task
	state.task_item = item
	state.task_time = 0.0


func _update_task(state: HandState, delta: float) -> void:
	if state.task == Task.NONE:
		return
	var before: float = state.task_time / draw_time
	state.task_time += delta
	var progress: float = state.task_time / draw_time
	# The moment the hand is in the pack: the item appears or vanishes.
	if before < reach_share and progress >= reach_share:
		if state.task == Task.DRAW:
			state.item = state.task_item
			_show_sprite(state)
		else:
			state.item = null
			_hide_sprite(state)
			item_stowed.emit(state.task_item)
	if progress >= 1.0:
		var finished: Task = state.task
		state.task = Task.NONE
		if finished == Task.DRAW:
			item_drawn.emit(state.item)
		elif state.queued != null:
			var next: HandItem = state.queued
			state.queued = null
			_begin_task(state, Task.DRAW, next)


## Poses an arm reaching over the shoulder into the backpack and back. False if idle.
func _pose_task(state: HandState) -> bool:
	if state.task == Task.NONE:
		return false
	var progress: float = clampf(state.task_time / draw_time, 0.0, 1.0)
	var item: HandItem = state.task_item
	var carry_weight: float = 1.0 - item.carry_arm_swing
	if progress < reach_share:
		var k: float = smoothstep(0.0, 1.0, progress / reach_share)
		if state.task == Task.DRAW:
			state.pose = hang_pose.lerp(reach_pose, k)
			state.weight = smoothstep(0.0, 0.3, progress / reach_share)
		else:
			state.pose = _carry_pose(item, PI * 0.5 - _rig.get_aim_angle()).lerp(reach_pose, k)
			state.weight = lerpf(carry_weight, 1.0, k)
			if state.sprite != null and k > 0.6:
				state.sprite.z_index = in_pack_z
	else:
		var k: float = smoothstep(0.0, 1.0, (progress - reach_share) / (1.0 - reach_share))
		if state.task == Task.DRAW:
			state.pose = reach_pose.lerp(_carry_pose(item, PI * 0.5 - _rig.get_aim_angle()), k)
			state.weight = lerpf(1.0, carry_weight, k)
			if state.sprite != null:
				state.sprite.z_index = in_pack_z if k < 0.35 else _item_z(state)
		else:
			state.pose = reach_pose.lerp(hang_pose, k)
			state.weight = 1.0 - smoothstep(0.7, 1.0, k)
	return true


func _carry_pose(item: HandItem, aim_center: float) -> Vector3:
	# Carried items follow the aim a little.
	return item.carry_pose + Vector3((aim_center - PI * 0.5) * 0.3, 0.0, 0.0)


func _pose_carry(state: HandState, aim_center: float) -> void:
	state.pose = _carry_pose(state.item, aim_center)
	state.weight = 1.0 - state.item.carry_arm_swing


func _show_sprite(state: HandState) -> void:
	_hide_sprite(state)
	var sprite := Sprite2D.new()
	sprite.name = "Held_" + state.side
	_rig.get_hand_bone(state.side).add_child(sprite)
	state.sprite = sprite
	_place_sprite(state, false)
	sprite.z_index = in_pack_z


func _hide_sprite(state: HandState) -> void:
	if state.sprite != null:
		state.sprite.queue_free()
		state.sprite = null


func _place_sprite(state: HandState, blocking: bool) -> void:
	var item: HandItem = state.item
	if item is Shield and blocking:
		var shield: Shield = item
		state.sprite.texture = shield.block_texture
		state.sprite.position = shield.block_position
		state.sprite.rotation_degrees = shield.block_rotation_degrees
		state.sprite.scale = shield.block_scale
	else:
		state.sprite.texture = item.texture
		state.sprite.position = item.position
		state.sprite.rotation_degrees = item.rotation_degrees
		state.sprite.scale = item.scale
	state.sprite.z_index = _item_z(state)


func _item_z(state: HandState) -> int:
	if state.item is Shield and _block > 0.5:
		return (state.item as Shield).block_z_index
	return state.item.z_index


func _update_shield_sprite(state: HandState) -> void:
	if state.sprite != null and state.item is Shield:
		_place_sprite(state, _block > 0.5)


## After the rig has posed: a raised shield stands in front of the character, tilted toward
## the aim (not following the hand's own angle). block_position is its offset from the hand
## in rig space.
func _on_rig_posed() -> void:
	var off: HandState = _hands[HandItem.Hand.OFF]
	if off.sprite == null or not (off.item is Shield) or _block <= 0.5:
		return
	var shield: Shield = off.item
	var hand: Bone2D = _rig.get_hand_bone(off.side)
	var hand_in_rig: Transform2D = _rig.global_transform.affine_inverse() * hand.global_transform
	var max_tilt: float = deg_to_rad(shield.block_max_tilt_degrees)
	var tilt: float = clampf(_rig.get_aim_angle() * shield.block_aim_tilt, -max_tilt, max_tilt)
	var upright := Transform2D(deg_to_rad(shield.block_rotation_degrees) + tilt, shield.block_scale, 0.0,
		hand_in_rig.origin + shield.block_position)
	off.sprite.transform = hand_in_rig.affine_inverse() * upright


# --- Blocking ----------------------------------------------------------------

func _update_block(delta: float, _main: HandState, off: HandState) -> void:
	# Only a shield blocks: without one, block does nothing.
	var has_shield: bool = off.item is Shield and off.task == Task.NONE
	var wants: bool = Input.is_action_pressed(&"block") and has_shield
	_block = move_toward(_block, 1.0 if wants else 0.0, delta / maxf(block_raise_time, 0.001))


# --- Swings ------------------------------------------------------------------

## Starts winding up if a swing can begin now (sword in hand, not mid-swing). Returns
## whether it started.
func _start_windup() -> bool:
	var main: HandState = _hands[HandItem.Hand.MAIN]
	if not (main.item is MeleeWeapon) or main.task != Task.NONE:
		return false
	if _attack == Attack.WINDUP or _attack == Attack.PREP or _attack == Attack.SWING:
		return false
	if _attack == Attack.RECOVER and _attack_time < _recover_time() * 0.35:
		return false
	_attack = Attack.WINDUP
	_attack_time = 0.0
	_hold_time = 0.0
	_windup_from = main.pose
	_windup_from_weight = main.weight
	_torso_from = _rig.torso_offset
	return true


func _weapon() -> MeleeWeapon:
	return (_hands[HandItem.Hand.MAIN] as HandState).item as MeleeWeapon


func _recover_time() -> float:
	var weapon: MeleeWeapon = _weapon()
	return (weapon.heavy_recover_time if _heavy else weapon.quick_recover_time) if weapon != null else 0.2


## Poses the sword arm for the current attack phase; returns the chest lean.
func _pose_attack(main: HandState, aim_center: float, delta: float) -> float:
	var weapon: MeleeWeapon = _weapon()
	if weapon == null:
		_attack = Attack.NONE
		return 0.0
	_attack_time += delta
	match _attack:
		Attack.WINDUP:
			# One continuous rise toward the full wind-up while attack is held: quick at
			# first, easing in at the top. Releasing early makes a quick swing.
			_hold_time += delta
			var heavy: Vector3 = weapon.heavy_windup_pose + Vector3(aim_center, 0.0, 0.0)
			var raise: float = 1.0 - pow(1.0 - clampf(_hold_time / weapon.heavy_charge_time, 0.0, 1.0), 2.0)
			main.pose = _windup_from.lerp(heavy, raise)
			main.weight = lerpf(_windup_from_weight, 1.0, minf(raise * 3.0, 1.0))
			var lean: float = lerpf(_torso_from, heavy_windup_lean, raise)
			if not Input.is_action_pressed(&"attack"):
				_heavy = _hold_time >= weapon.hold_threshold
				_attack = Attack.SWING if _heavy else Attack.PREP
				_attack_time = 0.0
				_swing_from = main.pose
				_torso_from = lean
				if _heavy:
					swing_started.emit(weapon, true)
			return lean
		Attack.PREP:
			# A quick click: cock the sword back briefly, then swing.
			var quick: Vector3 = weapon.quick_windup_pose + Vector3(aim_center, 0.0, 0.0)
			var k: float = 1.0 - pow(1.0 - minf(_attack_time / maxf(quick_prep_time, 0.001), 1.0), 2.0)
			main.pose = _swing_from.lerp(quick, k)
			main.weight = 1.0
			if k >= 1.0:
				_attack = Attack.SWING
				_attack_time = 0.0
				_swing_from = main.pose
				swing_started.emit(weapon, false)
			return _torso_from
		Attack.SWING:
			var duration: float = weapon.heavy_swing_time if _heavy else weapon.quick_swing_time
			var strike: Vector3 = weapon.heavy_strike_pose if _heavy else weapon.quick_strike_pose
			var target: Vector3 = strike + Vector3(aim_center, 0.0, 0.0)
			# Snaps out at full speed and eases into the follow-through.
			var k: float = 1.0 - pow(1.0 - minf(_attack_time / duration, 1.0), 3.0)
			main.pose = _swing_from.lerp(target, k)
			main.weight = 1.0
			var lean: float = lerpf(_torso_from, heavy_swing_lean if _heavy else quick_swing_lean, k)
			if _attack_time >= duration:
				_attack = Attack.RECOVER
				_attack_time = 0.0
				_swing_end = main.pose
				_torso_from = lean
			return lean
		Attack.RECOVER:
			var k: float = smoothstep(0.0, 1.0, minf(_attack_time / _recover_time(), 1.0))
			var carry: Vector3 = main.pose  # set by _pose_carry this tick
			var carry_weight: float = main.weight
			main.pose = _swing_end.lerp(carry, k)
			main.weight = lerpf(1.0, carry_weight, k)
			if k >= 1.0:
				_attack = Attack.NONE
			return lerpf(_torso_from, 0.0, k)
	return 0.0
