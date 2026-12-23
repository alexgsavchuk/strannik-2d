class_name NpcController
extends PlayerController
## An AI character on the shared rig. It moves exactly like the player (same controller,
## animations and blending) but a small brain fills in the intent each tick instead of
## the input actions: it wanders near where its group appeared and, between walks, does
## idle things now and then: looks around, fidgets (scratches its head, stretches, hands
## on hips, loosens its arms), hops, squats, or chats with a group mate.
##
## Squatting, it drops a poop ([signal pooped]) partway through.
##
## It has health ([member NpcDefinition.health_range], by its size), shown by a [HealthBar] over its head
## (with its name) once hurt, and gets bloodier (redder, more blood blotches) the more it
## has lost ([method HumanoidRig.set_blood]); at 0 it dies ([signal died]) and goes limp as a ragdoll at
## once ([Ragdoll]), carrying its knockback (with death_animations_enabled, a non-heavy
## kill instead lands first and plays a death animation). The body lies a while, fades
## and is removed.
##
## Fighting ([constant Act.FIGHT], see "Fighting" in [NpcDefinition]): a hostile one goes
## for the player once he is within its aggro range; any one does once he hits it or an NPC
## near it. It draws its weapon (and shield, if it has one), runs or walks to him, kites
## (little steps back and in) at about its reach, swings quick or heavy blows, and raises
## its shield against his swings. It gives up once he has been far away a while.
##
## Acts alternate with short pauses ([constant Act.IDLE]): pause, act, pause, act...
## It never walks off a drop higher than [member step_down]; it hops up steps up to
## [member step_up] and turns back at anything taller.

## Dropped a poop while squatting: it falls from [param from] (under its hips) to
## [param ground]; [param draw_z] is the character's draw depth.
signal pooped(from: Vector2, ground: Vector2, draw_z: int)
## Its health reached 0.
signal died(npc: NpcController)
## Its head was cut off by the killing blow (after [signal died]; the ragdoll has started).
signal decapitated(npc: NpcController)
## It started fighting [param target].
signal aggroed(npc: NpcController, target: Node2D)

enum Act { IDLE, WALK, LOOK_AROUND, FIDGET, HOP, SQUAT, CHAT, LISTEN, HURT, DEAD, FIGHT }
enum Fidget { SCRATCH_HEAD, STRETCH, HANDS_ON_HIPS, LOOSEN_ARMS, CHECK_BELT }

@export_group("Wandering")
## Walking speed as a share of walk_speed (min, max), picked per walk: an amble.
@export var amble: Vector2 = Vector2(0.55, 0.85)
## Pause between acts (s, min and max).
@export var pause_time: Vector2 = Vector2(1.0, 3.2)
## Shortest walk (px), and the gap (px) kept from group mates when picking where to go.
@export var min_walk: float = 70.0
@export var personal_space: float = 46.0
## A walk that takes longer than this (s) is given up.
@export var max_walk_time: float = 8.0
## Highest drop (px) it walks off, and highest step (px) it hops up.
@export var step_down: float = 72.0
@export var step_up: float = 80.0
## Highest drop (px) it jumps down while chasing someone not above it.
@export var chase_step_down: float = 260.0
## Highest wall (px) it jumps over while chasing (a full jump peaks about 165 px up).
@export var chase_jump_height: float = 150.0
## Fighters closer than this (px, at size 1) to another fighter after the same target
## spread out: the one farther from the target steps away.
@export var fighter_spacing: float = 44.0

@export_group("Idle acts")
## Relative chances of what follows a pause.
@export var walk_chance: float = 5.0
@export var look_chance: float = 2.0
@export var fidget_chance: float = 2.2
@export var hop_chance: float = 0.7
@export var squat_chance: float = 0.7
@export var chat_chance: float = 1.6
## Fidgets set aside: picked only when on (check belt looked odd; off 2026-12-04).
@export var check_belt_enabled: bool = false
## A mate must be this close (px) to chat with.
@export var chat_distance: float = 280.0
## Standing closer than this (px, at size 1) to another NPC on the same surface, it steps
## aside (step_aside px, min and max), so NPCs don't stand inside each other.
@export var crowd_distance: float = 30.0
## Draw order of its body within its depth (the rig's z_index): below things lying on
## the ground there (coins and droppings draw 5 above the depth, a body's parts ~100 up).
@export var draw_offset: int = -110
@export var step_aside: Vector2 = Vector2(40.0, 70.0)
## When (share of the squat) the poop drops, and how far (px) behind the feet it lands.
@export var poop_at: float = 0.55
@export var poop_back: float = 38.0

@export_group("Death")
## A heavy killing blow throws the body as a ragdoll right away (no death animation).
@export var throw_on_heavy_kill: bool = true
## Death animations (collapse, fall, sway, kneel) before the ragdoll. Set aside 2026-12-04:
## off, the body goes limp at once, carrying its knockback (the code stays).
@export var death_animations_enabled: bool = false
## Dies as a physics ragdoll (PhysicsRagdoll, tuned by ragdoll_settings). Off: the older
## point-and-stick ragdoll (Ragdoll, set aside 2026-12-04; the code stays).
@export var physics_ragdoll: bool = true
## While it fights, its name, health bar and health stay shown (trial, 2026-12-07; off:
## only after hits, as before).
@export var bar_while_fighting: bool = true
## A wall this close (px, at size 1) ahead or behind rules out toppling that way.
@export var death_wall_distance: float = 90.0
## Once the ragdoll comes to rest, the body lies corpse_time (s), then fades out over
## corpse_fade_time (s) and is removed.
@export var corpse_time: float = 8.0
@export var corpse_fade_time: float = 1.5

## Eye height (px above the feet) at size 1, for looking at things.
const EYE_HEIGHT: float = 150.0

var definition: NpcDefinition
## Center (global x) and half-width (px) of the area it wanders in.
var home_x: float = 0.0
var wander_radius: float = 320.0
## The rest of its group (NpcControllers; untyped, as one may have been freed).
var mates: Array = []

var _rng := RandomNumberGenerator.new()
var _act: Act = Act.IDLE
var _timer: float = 0.0  # time left in the act (or the current glance or hop)
var _act_time: float = 0.0  # time since the act started
var _act_length: float = 1.0
var _target_x: float = 0.0
var _dir: int = 1
var _speed_share: float = 0.7
var _look: Vector2 = Vector2.ZERO
var _count: int = 0  # glances or hops left
var _fidget: Fidget = Fidget.SCRATCH_HEAD
var _hold_jump: float = 0.0
var _partner: Variant = null  # NpcController being chatted with
var _was_airborne: bool = false
var _pooped: bool = false
var _eye_height: float = EYE_HEIGHT
## Edges (global x) it has been stopped at (a drop or a high wall), left and right: later
## walks stay within them.
var _limits: Vector2 = Vector2(-INF, INF)
## Who hit it last (untyped: may be freed).
var _attacker: Variant = null
var _health_bar: HealthBar
var _ragdoll: Ragdoll = null
var _physics_ragdoll: PhysicsRagdoll = null
## Puppet mode (tests): no brain; move_input, run and jump come from these fields.
var puppet: bool = false
var puppet_move: float = 0.0
var puppet_run: bool = false
var puppet_jump: bool = false  # one tick
var puppet_hold_jump: bool = false
var _crowd_timer: float = 0.0

## The player (set by the spawner): who it watches for and fights.
var player: Node2D
## Attacks the player on sight (see NpcDefinition.hostile_chance); provoked ones become so.
var hostile: bool = false
var _target: Node2D = null
var _sight_timer: float = 0.0
## Noticed (seen, or called into a fight) and about to fight it in _notice_left s.
var _notice_target: Node2D = null
var _notice_left: float = 0.0
var _lost_time: float = 0.0
var _has_shield: bool = false
var _want_share: float = 0.9
var _want_timer: float = 0.0
var _kite: float = 0.0
var _kite_timer: float = 0.0
var _attack_wait: float = 0.0
var _hold_left: float = 0.0
## Shield: watching a swing of the target's, whether it will block it, the delay before
## raising the shield, and how long it stays up after.
var _threat: bool = false
var _will_block: bool = false
var _block_delay: float = 0.0
var _block_left: float = 0.0
var _guard: bool = false
## Couldn't go toward the target last tick (a ledge or wall in the way).
var _stuck: bool = false
var _jump_wait: float = 0.0
## Reeling from a broken guard (s left).
var _reel: float = 0.0
## Its own run and walk pace (shares of the speeds) and the wobble's speed and phase.
var _run_pace: float = 1.0
var _walk_pace: float = 1.0
var _pace_rate: float = 1.0
var _pace_phase: float = 0.0
## Seconds it still walks (doesn't run) after turning to fight (walk_first_chance).
var _walk_first: float = 0.0
## Seconds before it draws its weapons, after turning to fight (draw_delay_chance; 0: drawn).
var _draw_delay: float = 0.0
## Flanking: going round to the target's other side (+1: his right, -1: his left; 0: not).
var _flank_side: float = 0.0
var _flank_timer: float = 1.0
## A gunner (NpcDefinition.gun_chance): carries the gun instead of a weapon and shield.
var _has_gun: bool = false
## Gunner: the distance it likes to keep, seconds still to aim, shots left in this burst,
## and where it aims off the target's chest for the next shot.
var _gun_want: float = 400.0
var _aim_left: float = 0.0
var _burst_left: int = 1
var _aim_offset: Vector2 = Vector2.ZERO
## Ranged-only gunner running from him (s left; NpcDefinition.retreat_*), and how long
## before it may run again.
var _retreat_left: float = 0.0
var _retreat_rest: float = 0.0
var _escaping: bool = false  # (_clear_way: running away gets over what chasing does)
## Gunner: how it moves now (-1 backing off, 0 holding, 1 closing in, 2 running in) and how
## long before it may change that (NpcDefinition.gun_mode_hold).
var _gun_move: int = 0
var _gun_move_hold: float = 0.0
## Gunner: whether it had a clear shot when last on the ground (kept through a jump, so it
## doesn't turn back mid-air the moment it glimpses him).
var _shot_clear: bool = false
## Getting brave (NpcDefinition.leap_chance): seconds to the next roll, and seconds left
## of a leap down to the target (it runs at him and jumps off drops up to leap_height).
var _leap_timer: float = 1.0
var _leaping: float = 0.0
## Gunner with a sword too (NpcDefinition.hybrid_chance), and whether it fights with the
## sword now (the target is close).
var _hybrid: bool = false
var _melee_mode: bool = false


## Sets up this member after it's added to the tree: its look (a random head and outfit
## from [param def], its gear) and where it wanders. [param seed_value] seeds its choices.
func setup(def: NpcDefinition, home: float, seed_value: int) -> void:
	definition = def
	home_x = home
	wander_radius = def.wander_radius
	_rng.seed = seed_value
	var body_size: float = _rng.randf_range(def.size_range.x, def.size_range.y)
	set_body_size(body_size)
	_eye_height = EYE_HEIGHT * body_size
	max_health = def.health_for(body_size, _rng.randf())
	health = max_health
	_health_bar = HealthBar.new()
	_health_bar.name = "HealthBar"
	_health_bar.follow = rig
	_health_bar.offset = Vector2(0.0, -(EYE_HEIGHT + 38.0) * body_size)
	_health_bar.title = def.name_variants[_rng.randi_range(0, def.name_variants.size() - 1)] 		if not def.name_variants.is_empty() else def.display_name
	# Drawn on its own UI canvas layer (HealthBar.ui_layer), over the world and its overlays.
	add_to_group(&"npcs")
	rig.z_index = draw_offset
	add_child(_health_bar)
	if not def.heads.is_empty():
		var head: Sprite2D = rig.find_child("HeadSprite") as Sprite2D
		if head != null:
			head.texture = def.heads[_rng.randi_range(0, def.heads.size() - 1)]
			head.offset = def.head_offset
	if not def.outfits.is_empty():
		var outfit: NpcOutfit = def.outfits[_rng.randi_range(0, def.outfits.size() - 1)]
		if outfit != null:
			outfit.apply(rig, _rng.randf_range(def.outfit_shade.x, def.outfit_shade.y))
	var equipment: Equipment = rig.get_node_or_null(^"Equipment") as Equipment
	if equipment != null:
		for item: GearDefinition in def.gear:
			if item != null:
				equipment.equip(item)
		if not def.belts.is_empty() and _rng.randf() < def.belt_chance:
			var belt: GearDefinition = def.belts[_rng.randi_range(0, def.belts.size() - 1)]
			if belt != null:
				equipment.equip(belt)
	_has_gun = def.gun != null and _rng.randf() < def.gun_chance
	_hybrid = _has_gun and def.weapon != null and _rng.randf() < def.hybrid_chance
	_has_shield = not _has_gun and def.shield != null and _rng.randf() < def.shield_chance
	_gun_want = _rng.randf_range(def.gun_distance.x, def.gun_distance.y)
	_run_pace = _rng.randf_range(def.run_pace.x, def.run_pace.y)
	_walk_pace = _rng.randf_range(def.walk_pace.x, def.walk_pace.y)
	_pace_rate = _rng.randf_range(0.5, 1.2)
	_pace_phase = _rng.randf() * TAU
	if _combat != null:
		_combat.quick_prep_time = def.quick_prep_time
		_combat.use_input = false
		_combat.set_process_unhandled_input(false)
		_combat.ignore_group = &"npcs"
	_dir = 1 if _rng.randf() < 0.5 else -1
	_look = _ahead(0.0)
	_start(Act.IDLE)
	_timer = _rng.randf_range(0.2, pause_time.y)  # so a group doesn't move in step


func get_look_point() -> Vector2:
	return _look


## The brain: fills in the intent for this tick from the current act.
func _read_intent() -> void:
	if puppet:
		# Driven from outside (the ragdoll bench): these fields are the intent.
		move_input = puppet_move
		wants_run = puppet_run
		wants_crouch = false
		jump_pressed = puppet_jump
		jump_held = puppet_jump or puppet_hold_jump
		puppet_jump = false
		return
	var delta: float = get_physics_process_delta_time()
	_timer -= delta
	_act_time += delta
	_hold_jump -= delta
	move_input = 0.0
	wants_run = false
	wants_crouch = false
	jump_pressed = false
	jump_held = _hold_jump > 0.0
	if hostile and _target == null and _act != Act.DEAD and _act != Act.HURT:
		_sight_timer -= delta
		if _sight_timer <= 0.0:
			_sight_timer = 0.25
			if _sees(player) and not _is_down(player):
				notice(player)
	if _notice_target != null and _act != Act.DEAD:
		_notice_left -= delta
		if _notice_left <= 0.0:
			var noticed: Node2D = _notice_target
			_notice_target = null
			if is_instance_valid(noticed) and _target == null:
				aggro(noticed)
				_alert(noticed, true)
	match _act:
		Act.DEAD:
			_dead(delta)
		Act.IDLE:
			_crowd_timer -= delta
			if _crowd_timer <= 0.0 and is_on_floor():
				_crowd_timer = 0.4
				if _step_aside():
					return
			if _timer <= 0.0 and is_on_floor():
				_pick_act()
		Act.WALK:
			_walk()
		Act.LOOK_AROUND:
			if _timer <= 0.0:
				_count -= 1
				if _count <= 0:
					_start(Act.IDLE)
				else:
					_glance()
		Act.FIDGET:
			_pose_fidget()
			if _act_time >= _act_length:
				_start(Act.IDLE)
		Act.HOP:
			_hop()
		Act.SQUAT:
			wants_crouch = _act_time < _act_length
			if not _pooped and _act_time >= _act_length * poop_at and is_on_floor():
				_pooped = true
				_poop()
			if _act_time >= _act_length + 0.3:
				_start(Act.IDLE)
		Act.CHAT, Act.LISTEN:
			_chat()
		Act.HURT:
			_hurt()
		Act.FIGHT:
			_fight(delta)


# --- Acts ---------------------------------------------------------------------------

## Hit (see [MeleeHit]): knocked back (smaller ones fly further), flashes white, the body
## reacts ([method HumanoidRig.react_to_hit]); it drops what it was doing, turns to look
## at the attacker and stays wary a moment before going back to its business.
func take_hit(hit: MeleeHit) -> void:
	if _act == Act.DEAD:
		return
	if _act == Act.CHAT or _act == Act.LISTEN:
		_end_chat()
	if is_instance_valid(hit.attacker) and not hit.attacker.is_in_group(&"npcs"):
		_provoked(hit.attacker)
	if _draw_delay > 0.0 and _target != null:
		_draw_weapons()  # hit while still empty-handed: no more waiting
	if _block_hit(hit):
		if hit.guard_broken:
			# Shield knocked aside: staggered, no riposte; back to fighting after the shove.
			_guard = false
			_block_left = 0.0
			_hold_left = 0.0
			_attack_wait = maxf(_attack_wait, definition.guard_break_reel + 0.4)
			_reel = definition.guard_break_reel
			_start(Act.HURT)
			_act_length = 0.6
			rig.react_to_hit(hit.direction, 1.2, hit.point)  # a hard jolt on top of the block's
		else:
			_attack_wait = minf(_attack_wait, 0.15)  # a quick riposte
		return
	if _combat != null:
		_combat.cancel_attack()
		_combat.block_held = false
	_hold_left = 0.0
	_guard = false
	var strength: float = clampf(hit.strength, 0.0, 1.0)
	health = maxf(health - float(hit.damage), 0.0)
	_update_blood()
	_start(Act.HURT)
	_attacker = hit.attacker
	_act_length = lerpf(1.2, 2.2, strength)
	rig.flash()
	if health <= 0.0 and physics_ragdoll:
		# The killing push goes into the ragdoll (at the hit point), not the controller.
		if _health_bar != null:
			_health_bar.set_health(health, max_health, true)
		_die(hit)
		return
	knock_back_by(hit.knockback_distance / maxf(rig.size, 0.5), hit.knockback_lift,
		lerpf(0.2, 0.45, strength), strength)
	rig.react_to_hit(hit.direction, hit.strength, hit.point)
	if _health_bar != null:
		_health_bar.set_health(health, max_health, health <= 0.0)
	if health <= 0.0:
		_die(hit)


## Shoved from [param from] (global) by [param power] 0..1: a stomp landing (its strength,
## less with distance) or a lunge running into it. Knocked away and up, staggered, no
## damage. Shoved by the player, it starts a fight, as a blow would.
func shoved_by(from: Vector2, power: float, stomper: Node2D = null) -> void:
	if _act == Act.DEAD:
		return
	var p: float = clampf(power, 0.0, 1.0)
	if _act == Act.CHAT or _act == Act.LISTEN:
		_end_chat()
	if is_instance_valid(stomper) and not stomper.is_in_group(&"npcs"):
		_provoked(stomper)
	if _combat != null:
		_combat.cancel_attack()
		_combat.block_held = false
	_hold_left = 0.0
	_guard = false
	var side: float = signf(global_position.x - from.x)
	if side == 0.0:
		side = 1.0 if randf() < 0.5 else -1.0
	_start(Act.HURT)
	_act_length = lerpf(0.6, 1.3, p)
	knock_back_by(side * lerpf(40.0, 240.0, p) / maxf(rig.size, 0.5), lerpf(0.35, 0.6, p), lerpf(0.2, 0.5, p), p)
	rig.react_to_hit(Vector2(side, -0.4).normalized(), p, global_position + Vector2(0.0, -40.0))


## Bloodier the more health it has lost (see [member NpcDefinition.blood_tint]).
func _update_blood() -> void:
	if definition == null:
		return
	var lost: float = pow(clampf(1.0 - health / maxf(max_health, 1.0), 0.0, 1.0), maxf(definition.blood_curve, 0.01))
	rig.set_blood(lost * definition.blood_tint, lost * definition.blood_amount)


## Health gone: no more acts or hits. A heavy blow throws it now; otherwise it dies once it
## lands (see [method _dead]).
func _die(hit: MeleeHit) -> void:
	_start(Act.DEAD)
	_target = null
	if _combat != null:
		# Its arms go limp with the body; what it holds stays in its hands.
		_combat.process_mode = Node.PROCESS_MODE_DISABLED
	collision_layer = 0  # nothing can hit it any more
	died.emit(self)
	if physics_ragdoll:
		# A kill shot only takes the head off if it struck the head (above the neck, where the
		# head bone starts; taken before the ragdoll moves anything).
		var head_bone: Node2D = rig.find_child("Head") as Node2D
		var can_behead: bool = not hit.shot or (head_bone != null and hit.point.y < head_bone.global_position.y)
		var speed: float = knockback_speed(hit.knockback_distance / maxf(rig.size, 0.5), hit.knockback_lift, 0.3)
		var push := Vector2(speed * signf(hit.knockback_distance), -speed * maxf(hit.knockback_lift, 0.0))
		var ragdoll: PhysicsRagdoll = die_as_ragdoll(RagdollHit.make(hit.point, push,
				RagdollHit.Kind.HEAVY if hit.heavy else RagdollHit.Kind.MELEE))
		if definition != null and can_behead and randf() < definition.decapitation_chance:
			_decapitate(ragdoll, signf(hit.knockback_distance))
		return
	if not death_animations_enabled or (throw_on_heavy_kill and hit.heavy):
		# Limp at once, moving as the hit knocked it (a tiny push if it wasn't moving, so the
		# throw path is taken rather than a collapse).
		var motion: Vector2 = velocity if velocity.length() > 1.0 else Vector2(0.0, 1.0)
		_begin_death(Ragdoll.Death.COLLAPSE, motion)


## Cuts the head off the fresh ragdoll: it flies up and away along the blow ([param side]:
## -1 left, 1 right), spinning, and the neck and the head's base show blood.
func _decapitate(ragdoll: PhysicsRagdoll, side: float) -> void:
	if not ragdoll.sever(&"Head"):
		return
	if side == 0.0:
		side = -float(rig.facing)
	var def: NpcDefinition = definition
	ragdoll.make_loose(&"Head", def.head_gravity_scale, def.head_bounce, def.head_ground_slide_damp,
			def.head_ground_spin_damp, def.head_stop_speed)
	ragdoll.launch(&"Head", Vector2(side * randf_range(def.head_push.x, def.head_push.y),
			-randf_range(def.head_lift.x, def.head_lift.y)), randf_range(-def.head_spin, def.head_spin))
	ragdoll.limit_side_speed(&"Head", def.head_max_side_speed)
	rig.show_decapitation()
	decapitated.emit(self)


## The top of the torso (where the head was), in world space, and the way the neck points.
func get_neck() -> Transform2D:
	var torso: Bone2D = rig.find_child("Torso") as Bone2D
	if torso == null:
		return Transform2D(0.0, rig.global_position)
	var bone: Transform2D = torso.global_transform
	return Transform2D(bone.x.angle(), bone * Vector2(torso.get_length(), 0.0))


## Waits for the knockback to end on the ground, then picks a death that doesn't topple
## into a wall.
func _dead(_delta: float) -> void:
	if _ragdoll != null or _physics_ragdoll != null or is_stunned() or not is_on_floor():
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var chest: Vector2 = global_position + Vector2(0.0, -90.0 * rig.size)
	var facing: float = float(rig.facing)
	var reach: float = death_wall_distance * rig.size
	var deaths: Array[Ragdoll.Death] = Ragdoll.allowed(
		Ragdoll.wall_near(space, chest, -facing, reach, z_index),
		Ragdoll.wall_near(space, chest, facing, reach, z_index))
	_begin_death(deaths[_rng.randi_range(0, deaths.size() - 1)], Vector2.ZERO)


## Killed outright by [param hit] (any kind: shot, explosion, ...): dies as a physics
## ragdoll at once.
func kill_with(hit: RagdollHit) -> PhysicsRagdoll:
	health = 0.0
	_update_blood()
	_start(Act.DEAD)
	collision_layer = 0
	if _health_bar != null:
		_health_bar.set_health(0.0, max_health, true)
	died.emit(self)
	return die_as_ragdoll(hit)


## Its physics ragdoll once dead (null before, or for the older kind of death).
func get_physics_ragdoll() -> PhysicsRagdoll:
	return _physics_ragdoll if is_instance_valid(_physics_ragdoll) else null


## Dies as a physics ragdoll ([PhysicsRagdoll]) hit by [param hit] (may be null). Also
## used by the ragdoll bench for other kinds of hits.
func die_as_ragdoll(hit: RagdollHit) -> PhysicsRagdoll:
	if _act != Act.DEAD:
		_start(Act.DEAD)
		collision_layer = 0
	set_physics_process(false)
	# The body no longer moves: draw the rig where it is. Left at its last tick's start,
	# _process would keep drawing the rig between there and here (a moving body killed
	# mid-stride), and the whole corpse would shake each frame against the ragdoll.
	_previous_position = global_position
	var ragdoll := PhysicsRagdoll.new()
	ragdoll.name = "PhysicsRagdoll"
	add_child(ragdoll)
	ragdoll.settled.connect(_on_ragdoll_settled)
	ragdoll.start(rig, ragdoll_settings, _depth.get_depth(), hit)
	# Its depth follows what it lies on, faded like the living (onto or off a mesa).
	ragdoll.depth_changed.connect(_depth.set_depth)
	_physics_ragdoll = ragdoll
	return ragdoll


func _begin_death(death: Ragdoll.Death, throw: Vector2) -> void:
	_ragdoll = Ragdoll.new()
	_ragdoll.name = "Ragdoll"
	_ragdoll.rig = rig
	_ragdoll.body = self
	rig.add_child(_ragdoll)
	_ragdoll.settled.connect(_on_ragdoll_settled)
	_ragdoll.die(death, throw)


func _on_ragdoll_settled() -> void:
	var fade: Tween = create_tween()
	fade.tween_interval(corpse_time)
	fade.tween_property(rig, ^"modulate:a", 0.0, corpse_fade_time)
	fade.tween_callback(queue_free)


## The point to look at to look [param other] in the face: its rig's head (looks are
## measured head to head), else its eye height over its feet.
func _face_of(other: Node2D) -> Vector2:
	var other_rig: HumanoidRig = other.get(&"rig") as HumanoidRig
	if other_rig != null:
		return other_rig.get_head_position()
	return other.global_position + Vector2(0.0, -_eye_height)


## Knocked back first, still facing the way it faced when hit (hit from behind, it flies
## forward, bent the other way); then, once it has found its feet, it turns to face the
## attacker, wary.
func _hurt() -> void:
	if is_stunned():
		# Keeps facing the same way while it flies and slides: the look point goes along
		# with it, so being knocked past it doesn't turn it round.
		_look = global_position + Vector2(float(rig.facing) * 400.0, -_eye_height)
		return
	if is_instance_valid(_attacker):
		_look = _face_of(_attacker)
		_dir = 1 if _look.x > global_position.x else -1
	if not is_stunned() and _target != null and (_has_shield or _act_time >= minf(_act_length, 0.35)):
		# Back into the fight; a shield bearer comes up behind its shield.
		_start(Act.FIGHT)
		if _has_shield and definition != null:
			_guard = _rng.randf() < minf(definition.guard_chance + 0.25, 1.0)
			_kite_timer = _rng.randf_range(definition.kite_step.x, definition.kite_step.y)
		return
	if not is_stunned() and _act_time >= _act_length:
		var watching: Vector2 = _look
		_start(Act.IDLE)
		_timer = _rng.randf_range(0.6, 1.4)
		if is_instance_valid(_attacker):
			_look = watching  # keeps an eye on the attacker through the pause


## Ends the current act (undoing its pose) and starts [param act].
func _start(act: Act) -> void:
	rig.clear_arm_override(&"Front")
	rig.clear_arm_override(&"Back")
	rig.torso_offset = 0.0
	_act = act
	_act_time = 0.0
	match act:
		Act.IDLE:
			_timer = _rng.randf_range(pause_time.x, pause_time.y)
			_look = _ahead(_rng.randf_range(-20.0, 30.0))
		Act.LOOK_AROUND:
			_count = _rng.randi_range(2, 4)
			_glance()
		Act.FIDGET:
			var fidgets: Array[Fidget] = [Fidget.SCRATCH_HEAD, Fidget.STRETCH, Fidget.HANDS_ON_HIPS, Fidget.LOOSEN_ARMS]
			if check_belt_enabled:
				fidgets.append(Fidget.CHECK_BELT)
			_fidget = fidgets[_rng.randi_range(0, fidgets.size() - 1)]
			_act_length = _rng.randf_range(1.8, 3.2)
			_look = _ahead(-60.0 if _fidget == Fidget.STRETCH else (90.0 if _fidget == Fidget.CHECK_BELT else 0.0))
			if _fidget == Fidget.CHECK_BELT:
				_look = global_position + Vector2(_dir * 160.0, -40.0)
		Act.HOP:
			_count = _rng.randi_range(1, 3)
			_timer = 0.0
		Act.SQUAT:
			_act_length = _rng.randf_range(1.4, 3.2)
			_pooped = false
			_look = global_position + Vector2(_dir * 140.0, -10.0)


## Picks what to do after a pause, by the chances above.
func _pick_act() -> void:
	var partner: NpcController = _free_mate()
	var choices: Dictionary = {
		Act.WALK: walk_chance, Act.LOOK_AROUND: look_chance, Act.FIDGET: fidget_chance,
		Act.HOP: hop_chance, Act.SQUAT: squat_chance,
		Act.CHAT: chat_chance if partner != null else 0.0,
	}
	var total: float = 0.0
	for weight: float in choices.values():
		total += weight
	var roll: float = _rng.randf() * total
	for act: Act in choices:
		roll -= float(choices[act])
		if roll <= 0.0:
			if act == Act.WALK:
				_begin_walk()
			elif act == Act.CHAT:
				_begin_chat(partner)
			else:
				_start(act)
			return
	_start(Act.IDLE)


func _begin_walk() -> void:
	# A spot near home, not on top of a mate (or where one is heading).
	var x: float = global_position.x
	for attempt: int in 10:
		var candidate: float = clampf(home_x + _rng.randf_range(-wander_radius, wander_radius),
			_limits.x, _limits.y)
		if absf(candidate - x) < min_walk or _crowded(candidate):
			continue
		_start(Act.WALK)
		_target_x = candidate
		_dir = 1 if candidate > x else -1
		_speed_share = _rng.randf_range(amble.x, amble.y)
		return
	_start(Act.LOOK_AROUND)


func _walk() -> void:
	var to_go: float = _target_x - global_position.x
	if absf(to_go) < 8.0 or _act_time > max_walk_time:
		_start(Act.IDLE)
		return
	_dir = 1 if to_go > 0.0 else -1
	_look = _ahead(0.0)
	if is_on_floor():
		if is_on_wall() and get_wall_normal().x * _dir < 0.0:
			if not _can_hop_up():
				_blocked()
				return
			jump_pressed = true
			_hold_jump = 0.35
		elif not _ground_ahead():
			_blocked()
			return
	move_input = _dir * _speed_share


## One glance of a look-around: to a side (often behind, so it turns), up or down.
func _glance() -> void:
	_timer = _rng.randf_range(0.7, 1.6)
	var side: float = float(_dir) * (1.0 if _rng.randf() < 0.4 else -1.0)
	_dir = int(side)
	_look = _ahead(_rng.randf_range(-250.0, 140.0))


func _hop() -> void:
	if not is_on_floor():
		_was_airborne = true
		return
	if _was_airborne:
		_was_airborne = false
		_count -= 1
		_timer = _rng.randf_range(0.15, 0.5)
		if _count <= 0:
			_start(Act.IDLE)
			return
	if _timer <= 0.0:
		jump_pressed = true
		_hold_jump = _rng.randf_range(0.05, 0.14)  # short hops (released early)


## Arm poses: [shoulder, elbow, wrist] per side (see HumanoidRig.set_arm_override), eased
## in and out over the act.
func _pose_fidget() -> void:
	var t: float = _act_time
	var w: float = smoothstep(0.0, 0.4, t) * smoothstep(0.0, 0.4, _act_length - t)
	match _fidget:
		Fidget.SCRATCH_HEAD:
			var rub: float = sin(t * 14.0)
			# Hand on the back of the scalp, the fingers rubbing.
			rig.set_arm_override(&"Front", 2.55 + rub * 0.04, 1.1, 1.0 + rub * 0.25, w)
		Fidget.STRETCH:
			var reach: float = sin(t * 2.0) * 0.08
			rig.set_arm_override(&"Front", 2.95 + reach, 0.25, 0.2, w)
			rig.set_arm_override(&"Back", 3.05 - reach, 0.2, 0.2, w)
			rig.torso_offset = -0.14 * w
		Fidget.HANDS_ON_HIPS:
			rig.set_arm_override(&"Front", -0.75, 1.3, 0.4, w)
			rig.set_arm_override(&"Back", -0.65, 1.25, 0.4, w)
		Fidget.LOOSEN_ARMS:
			var swing: float = sin(t * 5.5)
			rig.set_arm_override(&"Front", 0.55 * swing, 0.35 + 0.25 * swing, 0.2, w)
			rig.set_arm_override(&"Back", -0.55 * swing, 0.35 - 0.25 * swing, 0.2, w)
		Fidget.CHECK_BELT:
			var tug: float = sin(t * 7.0) * 0.08
			rig.set_arm_override(&"Front", 0.15 + tug, 1.35, 0.3, w)
			rig.set_arm_override(&"Back", 0.25 - tug, 1.25, 0.3, w)
			rig.torso_offset = 0.1 * w


## Chat: the talker gestures at its partner; the listener faces it. Either ends both.
func _begin_chat(partner: NpcController) -> void:
	_start(Act.CHAT)
	_act_length = _rng.randf_range(2.5, 5.0)
	_partner = partner
	partner._start(Act.LISTEN)
	partner._act_length = _act_length + 0.3
	partner._partner = self


func _chat() -> void:
	if not is_instance_valid(_partner) or _act_time >= _act_length:
		_end_chat()
		return
	var partner: NpcController = _partner
	if partner._act == Act.DEAD:
		_end_chat()
		return
	_look = _face_of(partner)
	_dir = 1 if _look.x > global_position.x else -1
	if _act == Act.CHAT:
		# Talking with one hand, in bursts.
		var t: float = _act_time
		var burst: float = smoothstep(0.2, 0.6, sin(t * 1.7) * 0.5 + 0.5)
		var w: float = smoothstep(0.0, 0.4, t) * smoothstep(0.0, 0.4, _act_length - t) * burst
		rig.set_arm_override(&"Front", 1.0 + 0.3 * sin(t * 4.3), 0.9 + 0.35 * sin(t * 6.1), 0.25, w)


func _end_chat() -> void:
	if is_instance_valid(_partner):
		var partner: NpcController = _partner
		if partner._partner == self and (partner._act == Act.CHAT or partner._act == Act.LISTEN):
			partner._partner = null
			partner._start(Act.IDLE)
	_partner = null
	_start(Act.IDLE)


# --- Fighting -----------------------------------------------------------------------

func _guard_break_time() -> float:
	return definition.guard_break_recover if definition != null else super._guard_break_time()


## Who it is fighting (null: no one).
## Shows its health bar while [param on] (the player hovering it close by), even at full
## health; neutral-coloured unless it is fighting (HealthBar.set_inspected).
func set_inspected(on: bool) -> void:
	if _health_bar != null:
		_health_bar.set_inspected(on and not is_dead(), health, max_health)


func get_target() -> Node2D:
	return _target if is_instance_valid(_target) else null


## Will start fighting [param target] after its definition's aggro_delay (a moment to
## react). Nothing if it is already fighting or about to.
func notice(target: Node2D) -> void:
	if _target != null or _notice_target != null or _act == Act.DEAD or definition == null:
		return
	_notice_target = target
	_notice_left = _rng.randf_range(definition.aggro_delay.x, definition.aggro_delay.y)


## Starts fighting [param target] (draws its weapon and shield). Nothing if it is dead,
## has no weapon, or is already fighting.
func aggro(target: Node2D) -> void:
	if _act == Act.DEAD or target == null or definition == null or _weapon() == null \
			or _combat == null or _target != null:
		return
	_target = target
	_notice_target = null
	_lost_time = 0.0
	_attack_wait = _rng.randf_range(0.3, 0.8)  # draws first
	_burst_left = _rng.randi_range(definition.burst.x, definition.burst.y)
	_melee_mode = _hybrid and absf(target.global_position.x - global_position.x) < definition.sword_distance
	_aim_left = _rng.randf_range(definition.aim_time.x, definition.aim_time.y)
	_walk_first = _rng.randf_range(definition.walk_first_time.x, definition.walk_first_time.y) 		if _rng.randf() < definition.walk_first_chance else 0.0
	_want_timer = 0.0
	if _act == Act.CHAT or _act == Act.LISTEN:
		_end_chat()
	# Sometimes it takes a moment before reaching for its weapons.
	_draw_delay = _rng.randf_range(definition.draw_delay.x, definition.draw_delay.y) 		if _rng.randf() < definition.draw_delay_chance else 0.0
	_attack_wait += _draw_delay
	if _draw_delay <= 0.0:
		_draw_weapons()
	if _act != Act.HURT:
		_start(Act.FIGHT)
	if bar_while_fighting and _health_bar != null:
		_health_bar.set_health(health, max_health)
		_health_bar.set_pinned(true)
	aggroed.emit(self, target)


## What it fights with: its gun if it is a gunner, otherwise its weapon.
func _weapon() -> HandItem:
	if definition == null:
		return null
	return definition.gun if _has_gun and not _melee_mode else definition.weapon


## Whether it carries a gun (a gunner).
func is_gunner() -> bool:
	return _has_gun


## Whether it is a hybrid gunner (a sword for close fighting too).
func is_hybrid() -> bool:
	return _hybrid


## Hybrid gunner: the sword when the target comes within sword_distance, the gun again once
## he is beyond gun_distance_back (not mid-swing); swapped in one motion.
func _pick_hybrid_weapon(dist: float) -> void:
	var want_melee: bool = _melee_mode
	if not _melee_mode and dist < definition.sword_distance:
		want_melee = true
	elif _melee_mode and dist > definition.gun_distance_back:
		want_melee = false
	if want_melee == _melee_mode or _combat.is_busy():
		return
	_melee_mode = want_melee
	_combat.cancel_attack()
	_combat.attack_held = false
	_combat.block_held = false
	_hold_left = 0.0
	_flank_side = 0.0
	if _draw_delay <= 0.0:
		_combat.draw(_weapon())
	if want_melee:
		_attack_wait = maxf(_attack_wait, 0.45)  # the swap first
	else:
		_aim_left = _rng.randf_range(definition.aim_time.x, definition.aim_time.y)


## Draws its weapon or gun (and shield, if it has one), animated.
func _draw_weapons() -> void:
	_draw_delay = 0.0
	_combat.draw(_weapon())
	if _has_shield:
		_combat.draw(definition.shield)


## Hit by [param attacker] (not an NPC): it turns hostile and fights back, and so does every
## NPC within its aggro range.
func _provoked(attacker: Node2D) -> void:
	hostile = true
	aggro(attacker)
	_alert(attacker, false)


## Brings others into the fight against [param target]: its group mates ([param mates_only]),
## or every NPC within its aggro range (they turn hostile).
func _alert(target: Node2D, mates_only: bool) -> void:
	var others: Array = mates if mates_only else get_tree().get_nodes_in_group(&"npcs")
	var reach: float = definition.aggro_range if definition != null else 650.0
	for other: Variant in others:
		if not is_instance_valid(other) or other == self:
			continue
		var npc: NpcController = other as NpcController
		if npc == null or npc._act == Act.DEAD or npc.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if not mates_only and npc.global_position.distance_to(global_position) > reach:
			continue
		npc.hostile = npc.hostile or not mates_only
		npc.notice(target)


## Whether it has died (its body may still be lying there).
func is_dead() -> bool:
	return _act == Act.DEAD


## Whether [param target] (the player) lies dead, or is just back up (see
## PlayerController.is_spared): either way, left alone.
func _is_down(target: Node2D) -> bool:
	var other := target as PlayerController
	return other != null and other.is_spared()


## Whether [param target] is within its aggro range (and not far above or below).
func _sees(target: Node2D) -> bool:
	if not is_instance_valid(target) or definition == null:
		return false
	var to: Vector2 = target.global_position - global_position
	return absf(to.x) < definition.aggro_range and absf(to.y) < definition.aggro_range * 0.45


## Stops fighting: puts its weapons away and wanders from where it is now.
func _calm() -> void:
	_target = null
	_draw_delay = 0.0
	_melee_mode = false
	_leaping = 0.0
	_retreat_left = 0.0
	_retreat_rest = 0.0
	_gun_move = 0
	_gun_move_hold = 0.0
	if _health_bar != null:
		_health_bar.set_pinned(false)
	_hold_left = 0.0
	if _combat != null:
		_combat.cancel_attack()
		_combat.block_held = false
		_combat.stow(HandItem.Hand.MAIN)
		_combat.stow(HandItem.Hand.OFF)
	home_x = global_position.x
	_limits = Vector2(-INF, INF)
	_start(Act.IDLE)


## One tick of a fight: watch, block, attack, and move (chase or kite).
func _fight(delta: float) -> void:
	var def: NpcDefinition = definition
	if not is_instance_valid(_target) or _is_down(_target):
		_calm()
		return
	var target: Node2D = _target
	var to: Vector2 = target.global_position - global_position
	var dist: float = absf(to.x)
	var leash: float = def.gun_leash_range if _has_gun else def.leash_range
	if dist > leash or absf(to.y) > leash * 0.5:
		_lost_time += delta
		if _lost_time >= (def.gun_give_up_time if _has_gun else def.give_up_time):
			_calm()
			return
	else:
		_lost_time = 0.0
	_look = _face_of(target)
	_dir = 1 if to.x > 0.0 else -1
	if _draw_delay > 0.0:
		_draw_delay -= delta
		if _draw_delay <= 0.0 or dist < def.reach * 2.0:
			_draw_weapons()
	if is_stunned():
		return
	if _reel > 0.0:
		# Reeling from a broken guard: staggers back, leaning back, shield down.
		_reel -= delta
		_combat.block_held = false
		_guard = false
		var left: float = clampf(_reel / maxf(def.guard_break_reel, 0.01), 0.0, 1.0)
		rig.torso_offset = -0.32 * sin(left * PI * 0.5 + 0.3)
		move_input = _clear_way(-float(_dir) * lerpf(0.4, 0.9, left), to.y)
		if _reel <= 0.0:
			rig.torso_offset = 0.0
		return
	if _hybrid:
		_pick_hybrid_weapon(dist)
	if _has_gun and not _melee_mode:
		_shoot(delta, target, to, dist)
		return
	var reach: float = def.reach * rig.size
	_want_timer -= delta
	if _want_timer <= 0.0:
		_want_timer = _rng.randf_range(1.0, 2.5)
		_want_share = _rng.randf_range(def.stand_off.x, def.stand_off.y)
	var rank: int = _rank_near(target)
	var too_close: float = def.min_distance * rig.size
	var side: float = -float(_dir)  # which side of the target it is on
	if _flank_side == 0.0:
		_flank_timer -= delta
		if _flank_timer <= 0.0:
			_flank_timer = _rng.randf_range(def.flank_check.x, def.flank_check.y)
			if rank > 0 and is_on_floor() and _side_count(target, -side) < rank 					and _rng.randf() < def.flank_chance:
				_flank_side = -side
				_guard = false
	elif side == _flank_side and dist > too_close + 10.0:
		_flank_side = 0.0  # made it round
	if _flank_side != 0.0:
		_flank(delta, to, dist, too_close)
		return
	var want: float = maxf(reach * _want_share, too_close + 10.0) + float(rank) * def.crowd_gap
	var target_combat: PlayerCombat = target.get_node_or_null(^"Combat") as PlayerCombat
	var armed: bool = _combat.get_held(HandItem.Hand.MAIN) == def.weapon
	_update_block(delta, target, target_combat, dist, reach)
	var blocking: bool = _block_left > 0.0  # guarding doesn't stop it attacking
	# Attack: in reach, on the ground, first in line, not behind the shield.
	_attack_wait -= delta
	if _hold_left > 0.0:
		_hold_left -= delta
		_combat.attack_held = _hold_left > 0.0
	elif armed and not blocking and not _combat.is_busy() and rank == 0 and _attack_wait <= 0.0 \
			and dist <= reach * (1.3 if _stuck else 1.0) and absf(to.y) < 110.0 and is_on_floor():
		var heavy_odds: float = def.heavy_chance
		if target_combat != null and target_combat.is_blocking():
			heavy_odds = def.heavy_vs_block_chance
		elif target_combat != null and target_combat.is_charging():
			heavy_odds = def.heavy_vs_windup_chance
		var heavy: bool = _rng.randf() < heavy_odds
		_guard = false
		_combat.block_held = false
		_combat.press_attack()
		_combat.attack_held = true
		_hold_left = _rng.randf_range(def.heavy_hold.x, def.heavy_hold.y) if heavy 			else _rng.randf_range(def.quick_hold.x, def.quick_hold.y)
		_attack_wait = _rng.randf_range(def.attack_gap.x, def.attack_gap.y) + (def.heavy_extra_gap if heavy else 0.0)
	# Move: run or walk to it, then kite around where it likes to stand.
	var move: float = 0.0
	var wobble: float = 1.0 + def.pace_wobble * sin(Time.get_ticks_msec() * 0.001 * _pace_rate + _pace_phase)
	_walk_first = maxf(_walk_first - delta, 0.0)
	if dist > def.run_distance and _walk_first > 0.0:
		move = float(_dir) * minf(_walk_pace * wobble, 1.0)  # walks a while before running
	elif dist > def.run_distance:
		move = float(_dir) * minf(_run_pace * wobble, 1.0)
		wants_run = true
	elif dist > want + 40.0:
		move = float(_dir) * minf(_walk_pace * wobble, 1.0)
	else:
		_kite_timer -= delta
		if _kite_timer <= 0.0:
			_kite_timer = _rng.randf_range(def.kite_step.x, def.kite_step.y)
			var close: float = clampf((want - dist) / maxf(want, 1.0) * 2.0, 0.0, 1.0)
			var back: float = 0.6 + def.kite_back_bias * close
			var step_in: float = 0.7 * (1.0 - close) + (0.5 if dist > want else 0.0)
			var roll: float = _rng.randf() * (back + step_in + 0.9)
			_kite = -1.0 if roll < back else (1.0 if roll < back + step_in else 0.0)
			_guard = _has_shield and dist < reach * def.guard_range and _rng.randf() < def.guard_chance
		if _kite > 0.0 and dist < want * 0.85:
			_kite = 0.0
		move = _kite * float(_dir) * 0.85
		if armed and rank == 0 and _attack_wait <= 0.0 and dist > reach * 0.9 and not _combat.is_busy():
			move = float(_dir)  # ready to strike: closes in
	if _combat.is_attacking() and not _combat.is_charging() and dist > too_close + 15.0:
		move = float(_dir) * 0.35  # steps into the blow
	if dist < too_close:
		move = -float(_dir)  # backs off
	elif not _combat.is_busy():
		var spread: float = _spread_from(target)
		if spread != 0.0:
			move = spread * 0.8  # not standing on another fighter
	_update_leap(delta, to)
	if _leaping > 0.0:
		move = float(_dir)  # brave: straight at him, off the edge
		wants_run = true
	move_input = _clear_way(move, to.y)
	# Kept from going to it: jumps if it is up there (a ledge, a one-way mesa top).
	_stuck = move * float(_dir) > 0.0 and move_input == 0.0
	_jump_wait -= delta
	if _stuck and to.y < -40.0 and is_on_floor() and not _combat.is_busy() and _jump_wait <= 0.0:
		_jump_wait = 1.2  # not hopping on the spot against a wall too high to clear
		jump_pressed = true
		_hold_jump = 0.35
		move_input = float(_dir)


## A gunner's tick of a fight: keeps its distance (closing in, or backing off when he comes
## near), aims when it has a clear line to him within shoot_range, and fires short bursts,
## each shot aimed a little off (aim_error). The gun reloads by itself when empty.
func _shoot(delta: float, target: Node2D, to: Vector2, dist: float) -> void:
	var def: NpcDefinition = definition
	var chest: Vector2 = _face_of(target) + Vector2(0.0, 45.0)
	_look = chest + _aim_offset
	_want_timer -= delta
	if _want_timer <= 0.0:
		_want_timer = _rng.randf_range(1.5, 3.5)
		_gun_want = _rng.randf_range(def.gun_distance.x, def.gun_distance.y)
	var armed: bool = _combat.get_held(HandItem.Hand.MAIN) == def.gun
	var grounded: bool = is_on_floor()
	if grounded:
		_shot_clear = dist <= def.shoot_range and _clear_shot(chest)
	var clear: bool = _shot_clear
	# Ranged only, with him right on top of it: backs off at full pace (an aimed walk is
	# slow) and keeps firing from the hip.
	var fleeing: bool = not _hybrid and dist < def.flee_distance and grounded
	if not _hybrid and _retreat(delta, target, to, dist, grounded):
		return
	var aiming: bool = armed and clear and grounded and not fleeing
	_combat.block_held = aiming
	_attack_wait -= delta
	if fleeing and armed and clear:
		if _attack_wait <= 0.0:
			_combat.press_attack()
			_aim_offset = Vector2(0.0, _rng.randf_range(-def.aim_error, def.aim_error))
			_attack_wait = _rng.randf_range(def.burst_gap.x, def.burst_gap.y) * 2.0
	elif aiming:
		_aim_left -= delta
		if _aim_left <= 0.0 and _attack_wait <= 0.0 and _combat.is_aiming():
			_combat.press_attack()
			_aim_offset = Vector2(0.0, _rng.randf_range(-def.aim_error, def.aim_error))
			_burst_left -= 1
			if _burst_left > 0:
				_attack_wait = _rng.randf_range(def.burst_gap.x, def.burst_gap.y)
			else:
				_burst_left = _rng.randi_range(def.burst.x, def.burst.y)
				_attack_wait = _rng.randf_range(def.burst_pause.x, def.burst_pause.y)
	else:
		_aim_left = _rng.randf_range(def.aim_time.x, def.aim_time.y)  # aims afresh
	# Move: no clear shot, it closes in; otherwise keeps about _gun_want away.
	var move: float = 0.0
	var wobble: float = 1.0 + def.pace_wobble * sin(Time.get_ticks_msec() * 0.001 * _pace_rate + _pace_phase)
	_walk_first = maxf(_walk_first - delta, 0.0)
	var far: float = _gun_want + 80.0 if clear else def.min_distance * rig.size + 40.0
	# What it would do now; it changes to that only once it has kept its current way of
	# moving for a while (gun_mode_hold), so it doesn't flicker between them.
	var wanted: int = 0
	if dist > far and (_hybrid or dist > def.retreat_distance):  # (ranged only: never back in close)
		wanted = 2 if not aiming and _walk_first <= 0.0 and dist > far + def.run_distance * 0.5 else 1
	elif dist < _gun_want * (0.6 if _hybrid else def.keep_away_share) and grounded:
		wanted = -1
	_gun_move_hold = maxf(_gun_move_hold - delta, 0.0)
	if wanted != _gun_move and _gun_move_hold <= 0.0:
		if wanted == 0 and not _hybrid and clear and dist < _gun_want and _rng.randf() < def.backstep_chance:
			wanted = -1  # steps back as it shoots, given the room
		if wanted != _gun_move:
			_gun_move = wanted
			_gun_move_hold = _rng.randf_range(def.gun_mode_hold.x, def.gun_mode_hold.y)
	if _gun_move == -1 and dist > _gun_want * 1.15:
		_gun_move = 0  # (backed off far enough: no further)
	var backing: bool = false
	if fleeing:
		move = -float(_dir) * minf(_walk_pace * wobble * 1.15, 1.0)
		backing = true
	elif _gun_move >= 1:
		move = float(_dir) * minf((_run_pace if _gun_move == 2 else _walk_pace) * wobble, 1.0)
		wants_run = _gun_move == 2
	elif _gun_move == -1 and grounded:
		move = -float(_dir) * minf(_walk_pace * wobble, 1.0)  # backs off, still facing him
		backing = true
	elif not aiming:
		var spread: float = _spread_from(target)
		if spread != 0.0:
			move = spread * 0.8
	# Backing off, it hops up on to boxes and ledges behind it as a chaser would.
	_escaping = backing
	move_input = _clear_way(move, to.y)
	_escaping = false
	# A moment with no shot at him: reloads.
	if not clear and not _combat.is_aiming():
		_combat.reload()
	_stuck = move * float(_dir) > 0.0 and move_input == 0.0
	_jump_wait -= delta
	if _stuck and to.y < -40.0 and is_on_floor() and _jump_wait <= 0.0:
		_jump_wait = 1.2
		jump_pressed = true
		_hold_jump = 0.35
		move_input = float(_dir)


## A ranged-only gunner getting away from him (see NpcDefinition.retreat_distance): turns
## its back and runs while he is near or rushing in, until it is back near the distance it
## likes (or the way is blocked, or retreat_time runs out); then it turns to shoot again.
## Returns whether it is running this tick (then [method _shoot] does nothing more).
func _retreat(delta: float, target: Node2D, to: Vector2, dist: float, grounded: bool) -> bool:
	var def: NpcDefinition = definition
	_retreat_rest = maxf(_retreat_rest - delta, 0.0)
	var closing: float = 0.0  # his speed toward it
	if target is CharacterBody2D:
		closing = -(target as CharacterBody2D).velocity.x * signf(to.x)
	var rushing: bool = closing > def.retreat_closing and dist < def.retreat_distance + def.retreat_lookahead
	if _retreat_left <= 0.0:
		if _retreat_rest > 0.0 or not grounded:
			return false
		if dist >= def.retreat_distance and not rushing:
			return false
		if _gun_move_hold > 0.0 and dist >= def.flee_distance:
			return false  # (settled on what it is doing: not yet)
		_retreat_left = _rng.randf_range(def.retreat_time.x, def.retreat_time.y)
		_aim_left = _rng.randf_range(def.aim_time.x, def.aim_time.y)
	_retreat_left -= delta
	var away: float = -float(_dir)
	_escaping = true
	move_input = _clear_way(away * minf(_run_pace, 1.0), 0.0)
	_escaping = false
	var far_enough: bool = dist > maxf(_gun_want * 0.9, def.retreat_distance) and not rushing
	if _retreat_left <= 0.0 or far_enough or move_input == 0.0:
		_retreat_left = 0.0  # far enough, out of time, or cornered: turns to shoot
		_retreat_rest = _rng.randf_range(def.retreat_rest.x, def.retreat_rest.y)
		_gun_move = 0  # turns and stands its ground a while
		_gun_move_hold = _rng.randf_range(def.gun_mode_hold.x, def.gun_mode_hold.y)
		move_input = 0.0
		return false
	_look = global_position + Vector2(away * 400.0, -_eye_height)  # (its back to him)
	wants_run = true
	# Running: the gun down at its side (not pointed back at him), reloading if it can.
	_combat.block_held = false
	_combat.lower_gun()
	_combat.reload()
	return true


## Whether a shot from its gun arm toward [param point] would get there (no terrain in the
## way; one-way tops count as bullets see them).
func _clear_shot(point: Vector2) -> bool:
	var from: Vector2 = global_position + Vector2(0.0, -_eye_height * 0.75)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	return PlayerCombat._shot_ray(space, from, point, GroundProbe.GROUND_MASK, exclude).is_empty()


## Melee fighter well above the target (more than chase_step_down: it wouldn't follow him
## down): now and then it gets brave and leaps down to him (see NpcDefinition.leap_chance).
## The leap lasts until it has come down to him (or 2.5 s).
func _update_leap(delta: float, to: Vector2) -> void:
	var def: NpcDefinition = definition
	if _leaping > 0.0:
		_leaping -= delta
		if is_on_floor() and to.y < chase_step_down * 0.5 and _leaping < 2.2:
			_leaping = 0.0  # down with him
		return
	if not is_on_floor() or to.y <= chase_step_down or absf(to.x) > def.aggro_range:
		_leap_timer = _rng.randf_range(def.leap_check.x, def.leap_check.y)
		return
	_leap_timer -= delta
	if _leap_timer > 0.0:
		return
	_leap_timer = _rng.randf_range(def.leap_check.x, def.leap_check.y)
	if _rng.randf() < def.leap_chance:
		_leaping = 2.5
		_flank_side = 0.0


## Running round to the target's other side (see NpcDefinition.flank_chance): runs at him and
## on past, hopping over him when close; gives up if the way is blocked.
func _flank(delta: float, to: Vector2, dist: float, too_close: float) -> void:
	_combat.block_held = false
	_combat.attack_held = false
	_hold_left = 0.0
	var way: float = _flank_side  # world direction: toward the side it is going to
	var crossing: bool = signf(-to.x) != _flank_side  # still on the old side
	wants_run = crossing and dist > too_close
	move_input = _clear_way(way, to.y)
	if move_input == 0.0:
		_flank_side = 0.0
		return
	_jump_wait -= delta
	if crossing and dist < too_close + 30.0 and is_on_floor() and _jump_wait <= 0.0:
		_jump_wait = 1.0
		jump_pressed = true
		_hold_jump = 0.3


## How many living fighters after [param target] stand on its [param side] (+1 right, -1 left).
func _side_count(target: Node2D, side: float) -> int:
	var count: int = 0
	for other: Node in get_tree().get_nodes_in_group(&"npcs"):
		var npc: NpcController = other as NpcController
		if npc == null or npc == self or npc._target != target or npc._act == Act.DEAD:
			continue
		var theirs: float = npc.global_position.x - target.global_position.x
		if signf(theirs) == side and absf(npc.global_position.y - global_position.y) < 60.0:
			count += 1
	return count


## How many fighters stand between it and [param target] (same side, nearer, about the
## same height): it hangs back behind them.
func _rank_near(target: Node2D) -> int:
	var mine: float = global_position.x - target.global_position.x
	var rank: int = 0
	for other: Node in get_tree().get_nodes_in_group(&"npcs"):
		var npc: NpcController = other as NpcController
		if npc == null or npc == self or npc._target != target or npc._act == Act.DEAD:
			continue
		var theirs: float = npc.global_position.x - target.global_position.x
		if signf(theirs) == signf(mine) and absf(theirs) < absf(mine) \
				and absf(npc.global_position.y - global_position.y) < 60.0:
			rank += 1
	return rank


## Shield up against the target's swings: it notices each swing aimed its way (in his
## reach, facing it), decides whether to block it (block_chance), raises the shield after
## its reaction time, and lowers it block_linger s after the swing.
func _update_block(delta: float, target: Node2D, target_combat: PlayerCombat, dist: float,
		reach: float) -> void:
	if not _has_shield or target_combat == null or _combat.get_held(HandItem.Hand.OFF) == null:
		_combat.block_held = false
		return
	var target_rig: HumanoidRig = target.get(&"rig") as HumanoidRig
	var facing_me: bool = target_rig == null \
		or float(target_rig.facing) * (global_position.x - target.global_position.x) > 0.0
	var threat: bool = target_combat.is_attacking() and facing_me and dist < reach * 1.4 + 80.0
	if threat and not _threat:
		_will_block = _rng.randf() < definition.block_chance
		_block_delay = _rng.randf_range(definition.block_reaction.x, definition.block_reaction.y)
	_threat = threat
	if threat:
		_block_delay -= delta
		if _will_block and _block_delay <= 0.0:
			_block_left = definition.block_linger
	else:
		_block_left -= delta
	# Not while swinging itself.
	_combat.block_held = (_block_left > 0.0 or _guard) and not _combat.is_busy()


## [param move] (-1..1) if it can go that way: hops up a step, stops at a wall it can't
## hop or a drop too deep (deeper drops are fine while chasing someone below).
func _clear_way(move: float, target_dy: float) -> float:
	if move == 0.0 or not is_on_floor():
		return move
	var way: int = 1 if move > 0.0 else -1
	var toward: bool = way * _dir > 0 or _escaping
	if is_on_wall() and get_wall_normal().x * way < 0.0:
		if _can_clear(way, step_up):
			jump_pressed = true
			_hold_jump = 0.35
			return move
		if toward and _can_clear(way, chase_jump_height):
			jump_pressed = true  # a full jump over a taller wall
			_hold_jump = 0.6
			return move
		return 0.0
	var drop: float = chase_step_down if target_dy > -40.0 and toward else step_down
	var at: Vector2 = global_position + Vector2(way * 30.0, 0.0)
	var query := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -20.0), at + Vector2(0.0, drop),
		collision_mask, [get_rid()])
	query.hit_from_inside = true
	if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		if _leaping > 0.0 and toward and definition != null:
			# Brave: off the edge if there's ground within leap_height, with a little hop.
			var deep := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -20.0),
				at + Vector2(0.0, definition.leap_height), collision_mask, [get_rid()])
			deep.hit_from_inside = true
			if not get_world_2d().direct_space_state.intersect_ray(deep).is_empty():
				jump_pressed = true
				_hold_jump = 0.12
				return move
		return 0.0
	return move


## Room to get over a wall [param height] px high going [param way]: nothing overhead,
## and clear ahead once raised.
func _can_clear(way: int, height: float) -> bool:
	if test_move(global_transform, Vector2(0.0, -height)):
		return false
	return not test_move(global_transform.translated(Vector2(0.0, -height)), Vector2(way * 30.0, 0.0))


## Another fighter after [param target] standing on it (within fighter_spacing, same
## height) and nearer the target (or as near, and older): the way to step to spread out
## (-1, 1), else 0.
func _spread_from(target: Node2D) -> float:
	var mine: float = absf(global_position.x - target.global_position.x)
	var spacing: float = fighter_spacing * rig.size
	for other: Node in get_tree().get_nodes_in_group(&"npcs"):
		var npc: NpcController = other as NpcController
		if npc == null or npc == self or npc._target != target or npc._act == Act.DEAD:
			continue
		var dx: float = global_position.x - npc.global_position.x
		if absf(dx) >= spacing or absf(npc.global_position.y - global_position.y) > 40.0:
			continue
		var theirs: float = absf(npc.global_position.x - target.global_position.x)
		if theirs < mine - 1.0 or (absf(theirs - mine) <= 1.0 and npc.get_instance_id() < get_instance_id()):
			# It is the one to move: back from the target (away from the other).
			return signf(global_position.x - target.global_position.x) if absf(dx) < 1.0 				else signf(dx)
	return 0.0


# --- Helpers ------------------------------------------------------------------------

## Standing in another NPC (any kind, on the same surface)? Steps a little away from it.
## Returns whether it did.
func _step_aside() -> bool:
	var nearest: Node2D = null
	var nearest_dx: float = INF
	for other: Node in get_tree().get_nodes_in_group(&"npcs"):
		if other == self or other.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var npc: NpcController = other as NpcController
		if npc == null or npc._act == Act.DEAD:
			continue
		var dx: float = global_position.x - npc.global_position.x
		if absf(dx) < absf(nearest_dx) and absf(npc.global_position.y - global_position.y) < 24.0:
			nearest = npc
			nearest_dx = dx
	if nearest == null or absf(nearest_dx) > crowd_distance * rig.size:
		return false
	var away: float = signf(nearest_dx) if absf(nearest_dx) > 1.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
	var target: float = clampf(global_position.x + away * _rng.randf_range(step_aside.x, step_aside.y),
		_limits.x, _limits.y)
	if absf(target - global_position.x) < 8.0:
		return false  # against an edge it knows: the other one moves instead
	_start(Act.WALK)
	_target_x = target
	_dir = 1 if target > global_position.x else -1
	_speed_share = amble.x
	return true


## Stopped by a drop or a wall it can't hop: remembers the edge, and pauses.
func _blocked() -> void:
	if _dir > 0:
		_limits.y = global_position.x - 4.0
	else:
		_limits.x = global_position.x + 4.0
	_start(Act.IDLE)


## A point ahead (where it faces), [param down] px below eye height.
func _ahead(down: float) -> Vector2:
	return global_position + Vector2(_dir * 400.0, -_eye_height + down)


## Drops one from under its hips, landing a little behind its feet.
func _poop() -> void:
	var hip: Vector2 = (rig.find_child("Hip") as Node2D).global_position
	var behind: float = -float(rig.facing) * poop_back * rig.size
	pooped.emit(Vector2(hip.x + behind, hip.y), Vector2(global_position.x + behind, global_position.y), z_index)


## A group mate close by that is just pausing (free to chat), or null.
func _free_mate() -> NpcController:
	for mate: Variant in mates:
		if not is_instance_valid(mate):
			continue
		var other: NpcController = mate
		if other._act == Act.IDLE and other.is_on_floor() and is_on_floor() \
				and absf(other.global_position.x - global_position.x) < chat_distance \
				and absf(other.global_position.y - global_position.y) < 40.0:
			return other
	return null


## Whether [param x] is within personal space of a mate or where a mate is walking to.
func _crowded(x: float) -> bool:
	for mate: Variant in mates:
		if not is_instance_valid(mate):
			continue
		var other: NpcController = mate
		if absf(other.global_position.x - x) < personal_space:
			return true
		if other._act == Act.WALK and absf(other._target_x - x) < personal_space:
			return true
	return false


## Ground a step ahead, no more than step_down below (or a wall: handled as a step up).
## A ray, not test_move: test_move from a shifted spot misses one-way mesa tops.
func _ground_ahead() -> bool:
	var at: Vector2 = global_position + Vector2(_dir * 30.0, 0.0)
	var query := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -20.0), at + Vector2(0.0, step_down),
		collision_mask, [get_rid()])
	query.hit_from_inside = true  # starting inside a step up counts as ground
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Room to hop onto what blocks it: nothing overhead, and clear ahead once raised.
func _can_hop_up() -> bool:
	if test_move(global_transform, Vector2(0.0, -step_up)):
		return false
	return not test_move(global_transform.translated(Vector2(0.0, -step_up)), Vector2(_dir * 30.0, 0.0))
