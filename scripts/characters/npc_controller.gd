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

enum Act { IDLE, WALK, LOOK_AROUND, FIDGET, HOP, SQUAT, CHAT, LISTEN, HURT, DEAD }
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
@export var ragdoll_settings: RagdollSettings = preload("res://resources/characters/ragdoll_settings.tres")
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
var max_health: float = 60.0
var health: float = 60.0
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
	_health_bar.z_index = RigPainter.RIG_Z + 60  # over its own body (relative to its depth)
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


# --- Acts ---------------------------------------------------------------------------

## Hit (see [MeleeHit]): knocked back (smaller ones fly further), flashes white, the body
## reacts ([method HumanoidRig.react_to_hit]); it drops what it was doing, turns to look
## at the attacker and stays wary a moment before going back to its business.
func take_hit(hit: MeleeHit) -> void:
	if _act == Act.DEAD:
		return
	if _act == Act.CHAT or _act == Act.LISTEN:
		_end_chat()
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
	collision_layer = 0  # nothing can hit it any more
	died.emit(self)
	if physics_ragdoll:
		var speed: float = knockback_speed(hit.knockback_distance / maxf(rig.size, 0.5), hit.knockback_lift, 0.3)
		var push := Vector2(speed * signf(hit.knockback_distance), -speed * maxf(hit.knockback_lift, 0.0))
		var ragdoll: PhysicsRagdoll = die_as_ragdoll(RagdollHit.make(hit.point, push,
				RagdollHit.Kind.HEAVY if hit.heavy else RagdollHit.Kind.MELEE))
		if definition != null and randf() < definition.decapitation_chance:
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


## Dies as a physics ragdoll ([PhysicsRagdoll]) hit by [param hit] (may be null). Also
## used by the ragdoll bench for other kinds of hits.
func die_as_ragdoll(hit: RagdollHit) -> PhysicsRagdoll:
	if _act != Act.DEAD:
		_start(Act.DEAD)
		collision_layer = 0
	set_physics_process(false)
	var ragdoll := PhysicsRagdoll.new()
	ragdoll.name = "PhysicsRagdoll"
	add_child(ragdoll)
	ragdoll.settled.connect(_on_ragdoll_settled)
	ragdoll.start(rig, ragdoll_settings, z_index, hit)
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
