class_name PlayerController
extends CharacterBody2D
## Moves a character (walk, run, backtrack, crouch, jump) and feeds the limb rig: the player,
## from input, and the base of AI characters ([NpcController] overrides [method _read_intent]
## and [method get_look_point]). The character always faces its look point (the player:
## the mouse); moving away from it backtracks at a slower speed.
##
## Walking is the default; holding run runs; holding crouch crouches.
## Actions: move_left, move_right, jump, run, crouch, stomp (see [InputDefaults]).

signal fell_out_of_world
## Hit by a melee blow ([method take_hit]); [member MeleeHit.blocked] if the shield took it.
signal hit_taken(hit: MeleeHit)
## The player's health changed (a blow, or [method revive]). NPCs report theirs differently.
signal health_changed(health: float, max_health: float)
## The player's health ran out: he goes limp as a ragdoll (see [method revive]).
signal player_died
## Revived with a get-up (see [method revive]): he is standing and his own again.
signal got_up
## Took off on a jump (not a fall off an edge).
signal jumped
## Came down from a stomp at [param at] (feet, global) with [param strength] 0..1 (by how
## far it fell: [param drop] px since the stomp began).
signal stomped(at: Vector2, strength: float, drop: float)
## A stomp began (in the air).
signal stomp_started
## A lunge began, toward [param direction] (-1 left, 1 right).
signal lunged(direction: int)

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
## Off for now (set aside 2026-12-04: it got in the way of platforming); the code stays.
## Characters knocked back by a hit recoil off walls either way (see Knockback).
@export var wall_bounce_enabled: bool = false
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
@export_group("Stomp")
## In the air, stomp drives it straight down at stomp_speed (px/s), keeping stomp_side_keep
## of its sideways speed. Landing emits stomped, its strength from the drop since the stomp
## began: stomp_min_strength at none, full at stomp_full_drop px.
@export var stomp_speed: float = 1900.0
@export_range(0.0, 1.0) var stomp_side_keep: float = 0.25
@export var stomp_full_drop: float = 300.0
@export_range(0.0, 1.0) var stomp_min_strength: float = 0.3
@export_group("Lunge")
## Double-tapping a move key (within double_tap_time s) dodges that way, forward or back
## (facing stays on the cursor): a low hop, lunge_speed px/s sideways and lunge_hop px/s
## up, not steered until it lands (or lunge_time s at most), where it keeps lunge_land_keep
## of its speed; at most once per lunge_cooldown s. Not while knocked back or crouched.
@export var lunge_speed: float = 560.0
@export var lunge_hop: float = 380.0
@export var lunge_time: float = 0.5
@export_range(0.0, 1.0) var lunge_land_keep: float = 0.3
@export var double_tap_time: float = 0.25
@export var lunge_cooldown: float = 0.45
@export_group("")
## Jump still works this long (s) after running off a ledge.
@export var coyote_time: float = 0.1
## A jump pressed this long (s) before landing still happens.
@export var jump_buffer: float = 0.12
## Wedged: in the air but held up (resting on something under him, not falling) for
## wedge_time s, e.g. his rounded feet caught between two crates' corners with a gap
## narrower than him. He may jump, and is slid sideways (the way he pushes, else faces)
## at wedge_slide px/s until he stands on one side or drops through.
@export var wedge_time: float = 0.12
@export var wedge_slide: float = 140.0

@export_group("Knockback")
## Ground friction while knocked back (share of ground_friction): lower slides further.
@export_range(0.05, 1.0) var knockback_friction: float = 0.45
## Knocked into a wall, it recoils: back off at this share of the speed it hit with, with
## a small hop (px/s) if on the ground, and the body jolts (a hit reaction). Slower than
## knockback_wall_min_speed (px/s) it just stops.
@export_range(0.0, 1.0) var knockback_wall_recoil: float = 0.7
@export var knockback_wall_min_speed: float = 60.0
@export var knockback_wall_hop: float = 140.0

## Collision safe margin (px; Godot's default 0.08): see _ready.
@export var collision_margin: float = 0.5

@export_group("Hit")
## Dying (the player; NPCs too, see NpcController) goes limp as a physics ragdoll tuned by these.
@export var ragdoll_settings: RagdollSettings = preload("res://resources/characters/ragdoll_settings.tres")
## Share of a blow's knockback distance the character takes (the player: knocked back a
## bit less than enemies are).
@export var hit_knockback_scale: float = 0.7
## Hit while walking or running on the ground: not knocked back but slowed. His speed drops
## to this share of itself (a weak blow, a full one) and climbs back over the stun time the
## blow would have knocked him back for.
@export var moving_hit_slow: Vector2 = Vector2(0.55, 0.25)
## A blow taken on the shield: share of its knockback (pushed back, barely lifted) and of its
## strength for the body's jolt.
@export var block_knockback_scale: float = 0.35
@export var block_jolt_scale: float = 0.35
## A heavy blow on the shield breaks the guard (see PlayerCombat.break_guard): share of its
## knockback taken (some lift), stun (s), and share of its strength for the jolt.
@export var guard_break_knockback_scale: float = 0.65
@export var guard_break_stun: float = 0.3
@export var guard_break_jolt_scale: float = 0.8

## How far below this y (global) counts as falling out of the world. Set by the level.
var kill_y: float = INF

## What the character wants this tick, set by [method _read_intent] at the start of each
## physics tick: from the player's input here, from a brain in subclasses (NpcController).
## [member move_input]: -1..1 (sign = direction; size scales the speed, for ambling).
var move_input: float = 0.0
var wants_run: bool = false
var wants_crouch: bool = false
## Stomp pressed this tick (only acts in the air).
var stomp_pressed: bool = false
## A lunge asked for this tick: -1 left, 1 right, 0 none (the player: a double tap).
var lunge_dir: int = 0
## Jump pressed this tick; jump still held (releasing early cuts the jump short).
var jump_pressed: bool = false
var jump_held: bool = false

var _coyote: float = 0.0
var _buffer: float = 0.0
var _wedged_for: float = 0.0  # s held up in the air (see wedge_time)
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _stomping: bool = false
var _lunge_left: float = 0.0
var _lunge_cool: float = 0.0
var _lunge_side: int = 0
var _tap_time: Dictionary = {-1: -INF, 1: -INF}  # last press (s) of each move key
var _stomp_from_y: float = 0.0
var _bounce_lock: float = 0.0
var _crouching: bool = false
## Time (s) left knocked back: no steering, slower friction.
var _stun: float = 0.0
## A hit taken on the move (see moving_hit_slow): time left, its length and the share of
## speed kept at its start.
var _hit_slow: float = 0.0
var _hit_slow_length: float = 0.0
var _hit_slow_keep: float = 1.0
## Extra shift (px) of the drawn rig from the body (e.g. a fallen body lying on the ground).
var rig_offset: Vector2 = Vector2.ZERO
## Strength (0..1) of the hit that knocked it back: how hard the rig's knocked-back pose is.
var _knock_strength: float = 0.0
## Position before this physics tick's move, for drawing between ticks.
var _previous_position: Vector2
var _stand_height: float
var _size: float = 1.0

@onready var rig: HumanoidRig = $Rig
@onready var _body: CollisionShape2D = $Body
@onready var _combat: PlayerCombat = get_node_or_null(^"Combat")
var _depth: DepthFade
## Health (NPCs set theirs from their definition; the player starts full at 100).
var max_health: float = 100.0
var health: float = 100.0
## The player's ragdoll while he lies dead, and his bones' poses from just before it.
var _death_ragdoll: PhysicsRagdoll = null
var _pose_before_death: Dictionary = {}
var _layer_before_death: int = 0
## Getting up (see [method revive]): time left and in all (s), each bone's local transform
## as it lay and standing, and what he held, drawn once up.
var _get_up_left: float = 0.0
var _get_up_time: float = 0.0
var _get_up_from: Dictionary = {}  # Bone2D -> Transform2D
var _get_up_to: Dictionary = {}
var _get_up_draw: Array[HandItem] = []
## After getting up: how long (s) NPCs still leave him alone (see [method is_spared]).
var spare_time: float = 1.0
var _spared_left: float = 0.0


func _ready() -> void:
	InputDefaults.ensure()
	# A private copy, so resizing it never touches other instances of the scene.
	_body.shape = _body.shape.duplicate()
	_stand_height = (_body.shape as CapsuleShape2D).height
	_previous_position = global_position
	rig.gravity = gravity
	# Slopes don't eat speed (see _move): the move along a slope is as long as on the flat.
	floor_constant_speed = true
	# Far from the origin (the endless world) 32-bit positions get coarse (0.03 px at
	# x 330 000), and with Godot's 0.08 px margin the ground contact snags: running lost up
	# to half its speed out there. 0.5 px keeps it smooth to x 1 000 000 and beyond.
	safe_margin = collision_margin
	_depth = DepthFade.new()
	_depth.name = "DepthFade"
	add_child(_depth)
	_depth.setup(self, rig)


# Physics runs at a fixed rate (60 Hz), slower than many screens refresh. Unless Godot's
# own physics interpolation is on, draw the rig where the body is between two ticks, so
# the character and the camera that follows him glide instead of stepping.
func _process(_delta: float) -> void:
	rig.position = get_visual_position() - global_position + rig_offset


## move_and_slide, keeping the sideways speed on slopes and uneven ground: on the floor
## the move is stretched by 1 / cos(slope), so with floor_constant_speed (the move's length
## along the floor kept) it covers as much ground sideways as on the flat, uphill and
## downhill. The stretch is taken back off the velocity afterwards.
func _move() -> void:
	var stretch: float = 1.0
	if is_on_floor() and velocity.x != 0.0:
		var level: float = absf(get_floor_normal().y)  # cos of the slope
		if level > 0.5 and level < 0.999:
			stretch = 1.0 / level
	velocity.x *= stretch
	move_and_slide()
	velocity.x /= stretch


## Shoves the character: its velocity becomes [param push] (px/s; y < 0 lifts it off the
## ground), and until it has been [param stun_time] s on the ground it can't steer
## (it slides to a stop).
func knock_back(push: Vector2, stun_time: float) -> void:
	velocity = Vector2(push.x, minf(velocity.y, 0.0) + push.y)
	_stun = maxf(_stun, stun_time)
	_stomping = false
	_lunge_left = 0.0
	_coyote = 0.0
	_buffer = 0.0


## Knocks the character [param distance] px along x (+ = right) on flat ground, flight
## plus slide, launching it upward by [param lift] times the sideways speed. Solves the
## launch speed from this controller's gravity and frictions (see [method knock_back]).
## [param strength] 0..1 drives the rig's knocked-back pose while it flies.
func knock_back_by(distance: float, lift: float, stun_time: float, strength: float = 0.0) -> void:
	var speed: float = knockback_speed(distance, lift, stun_time)
	_knock_strength = clampf(strength, 0.0, 1.0)
	knock_back(Vector2(speed * signf(distance), -speed * maxf(lift, 0.0)), stun_time)


## Mid-lunge, and which way (-1, 1).
func is_lunging() -> bool:
	return _lunge_left > 0.0


func get_lunge_side() -> int:
	return _lunge_side


## Stops a lunge short (it ran into someone), keeping [param keep] of its speed.
func end_lunge(keep: float = 0.35) -> void:
	if _lunge_left > 0.0:
		_lunge_left = 0.0
		velocity.x *= keep


## The sideways launch speed (px/s) that knocks this character [param distance] px on flat
## ground (see [method knock_back_by]).
func knockback_speed(distance: float, lift: float, stun_time: float) -> float:
	var target: float = absf(distance)
	var low: float = 0.0
	var high: float = 4000.0
	for i: int in 24:
		var mid: float = (low + high) * 0.5
		if _knockback_reach(mid, lift, stun_time) < target:
			low = mid
		else:
			high = mid
	return (low + high) * 0.5


## How far a knockback launched at [param speed] (sideways) carries on flat ground: the
## flight, the stunned slide, then the normal slide to a stop.
func _knockback_reach(speed: float, lift: float, stun_time: float) -> float:
	var flight: float = speed * 2.0 * speed * maxf(lift, 0.0) / gravity
	var slow: float = ground_friction * knockback_friction
	var stunned_time: float = minf(stun_time, speed / slow)
	var after: float = maxf(speed - slow * stunned_time, 0.0)
	return flight + speed * stunned_time - 0.5 * slow * stunned_time * stunned_time 		+ after * after / (2.0 * ground_friction)


## True while knocked back (see [method knock_back]).
func is_stunned() -> bool:
	return _stun > 0.0


## Scales the character: its drawing (strides too, so feet stay planted) and its collision
## capsule (standing and crouched). 1 = the scene's own size. Call it while standing.
func set_body_size(new_size: float) -> void:
	var capsule: CapsuleShape2D = _body.shape
	var ratio: float = new_size / _size
	_size = new_size
	rig.size = new_size
	capsule.radius *= ratio
	_stand_height *= ratio
	crouch_height *= ratio
	capsule.height = crouch_height if _crouching else _stand_height
	_body.position.y = -capsule.height * 0.5


## Hit by a melee blow ([MeleeHit]): on a raised shield facing the blow it is blocked
## (pushed back a little, no hurt); otherwise knocked back (hit_knockback_scale of the
## blow's), the body reacts and flashes, and it loses the blow's damage; at 0 it dies (see
## [method _die_as_player]). NpcController overrides this.
func take_hit(hit: MeleeHit) -> void:
	if is_dead():
		return
	if _block_hit(hit):
		hit_taken.emit(hit)
		return
	var strength: float = clampf(hit.strength, 0.0, 1.0)
	health = maxf(health - float(hit.damage), 0.0)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		rig.flash()
		hit_taken.emit(hit)
		_die_as_player(hit)
		return
	var stun_time: float = lerpf(0.15, 0.35, strength)
	if move_input != 0.0 and is_on_floor() and _stun <= 0.0:
		_slow_down(stun_time, strength)  # on the move: slowed, not stopped
	else:
		knock_back_by(hit.knockback_distance * hit_knockback_scale / maxf(rig.size, 0.5),
			hit.knockback_lift, stun_time, strength)
	rig.react_to_hit(hit.direction, hit.strength, hit.point)
	rig.flash()
	if _combat != null:
		_combat.interrupt_windup()  # a blow breaks off a charging heavy wind-up (not quick swings)
	hit_taken.emit(hit)


## A hit taken while walking or running: his speed drops at once to a share of itself
## ([member moving_hit_slow] by [param strength]) and climbs back over [param duration] s.
func _slow_down(duration: float, strength: float) -> void:
	_hit_slow_keep = lerpf(moving_hit_slow.x, moving_hit_slow.y, strength)
	_hit_slow_length = maxf(duration, 0.01)
	_hit_slow = _hit_slow_length
	velocity.x *= _hit_slow_keep
	_lunge_left = 0.0


## If the shield is up and faces the blow: marks it blocked, pushes the character back a
## little and jolts the body; a heavy blow also breaks the guard (shield down a moment,
## shoved further back, wind-up broken off). Returns whether it did.
func _block_hit(hit: MeleeHit) -> bool:
	if _combat == null or hit.attacker == null or not _combat.blocks_from(hit.attacker.global_position):
		return false
	hit.blocked = true
	hit.point = _combat.get_shield_point()
	if hit.heavy:
		# Guard broken: the shield is knocked aside and he is shoved back.
		hit.guard_broken = true
		_combat.break_guard(_guard_break_time())
		_combat.interrupt_windup()
		knock_back_by(hit.knockback_distance * guard_break_knockback_scale / maxf(rig.size, 0.5),
			hit.knockback_lift * 0.5, guard_break_stun, hit.strength * 0.6)
		rig.react_to_hit(hit.direction, hit.strength * guard_break_jolt_scale, hit.point)
		return true
	knock_back_by(hit.knockback_distance * block_knockback_scale / maxf(rig.size, 0.5),
		hit.knockback_lift * 0.25, 0.1, 0.0)
	rig.react_to_hit(hit.direction, hit.strength * block_jolt_scale, hit.point)
	return true


## How long (s) a broken guard keeps the shield down (NpcController: its definition's).
func _guard_break_time() -> float:
	return _combat.guard_break_time


## Whether the player is lying dead (see [method revive]). NpcController has its own.
func is_dead() -> bool:
	return _death_ragdoll != null


## Health gone: no more input, physics or hits; his arms go limp with the body (the level
## drops what he holds, on player_died) and the body is thrown along the killing blow.
func _die_as_player(hit: MeleeHit) -> void:
	_pose_before_death.clear()
	for bone: Node in rig.find_children("*", "Bone2D", true, false):
		_pose_before_death[bone] = (bone as Bone2D).transform
	set_physics_process(false)
	_layer_before_death = collision_layer
	collision_layer = 0
	velocity = Vector2.ZERO
	_previous_position = global_position
	if _combat != null:
		_combat.cancel_attack()
		_combat.block_held = false
		_combat.process_mode = Node.PROCESS_MODE_DISABLED
	var speed: float = knockback_speed(hit.knockback_distance / maxf(rig.size, 0.5), hit.knockback_lift, 0.3)
	var push := Vector2(speed * signf(hit.knockback_distance), -speed * maxf(hit.knockback_lift, 0.0))
	var ragdoll := PhysicsRagdoll.new()
	ragdoll.name = "PhysicsRagdoll"
	add_child(ragdoll)
	ragdoll.start(rig, ragdoll_settings, _depth.get_depth(),
		RagdollHit.make(hit.point, push, RagdollHit.Kind.HEAVY if hit.heavy else RagdollHit.Kind.MELEE))
	ragdoll.depth_changed.connect(_depth.set_depth)
	_death_ragdoll = ragdoll
	player_died.emit()


## Heals [param amount] (not past max_health; nothing while dead).
func heal(amount: float) -> void:
	if is_dead() or health >= max_health or amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## Health back to full (a level-up).
func heal_full() -> void:
	if is_dead():
		return
	health = max_health
	health_changed.emit(health, max_health)


## Where his body lies while he is dead (the ragdoll's middle; else his position).
func get_body_center() -> Vector2:
	return _death_ragdoll.get_center() if _death_ragdoll != null else global_position


## The depth (draw plane) he is at, or his body lies at (see DepthFade).
func get_depth() -> int:
	return _depth.get_depth()


## Back to life at [param point] with full health: the ragdoll is dropped and the body
## takes its pose from before it died. [param depth]: the plane he stands in (0 the front;
## e.g. the depth his body lay at, getting up where he fell). [param get_up_time] > 0: he
## gets up from how his body lay over that long (each bone easing from its lying pose to
## its standing one, the body staying where it lay to start with; no control meanwhile),
## his hands empty, then draws what he held when he died and emits [signal got_up].
func revive(point: Vector2, depth: int = 0, get_up_time: float = 0.0) -> void:
	var lying: Dictionary = {}  # Bone2D -> global transform, as the ragdoll left it
	if get_up_time > 0.0 and _death_ragdoll != null:
		for bone: Variant in _pose_before_death:
			if is_instance_valid(bone):
				lying[bone] = (bone as Bone2D).global_transform
	if _death_ragdoll != null:
		_death_ragdoll.queue_free()
		_death_ragdoll = null
	for bone: Variant in _pose_before_death:
		if is_instance_valid(bone):
			(bone as Bone2D).transform = _pose_before_death[bone]
	_pose_before_death.clear()
	# Then every limb as set up (not as it was mid-swing or mid-flinch when he died): he
	# gets up into, and stands in, his starting pose.
	rig.reset_to_rest()
	rig.frozen = false
	rig.modulate.a = 1.0
	if _layer_before_death != 0:
		collision_layer = _layer_before_death
	set_physics_process(true)
	if _combat != null:
		_combat.process_mode = Node.PROCESS_MODE_INHERIT
	_stun = 0.0
	health = max_health
	health_changed.emit(health, max_health)
	spawn_at(point)
	if depth != 0:
		_depth.set_depth(depth)
	_get_up_left = 0.0
	if lying.is_empty():
		return
	# Each bone's lying pose relative to its parent as it lay (the root's to the skeleton
	# where he now stands, so the body starts exactly where it lay).
	_get_up_from.clear()
	_get_up_to.clear()
	for bone: Bone2D in lying:
		var parent: Node2D = bone.get_parent() as Node2D
		var parent_global: Transform2D = lying[parent] if lying.has(parent) else parent.global_transform
		_get_up_from[bone] = parent_global.affine_inverse() * (lying[bone] as Transform2D)
		_get_up_to[bone] = bone.transform
	_get_up_draw.clear()
	if _combat != null:
		for hand: HandItem.Hand in [HandItem.Hand.MAIN, HandItem.Hand.OFF]:
			var item: HandItem = _combat.get_held(hand)
			if item != null:
				_get_up_draw.append(item)
		_combat.release_held()
		_combat.process_mode = Node.PROCESS_MODE_DISABLED
	rig.frozen = true
	_get_up_time = get_up_time
	_get_up_left = get_up_time
	_pose_get_up(0.0)


## Empty-handed and standing as set up (e.g. a new run after being lost in Nav): lets go of
## whatever was in his hands (nothing to draw again on getting up) and puts every limb
## back at rest, with no held-item arm poses left over.
func reset_pose() -> void:
	if _combat != null:
		_combat.release_held()
	_get_up_draw.clear()
	rig.reset_to_rest()


## Whether NPCs leave him alone: dead, getting up, or up for less than spare_time s.
func is_spared() -> bool:
	return is_dead() or _get_up_left > 0.0 or _spared_left > 0.0


## Whether he is still getting up (see [method revive]).
func is_getting_up() -> bool:
	return _get_up_left > 0.0


func _pose_get_up(t: float) -> void:
	var e: float = smoothstep(0.0, 1.0, t)
	for bone: Variant in _get_up_from:
		if not is_instance_valid(bone):
			continue
		var from: Transform2D = _get_up_from[bone]
		var to: Transform2D = _get_up_to[bone]
		(bone as Bone2D).transform = Transform2D(lerp_angle(from.get_rotation(), to.get_rotation(), e),
			to.get_scale(), to.get_skew(), from.origin.lerp(to.origin, e))


func _finish_get_up() -> void:
	_get_up_left = 0.0
	_pose_get_up(1.0)
	_get_up_from.clear()
	_get_up_to.clear()
	rig.frozen = false
	if _combat != null:
		_combat.process_mode = Node.PROCESS_MODE_INHERIT
		for item: HandItem in _get_up_draw:
			_combat.draw(item)
	_get_up_draw.clear()
	_spared_left = spare_time
	got_up.emit()


## How far a melee swing is wound up (0..1); see [method PlayerCombat.get_windup].
func get_windup() -> float:
	return _combat.get_windup() if _combat != null else 0.0


## Where the character is drawn this frame. Cameras should follow this, not global_position.
func get_visual_position() -> Vector2:
	if get_tree().physics_interpolation:
		return global_position  # Godot interpolates the drawing itself.
	return _previous_position.lerp(global_position, Engine.get_physics_interpolation_fraction())


## Fills the intent variables (move_input, wants_run, ...) for this tick. The player
## reads its input actions; AI subclasses override this.
func _read_intent() -> void:
	move_input = Input.get_axis(&"move_left", &"move_right")
	wants_run = Input.is_action_pressed(&"run")
	wants_crouch = Input.is_action_pressed(&"crouch")
	jump_pressed = Input.is_action_just_pressed(&"jump")
	jump_held = Input.is_action_pressed(&"jump")
	stomp_pressed = Input.is_action_just_pressed(&"stomp")
	lunge_dir = 0
	var now: float = Time.get_ticks_msec() / 1000.0
	for side: int in [-1, 1]:
		if Input.is_action_just_pressed(&"move_left" if side < 0 else &"move_right"):
			if now - float(_tap_time[side]) <= double_tap_time:
				lunge_dir = side
				_tap_time[side] = -INF
			else:
				_tap_time[side] = now


func _physics_process(delta: float) -> void:
	_spared_left = maxf(_spared_left - delta, 0.0)
	if _get_up_left > 0.0:
		# Getting up: no control, standing where he gets up.
		_get_up_left -= delta
		velocity = Vector2.ZERO
		_previous_position = global_position
		if _get_up_left <= 0.0:
			_finish_get_up()
		else:
			_pose_get_up(1.0 - _get_up_left / maxf(_get_up_time, 0.001))
		return
	_read_intent()
	var look: Vector2 = get_look_point()
	var input: float = move_input

	_update_crouch()
	var target_speed: float = 0.0
	if input != 0.0:
		var backward: bool = signf(input) != float(rig.facing)
		if _crouching:
			target_speed = crouch_speed
		elif backward:
			target_speed = backtrack_speed
		elif wants_run and not (_combat != null and _combat.is_slowing()):
			target_speed = run_speed
		else:
			target_speed = walk_speed
		if _combat != null:
			target_speed *= _combat.get_move_scale()  # slower while aiming a gun
	if _hit_slow > 0.0:
		# Hit on the move: the speed he may reach climbs back from the slowed share.
		_hit_slow = maxf(_hit_slow - delta, 0.0)
		var recovered: float = 1.0 - _hit_slow / _hit_slow_length
		target_speed *= lerpf(_hit_slow_keep, 1.0, recovered * recovered)
	var target: float = input * target_speed
	var rate: float
	if is_on_floor():
		rate = ground_acceleration if input != 0.0 else ground_friction
	else:
		rate = air_acceleration
	if _stun > 0.0:
		# Knocked back: carried along through the air, sliding to a stop on the ground,
		# not steered. The stun only counts down on the ground.
		_bounce_lock = maxf(_bounce_lock - delta, 0.0)
		if is_on_floor() and velocity.y >= 0.0:  # not while launching off the ground
			_stun -= delta
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * knockback_friction * delta)
	elif _bounce_lock > 0.0:
		# Bouncing off a wall: carried back, not steered.
		_bounce_lock -= delta
	elif _lunge_left > 0.0:
		_lunge_left -= delta  # lunging: carried along, not steered
	elif _stomping:
		velocity.x = move_toward(velocity.x, 0.0, air_acceleration * delta)  # straight down
	else:
		velocity.x = move_toward(velocity.x, target, rate * delta)

	_update_jump(delta)
	_lunge_cool = maxf(_lunge_cool - delta, 0.0)
	if lunge_dir != 0 and _lunge_cool <= 0.0 and _stun <= 0.0 and not _crouching and not _stomping:
		_lunge_left = lunge_time
		_lunge_cool = lunge_cooldown
		_lunge_side = lunge_dir
		velocity.x = float(lunge_dir) * lunge_speed
		velocity.y = minf(velocity.y, -lunge_hop)
		_coyote = 0.0
		_buffer = 0.0
		lunged.emit(lunge_dir)
	# Also while knocked about: in the air, a stomp is always allowed.
	if stomp_pressed and not is_on_floor() and not _stomping:
		_stomping = true
		stomp_started.emit()
		_stomp_from_y = global_position.y
		velocity.x *= stomp_side_keep
		velocity.y = maxf(velocity.y, stomp_speed)
	_previous_position = global_position
	velocity.y = minf(velocity.y + gravity * delta, stomp_speed if _stomping else max_fall_speed)
	if velocity.y > 0.0:
		_fall_speed = velocity.y
	var speed_before: float = velocity.x
	_move()
	_check_wall_bounce(speed_before)
	_check_wedged(delta)

	var landed: bool = is_on_floor() and not _was_on_floor
	if landed:
		rig.notify_landed(_fall_speed)
		if _lunge_left > 0.0:
			_lunge_left = 0.0  # a dodge ends on landing, sliding a little
			velocity.x *= lunge_land_keep
		if _stomping:
			_stomping = false
			var drop: float = maxf(global_position.y - _stomp_from_y, 0.0)
			var strength: float = lerpf(stomp_min_strength, 1.0, clampf(drop / maxf(stomp_full_drop, 1.0), 0.0, 1.0))
			stomped.emit(global_position, strength, drop)
			# The body springs: squashes down, then stretches back up (no hop).
			rig.notify_stomped(strength)
	elif _stomping and is_on_floor():
		_stomping = false
	_was_on_floor = is_on_floor()
	if is_on_floor():
		_fall_speed = 0.0
		_update_depth()

	rig.velocity = get_real_velocity() if is_on_floor() else velocity
	rig.on_floor = is_on_floor()
	rig.crouching = _crouching or _stomping  # tucked in for a stomp
	# Knocked into the air: the rig's knocked-back pose instead of the jump/fall arms.
	if _stun > 0.0 and not is_on_floor() and _knock_strength > 0.0:
		rig.knocked = _knock_strength
		rig.knock_direction = signf(velocity.x)
	else:
		rig.knocked = 0.0
	rig.look_target = look

	if global_position.y > kill_y:
		fell_out_of_world.emit()


func _check_wall_bounce(speed_before: float) -> void:
	if _stun > 0.0:
		_check_knockback_wall(speed_before)
		return
	if not wall_bounce_enabled:
		return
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


## Knocked back into a wall: recoils off it by its speed, and the body jolts.
func _check_knockback_wall(speed_before: float) -> void:
	if _bounce_lock > 0.0 or absf(speed_before) < knockback_wall_min_speed or not is_on_wall():
		return
	var normal: Vector2 = get_wall_normal()
	if normal.x * speed_before >= 0.0:
		return  # not moving into it
	var impact: float = absf(speed_before)
	velocity.x = signf(normal.x) * impact * knockback_wall_recoil
	if is_on_floor():
		velocity.y = -knockback_wall_hop * clampf(impact / 400.0, 0.3, 1.0)
	_bounce_lock = 0.1
	var strength: float = clampf(impact / 500.0, 0.15, 0.8)
	rig.react_to_hit(Vector2(signf(normal.x), 0.0), strength, global_position + Vector2(-normal.x * 16.0, -100.0 * rig.size))
	rig.notify_impact(global_position + Vector2(-normal.x * 18.0 * rig.size, -70.0 * rig.size),
		Vector2(signf(normal.x), 0.0), strength)
	_knock_strength = maxf(_knock_strength, strength)


## Draws the character at the depth of what he stands on (see GeneratedWorld.FAR_MESA_Z):
## on a background mesa he's behind everything nearer. Kept while airborne. Changes
## cross-fade (DepthFade), so trees between the depths cover or uncover him gradually.
func _update_depth() -> void:
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision2D = get_slide_collision(i)
		if hit.get_normal().y < -0.7:
			var surface: Object = hit.get_collider()
			_depth.set_depth(int(surface.get_meta(&"stand_z", 0)) if surface != null else 0)
			return


func _update_crouch() -> void:
	var wants: bool = wants_crouch and is_on_floor()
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


## Frees him if he is wedged (see wedge_time): in the air, not rising, not dropping, and
## touching something under him (a contact whose normal points up) for wedge_time s.
func _check_wedged(delta: float) -> void:
	if is_on_floor() or velocity.y < -1.0 or global_position.y - _previous_position.y > 0.5:
		_wedged_for = 0.0
		return
	var held: bool = false
	for i: int in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y < -0.2:
			held = true
			break
	if not held:
		_wedged_for = 0.0
		return
	_wedged_for += delta
	if _wedged_for < wedge_time:
		return
	_coyote = coyote_time  # he can jump out
	var side: float = signf(move_input) if move_input != 0.0 else float(rig.facing)
	global_position.x += side * wedge_slide * delta


func _update_jump(delta: float) -> void:
	_coyote = coyote_time if is_on_floor() else maxf(_coyote - delta, 0.0)
	_buffer = jump_buffer if jump_pressed else maxf(_buffer - delta, 0.0)
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = -jump_speed
		_buffer = 0.0
		_coyote = 0.0
		jumped.emit()
	elif velocity.y < -jump_speed * jump_cut and not jump_held:
		velocity.y = -jump_speed * jump_cut


## Global point the character faces and looks at: the mouse cursor.
## How far into a steady gun aim (0..1); the camera looks further ahead with it.
func get_aim_reach() -> float:
	return _combat.get_aim_reach() if _combat != null else 0.0


func get_look_point() -> Vector2:
	return get_global_mouse_position()


## Places the player standing at [param point] (global), at rest.
func spawn_at(point: Vector2) -> void:
	global_position = point
	_previous_position = point
	velocity = Vector2.ZERO
	_depth.set_depth(0)
	reset_physics_interpolation()
	_was_on_floor = true
	_fall_speed = 0.0
