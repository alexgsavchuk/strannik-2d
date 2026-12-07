class_name PlayerCombat
extends Node
## The quick belt (number keys), drawing items from the backpack and putting them back,
## melee swings and blocking. Poses the arms through [method HumanoidRig.set_arm_override];
## sits before the Rig node so its poses land on the same physics tick.
##
## Actions: quick_slot_1 … quick_slot_10 (keys 1–9, 0), attack (left mouse), block (right
## mouse). See [InputDefaults].
##
## AI characters use it too ([member use_input] off): their brain sets [member attack_held]
## and [member block_held], calls [method press_attack], [method draw] and [method stow].
##
## Arm poses are Vector3(shoulder, elbow, wrist) in radians (see set_arm_override).
## Shoulder angles marked "relative to the aim" add to PI/2 - aim, which points at the cursor.

## A swing started (for hit detection, sound and stamina later).
signal swing_started(weapon: MeleeWeapon, heavy: bool)
## A swing hit [param target] in front of the owner (something with a take_hit(hit) method), which has been
## told already. For effects, camera and sound.
signal hit_landed(target: Node2D, hit: MeleeHit)
## During a swing, each tick: the blade (global grip and tip) and how far the tip moved
## since the last tick. For things the blade brushes (bushes wobble).
signal blade_swept(grip: Vector2, tip: Vector2, tip_motion: Vector2)
signal item_drawn(item: HandItem)
signal item_stowed(item: HandItem)
## The moment the hand reaches the pack during a draw or stow (the item appears or
## vanishes); [param drawn] is true for a draw.
signal item_swapped(item: HandItem, drawn: bool)

## World tile size (px), for knockback given in tiles.
const TILE_SIZE: float = 64.0

enum Task { NONE, DRAW, STOW }
enum Attack { NONE, WINDUP, PREP, SWING, RECOVER }

## Index 0 = key 1 … index 9 = key 0. Empty slots do nothing.
@export var quick_belt: Array[HandItem] = []
## Driven by the player's input actions. Off: by attack_held / block_held (an AI brain).
@export var use_input: bool = true
## Bodies in this group are never hit (an NPC's swings pass through other NPCs).
@export var ignore_group: StringName = &""

## Without input: attack is held (hold longer than the weapon's hold_threshold for a heavy
## swing; release to swing), and block is held.
var attack_held: bool = false
var block_held: bool = false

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
## A heavy blow on the shield breaks the guard: the shield drops and can't be raised for
## this long (s).
@export var guard_break_time: float = 0.8
## Time (s) a quick click takes to cock the sword back before swinging.
@export var quick_prep_time: float = 0.06
## Chest lean (rad) at full wind-up (negative = back) and at the end of a heavy swing.
@export var heavy_windup_lean: float = -0.14
@export var heavy_swing_lean: float = 0.3
@export var quick_swing_lean: float = 0.1
## Share of a carried item's pose given up to the falling arms (HumanoidRig) at full
## raise, so a carrying arm rises with the other one.
@export_range(0.0, 1.0) var carry_fall_release: float = 0.8
## An attack pressed this long (s) before a swing can start still happens (e.g. clicking
## again while the last swing recovers).
@export var attack_buffer_time: float = 0.25

@export_group("Hits")
## Physics layers a swing can hit (characters). Bodies there with a take_hit(hit) method
## are hit, once per swing each; the owner never.
@export_flags_2d_physics var hit_mask: int = 2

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
var _last_fight: int = -100000  # ticks (ms) of the last hit landed
var _attack_time: float = 0.0
var _hold_time: float = 0.0
var _heavy: bool = false
var _windup_from: Vector3
var _windup_from_weight: float = 0.0
var _swing_from: Vector3
var _swing_end: Vector3
var _torso_from: float = 0.0
var _block: float = 0.0
var _guard_broken: float = 0.0
var _attack_buffer: float = 0.0
## This quick swing comes up from below (MeleeWeapon.underhand_chance), and whether the
## last one did; when the last quick swing ended (ticks, ms).
var _underhand: bool = false
var _last_underhand: bool = false
var _last_quick_end: int = -100000
var _trail: SwingTrail
var _rng := RandomNumberGenerator.new()
## How far the current heavy swing was wound up (0..1), for its strength.
var _charge: float = 0.0
## The blade (global grip, tip) at the last sample of this swing (empty: none yet), and
## who this swing has hit.
var _last_blade := PackedVector2Array()
var _hit_targets: Array = []
## Arms this node has posed (so it clears only its own overrides, not a brain's fidgets).
var _posed: Dictionary = {}

@onready var _rig: HumanoidRig = get_node(^"../Rig")


func _ready() -> void:
	InputDefaults.ensure()
	set_process_unhandled_input(use_input)
	_rig.posed.connect(_on_rig_posed)
	_rng.randomize()
	_trail = SwingTrail.new()
	_trail.name = "SwingTrail"
	_rig.add_child(_trail)
	for hand: HandItem.Hand in [HandItem.Hand.MAIN, HandItem.Hand.OFF]:
		var state := HandState.new()
		state.side = &"Front" if hand == HandItem.Hand.MAIN else &"Back"
		_hands[hand] = state


## In the middle of fighting: attacking now, or hit something within [param window]
## seconds. Clicks then swing rather than loot (see InteractionHover). A swing that hits
## nothing doesn't count once it is over: otherwise clicking a crate mid-window swung, and
## each swing kept the window open.
func is_fighting(window: float = 0.6) -> bool:
	return _attack != Attack.NONE or Time.get_ticks_msec() - _last_fight < int(window * 1000.0)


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


## True while the shield is up.
func is_blocking() -> bool:
	return _block > 0.5


## Whether the raised shield stops a blow from [param from] (global): only from the front.
func blocks_from(from: Vector2) -> bool:
	var owner_body: Node2D = get_parent() as Node2D
	return is_blocking() and (from.x - owner_body.global_position.x) * float(_rig.facing) > 0.0


## Where the held shield is (global), or the owner's chest without one.
func get_shield_point() -> Vector2:
	var off: HandState = _hands[HandItem.Hand.OFF]
	if off.sprite != null:
		return off.sprite.global_position
	return (get_parent() as Node2D).global_position + Vector2(0.0, -100.0 * _rig.size)


## True from the start of a wind-up to the end of the swing (not the recovery).
func is_attacking() -> bool:
	return _attack == Attack.WINDUP or _attack == Attack.PREP or _attack == Attack.SWING


## True while a heavy wind-up is held (past the weapon's hold_threshold).
func is_charging() -> bool:
	return _attack == Attack.WINDUP and _weapon() != null and _hold_time > _weapon().hold_threshold


func is_busy() -> bool:
	return _attack != Attack.NONE


## Starts a swing (as a click on attack would); hold [member attack_held] for a heavy one.
func press_attack() -> void:
	_attack_buffer = attack_buffer_time


## A heavy blow broke the guard: the shield drops at once and stays down [param time] s
## (negative: guard_break_time).
func break_guard(time: float = -1.0) -> void:
	_block = 0.0
	_guard_broken = time if time >= 0.0 else guard_break_time


## True while a broken guard can't be raised again.
func is_guard_broken() -> bool:
	return _guard_broken > 0.0


## Breaks off a charging heavy wind-up (held past the weapon's hold_threshold) when hit;
## a quick swing (a click, or a wind-up not held that long) and a swing under way carry on,
## so a blow never stops the fighter from hitting back. Right after, a new swing can start
## at once (no recovery wait); with attack still held, a new wind-up begins by itself.
## Returns whether it broke one off.
func interrupt_windup() -> bool:
	var weapon: MeleeWeapon = _weapon()
	if _attack != Attack.WINDUP or weapon == null or _hold_time < weapon.hold_threshold:
		return false
	cancel_attack()
	_attack_time = _recover_time() * 0.35  # free to swing again at once (the arm still eases)
	if (Input.is_action_pressed(&"attack") if use_input else attack_held):
		_attack_buffer = attack_buffer_time  # still held: wind up again
	return true


## Breaks off a wind-up or swing (e.g. when hit); the arm eases back.
func cancel_attack() -> void:
	if _attack == Attack.WINDUP or _attack == Attack.PREP or _attack == Attack.SWING:
		_trail.end()
		_attack = Attack.RECOVER
		_attack_time = 0.0
		_heavy = false
		_swing_end = (_hands[HandItem.Hand.MAIN] as HandState).pose
		_torso_from = _rig.torso_offset
	_attack_buffer = 0.0
	attack_held = false


## Draws [param item] into its hand (from the pack, animated); a held item there is put
## away first. Nothing if it is already held.
func draw(item: HandItem) -> void:
	if item == null:
		return
	var state: HandState = _hands[item.hand]
	if state.item == item or state.task_item == item and state.task == Task.DRAW:
		return
	if state.task != Task.NONE:
		state.queued = item
	elif state.item != null:
		state.queued = item
		_begin_task(state, Task.STOW, state.item)
	else:
		_begin_task(state, Task.DRAW, item)


## Lets go of everything in hand (e.g. on death): the hands are emptied at once and each
## item comes back as {"texture", "transform" (global, as it was held), "z" (its absolute
## draw order)}, for something else to drop.
func release_held() -> Array[Dictionary]:
	var released: Array[Dictionary] = []
	_trail.end()
	_attack = Attack.NONE
	for hand: HandItem.Hand in [HandItem.Hand.MAIN, HandItem.Hand.OFF]:
		var state: HandState = _hands[hand]
		if state.sprite != null and state.sprite.texture != null and state.sprite.visible:
			released.append({"texture": state.sprite.texture, "transform": state.sprite.global_transform,
				"z": _absolute_z(state.sprite)})
		_hide_sprite(state)
		state.item = null
		state.task = Task.NONE
		state.queued = null
		state.weight = 0.0
	return released


static func _absolute_z(item: CanvasItem) -> int:
	var z: int = 0
	var node: Node = item
	while node is CanvasItem:
		var canvas_item: CanvasItem = node
		z += canvas_item.z_index
		if not canvas_item.z_as_relative:
			break
		node = node.get_parent()
	return z


## Puts away what [param hand] holds (animated).
func stow(hand: HandItem.Hand) -> void:
	var state: HandState = _hands[hand]
	state.queued = null
	if state.item != null and state.task == Task.NONE and not (hand == HandItem.Hand.MAIN and is_busy()):
		_begin_task(state, Task.STOW, state.item)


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
			_posed[state.side] = true
		elif _posed.get(state.side, false):
			_rig.clear_arm_override(state.side)
			_posed[state.side] = false
	if torso != 0.0 or _attack != Attack.NONE or _posed.get(&"torso", false):
		_rig.torso_offset = torso
		_posed[&"torso"] = torso != 0.0 or _attack != Attack.NONE


# --- Quick belt, drawing and stowing ------------------------------------------

## Draws or stows the quick belt's item [param index] (0 = key 1), as its key does.
func use_slot(index: int) -> void:
	_use_slot(index)


## Whether [param item] is in a hand now.
func is_held(item: HandItem) -> bool:
	for state: HandState in [_hands[HandItem.Hand.MAIN], _hands[HandItem.Hand.OFF]]:
		if state.item == item:
			return true
	return false


## Puts [param item] away at once if a hand holds it or is drawing it (it left the quick
## belt). No stow motion.
func remove_held(item: HandItem) -> void:
	for state: HandState in [_hands[HandItem.Hand.MAIN], _hands[HandItem.Hand.OFF]]:
		if state.queued == item:
			state.queued = null
		if state.task_item == item and state.task != Task.NONE:
			state.task = Task.NONE
		if state.item == item:
			if state == _hands[HandItem.Hand.MAIN]:
				cancel_attack()
			state.item = null
			_hide_sprite(state)
			item_stowed.emit(item)
			item_swapped.emit(item, false)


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
			item_swapped.emit(state.item, true)
		else:
			state.item = null
			_hide_sprite(state)
			item_stowed.emit(state.task_item)
			item_swapped.emit(state.task_item, false)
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
	# Carried items follow the aim a little, and shift by carry_move_offset when moving.
	var motion: Vector2 = _rig.get_motion()
	var moving: float = smoothstep(0.0, 1.0, motion.x) * lerpf(0.5, 1.0, motion.y)
	return item.carry_pose + item.carry_move_offset * moving + Vector3((aim_center - PI * 0.5) * 0.3, 0.0, 0.0)


func _pose_carry(state: HandState, aim_center: float) -> void:
	state.pose = _carry_pose(state.item, aim_center)
	state.weight = (1.0 - state.item.carry_arm_swing) * (1.0 - carry_fall_release * _rig.get_fall_arms(state.side))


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
	_sample_trail()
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
	var wants: bool = (Input.is_action_pressed(&"block") if use_input else block_held) and has_shield
	if _guard_broken > 0.0:
		_guard_broken -= delta
		wants = false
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


func _begin_swing(weapon: MeleeWeapon, heavy: bool) -> void:
	_trail.z_index = weapon.z_index - 1
	_trail.begin(weapon, _rng)
	_last_blade = PackedVector2Array()
	_hit_targets.clear()
	swing_started.emit(weapon, heavy)


## Feeds the swing trail where the blade is now (rig space): around the shoulder, from
## the hand to the blade's far end.
func _sample_trail() -> void:
	var main: HandState = _hands[HandItem.Hand.MAIN]
	if _attack != Attack.SWING or main.sprite == null or main.sprite.texture == null:
		return
	var to_rig: Transform2D = _rig.global_transform.affine_inverse()
	var size: Vector2 = main.sprite.texture.get_size()
	var half: Vector2 = Vector2(size.x * 0.5, 0.0) if size.x >= size.y else Vector2(0.0, size.y * 0.5)
	var grip: Vector2 = to_rig * _rig.get_hand_bone(main.side).global_position
	var end_a: Vector2 = to_rig * (main.sprite.global_transform * half)
	var end_b: Vector2 = to_rig * (main.sprite.global_transform * -half)
	var tip: Vector2 = end_a if end_a.distance_squared_to(grip) > end_b.distance_squared_to(grip) else end_b
	_trail.add_sample(to_rig * _rig.get_upper_arm_bone(main.side).global_position, grip, tip)
	_sweep_hits(_rig.global_transform * grip, _rig.global_transform * tip)


## Hits whatever the blade passed through since the last sample: the area between the
## blade then and now ([param grip] and [param tip] are global).
func _sweep_hits(grip: Vector2, tip: Vector2) -> void:
	var last: PackedVector2Array = _last_blade
	_last_blade = PackedVector2Array([grip, tip])
	if last.is_empty():
		return
	blade_swept.emit(grip, tip, tip - last[1])
	var hull: PackedVector2Array = Geometry2D.convex_hull(PackedVector2Array([last[0], last[1], tip, grip]))
	if hull.size() < 4:  # closed loop: a triangle at least
		return
	hull.remove_at(hull.size() - 1)
	var shape := ConvexPolygonShape2D.new()
	shape.points = hull
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = hit_mask
	var body: CollisionObject2D = get_parent() as CollisionObject2D
	if body != null:
		query.exclude = [body.get_rid()]
	for result: Dictionary in _rig.get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node2D = result.collider as Node2D
		if target == null or _hit_targets.has(target) or not target.has_method(&"take_hit"):
			continue
		if ignore_group != &"" and target.is_in_group(ignore_group):
			continue
		var hit: MeleeHit = _make_hit(target, grip, tip, tip - last[1])
		if hit == null:
			continue
		_hit_targets.append(target)
		target.call(&"take_hit", hit)
		_last_fight = Time.get_ticks_msec()
		hit_landed.emit(target, hit)


func _make_hit(target: Node2D, grip: Vector2, tip: Vector2, tip_motion: Vector2) -> MeleeHit:
	var weapon: MeleeWeapon = _weapon()
	var attacker: Node2D = get_parent() as Node2D
	var hit := MeleeHit.new()
	hit.attacker = attacker
	hit.heavy = _heavy
	var damage_scale: float = lerpf(weapon.heavy_damage_scale.x, weapon.heavy_damage_scale.y, _charge) if _heavy 		else weapon.quick_damage_scale
	var variance: float = randf_range(1.0 - weapon.damage_variance, 1.0 + weapon.damage_variance)
	hit.damage = maxi(roundi(weapon.base_damage * damage_scale * variance), 1)
	hit.strength = lerpf(weapon.heavy_hit_strength.x, weapon.heavy_hit_strength.y, _charge) if _heavy 		else weapon.quick_hit_strength
	# Where the blade meets the target's body: nearest points between the blade and the
	# body's middle line, moved out to its surface.
	var size: float = float(target.get(&"rig").size) if target.get(&"rig") != null else 1.0
	var feet: Vector2 = target.global_position
	var axis: PackedVector2Array = Geometry2D.get_closest_points_between_segments(grip, tip,
		feet + Vector2(0.0, -150.0 * size), feet + Vector2(0.0, -20.0 * size))
	if (axis[0].x - attacker.global_position.x) * float(_rig.facing) <= 0.0:
		return null  # the blade met it behind the attacker (the swing's start, over his head)
	hit.point = axis[1] + (axis[0] - axis[1]).limit_length(16.0 * size)
	# Away from the attacker (the way he faces, for one standing right on him), tilted the
	# way the blade was moving.
	var away: float = signf(feet.x - attacker.global_position.x)
	if absf(feet.x - attacker.global_position.x) < 20.0:
		away = float(_rig.facing)
	var swing: Vector2 = tip_motion.normalized() if tip_motion.length() > 0.1 else Vector2.ZERO
	hit.direction = Vector2(away, clampf(swing.y, -0.8, 0.8)).normalized()
	var tiles: float = lerpf(weapon.heavy_knockback.x, weapon.heavy_knockback.y, _charge) if _heavy 		else weapon.quick_knockback
	hit.knockback_distance = tiles * TILE_SIZE * away
	# A downward slash lifts less.
	hit.knockback_lift = weapon.knockback_lift * (1.0 - 0.4 * maxf(swing.y, 0.0))
	return hit


## Poses the sword arm for the current attack phase; returns the chest lean.
func _pose_attack(main: HandState, aim_center: float, delta: float) -> float:
	var weapon: MeleeWeapon = _weapon()
	if weapon == null:
		_attack = Attack.NONE
		_trail.end()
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
			if not (Input.is_action_pressed(&"attack") if use_input else attack_held):
				_heavy = _hold_time >= weapon.hold_threshold
				_charge = clampf(_hold_time / maxf(weapon.heavy_charge_time, 0.001), 0.0, 1.0)
				# A quick swing chained onto the last one sometimes comes up from below.
				var chained: bool = Time.get_ticks_msec() - _last_quick_end <= int(weapon.chain_window * 1000.0)
				_underhand = not _heavy and chained and not _last_underhand and _rng.randf() < weapon.underhand_chance
				_attack = Attack.SWING if _heavy else Attack.PREP
				_attack_time = 0.0
				_swing_from = main.pose
				_torso_from = lean
				if _heavy:
					_begin_swing(weapon, true)
			return lean
		Attack.PREP:
			# A quick click: cock the sword back briefly, then swing.
			var quick: Vector3 = (weapon.underhand_windup_pose if _underhand else weapon.quick_windup_pose) 				+ Vector3(aim_center, 0.0, 0.0)
			var k: float = 1.0 - pow(1.0 - minf(_attack_time / maxf(quick_prep_time, 0.001), 1.0), 2.0)
			main.pose = _swing_from.lerp(quick, k)
			main.weight = 1.0
			if k >= 1.0:
				_attack = Attack.SWING
				_attack_time = 0.0
				_swing_from = main.pose
				_begin_swing(weapon, false)
			return _torso_from
		Attack.SWING:
			var duration: float = weapon.heavy_swing_time if _heavy else weapon.quick_swing_time
			var strike: Vector3 = weapon.heavy_strike_pose if _heavy 				else (weapon.underhand_strike_pose if _underhand else weapon.quick_strike_pose)
			var target: Vector3 = strike + Vector3(aim_center, 0.0, 0.0)
			# Snaps out at full speed and eases into the follow-through.
			var k: float = 1.0 - pow(1.0 - minf(_attack_time / duration, 1.0), 3.0)
			main.pose = _swing_from.lerp(target, k)
			main.weight = 1.0
			var lean: float = lerpf(_torso_from, heavy_swing_lean if _heavy else quick_swing_lean, k)
			if _attack_time >= duration:
				_trail.end()
				if not _heavy:
					_last_quick_end = Time.get_ticks_msec()
					_last_underhand = _underhand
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
