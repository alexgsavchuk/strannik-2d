class_name Ragdoll
extends Node
## Death for a character on the shared rig: a short death animation ([enum Death]), then a
## ragdoll that takes the body's motion from the animation (or a throw) and falls, tumbles
## and comes to rest on the world. Add it as a child of the [HumanoidRig] and call
## [method die].
##
## The ragdoll is a point-and-stick (Verlet) body: two points per bone (its origin and its
## end). The torso (hips, chest, head, and where the arms and legs attach) is one rigid
## piece: its points are fitted back to their shape every pass, so it moves, tumbles and
## lands as a whole. The limbs hang from it by sticks (each bone's length and place on its
## parent) with joint limits (knees and elbows bend one way); they follow the torso and
## the ground but never push the torso around, so a leg folding against the ground can't
## shove the body (no jitter, no pops). Each point is a small circle colliding with the
## world (rays from where it was to where it goes): solid ground and walls, the top of
## one-way surfaces (crates, mesa tops) only, and only surfaces at the character's own
## depth. Every tick the bones are turned to match the points, so the painted limbs follow.

enum Death {
	COLLAPSE,  ## Crumples where it stands.
	FALL_BACK,  ## Topples backward right away.
	FALL_FORWARD,  ## Topples forward right away.
	SWAY_BACK,  ## Sways on its feet a moment, then topples backward.
	SWAY_FORWARD,  ## Sways, then topples forward.
	KNEES_FORWARD,  ## Drops to its knees, then tips forward.
	KNEES_BACK,  ## Drops to its knees, then tips backward.
}

## The ragdoll came to rest.
signal settled

@export_group("Animation")
## Seconds of swaying (min, max), of dropping to the knees, of kneeling, and of the
## topple before the ragdoll takes over; how far (rad) it tips in that time.
@export var sway_time: Vector2 = Vector2(0.9, 1.5)
@export var kneel_drop_time: float = 0.28
@export var kneel_hold_time: Vector2 = Vector2(0.35, 0.7)
@export var topple_time: float = 0.24
@export var topple_angle: float = 0.4

@export_group("Ragdoll")
@export var gravity: float = 2200.0
## Velocity kept per tick (air drag), and share of sliding speed kept on contact.
@export_range(0.9, 1.0) var damping: float = 0.996
@export_range(0.0, 1.0) var friction: float = 0.15
## Collision radius (px, at size 1) of limb points and of the head's top.
@export var point_radius: float = 6.0
@export var head_radius: float = 11.0
## Constraint passes per tick.
@export var iterations: int = 16
## Share of the torso's sideways speed kept when the ragdoll takes over from an animation.
@export_range(0.0, 1.0) var topple_travel: float = 0.25
## Share of a limb's (and the head's) own swing, relative to the torso, kept per tick: low,
## so they hang limp.
@export_range(0.0, 1.0) var limb_keep: float = 0.82
## On the ground, the torso turns toward lying flat at this rate (share of the remaining
## angle per tick, at most flat_turn_max rad), about its lowest point; not where that would
## push it into the ground or a wall (slumped in a corner, it stays slumped).
@export_range(0.0, 1.0) var flat_turn: float = 0.15
@export var flat_turn_max: float = 0.07
## Spin (rad per tick) given to a torso that can't lie down the nearer way (sitting against
## a wall on crates), so it topples over the other way.
@export var other_way_spin: float = 0.06
## Against a wall: a torso still tilted more than slump_min_tilt (rad) from flat with a wall
## within slump_wall_reach (px, at size 1) of its hips slumps against it, chest leaning
## into it slump_lean (rad) from upright.
@export var slump_min_tilt: float = 0.6
@export var slump_wall_reach: float = 50.0
@export var slump_lean: float = 0.5
## Share of the torso's sideways speed kept per tick while it touches the ground.
@export_range(0.0, 1.0) var torso_ground_keep: float = 0.7
## Most a joint limit turns a bone back per pass (rad).
@export var limit_step: float = 0.06
## A point on the ground that would slide less than this (px per tick) sticks instead.
@export var stick_slip: float = 1.5
## Share of the way the bones turn toward the points each tick (1 = at once).
@export_range(0.1, 1.0) var bone_follow: float = 0.6
## Once it has been down this long (s), its motion dies away over calm_time (s): the
## damping strengthens to calm_damping, so a body at rest doesn't shiver.
@export var calm_after: float = 0.25
@export var calm_time: float = 0.45
@export_range(0.5, 1.0) var calm_damping: float = 0.75
## Fastest a point may move (px per tick), so nothing can fly off.
@export var max_step: float = 30.0
## At rest when no point moves more than this (px per tick) for rest_ticks ticks.
@export var rest_speed: float = 0.8
@export var rest_ticks: int = 20
## At rest once it has been down rest_after_landing.x s with the hips barely moving, and
## in any case rest_after_landing.y s after it first touched the ground.
@export var rest_after_landing: Vector2 = Vector2(0.5, 1.1)
## Give up and call it settled after this long (s).
@export var max_time: float = 2.5

const _GROUND_MASK: int = 1
## Joint limits as the child bone's rotation in its parent's frame (rig space, facing
## right; see humanoid_rig.tscn): [child bone, low, high].
const _LIMITS: Array = [
	[&"Torso", -2.1, -0.25],  # spine: folds forward a lot, back a little
	[&"Head", -0.6, 0.8],
	# shoulders: forward up to ~30° short of overhead, back ~57° (down is PI)
	[&"UpperArmBack", PI - 2.6, PI + 1.0], [&"UpperArmFront", PI - 2.6, PI + 1.0],
	# hips: thighs swing forward freely, back at most ~15° past parallel with the torso
	# (PI/2 is parallel, pointing down; less is forward)
	[&"ThighBack", -1.2, PI * 0.5 + 0.26], [&"ThighFront", -1.2, PI * 0.5 + 0.26],
	[&"ShinBack", 0.0, 2.8], [&"ShinFront", 0.0, 2.8],  # knees: straight or bent back, never forward
	# ankles (-PI/2 is the foot square to the shin): toes up ~20°, pointed down ~47°
	[&"FootBack", -1.92, -0.75], [&"FootFront", -1.92, -0.75],
	[&"ForearmBack", -2.6, 0.0], [&"ForearmFront", -2.6, 0.0],  # elbows: straight or bent forward
	[&"HandBack", -0.25, 0.25], [&"HandFront", -0.25, 0.25],  # wrists stay near straight
]

var rig: HumanoidRig
## The character's body (it stops moving once the ragdoll takes over).
var body: PlayerController

var _death: Death = Death.COLLAPSE
var _phase: int = 0  # 0 animating, 1 ragdoll, 2 at rest
var _time: float = 0.0
var _sway_length: float = 1.0
var _hold_length: float = 0.5
var _dir: float = 1.0  # +1 forward, -1 back (the way it faces)
var _tip_from: float = 0.0
var _bones: Array[Bone2D] = []
var _parents: PackedInt32Array = []
var _pos := PackedVector2Array()
var _prev := PackedVector2Array()
var _last := PackedVector2Array()  # the bone points last tick, while animating
var _radius := PackedFloat32Array()
var _links: Array[Vector3] = []  # (a, b, length)
var _limits: Array[Vector3] = []  # (child bone index, low, high); parent from _parents
var _flip: float = 1.0
var _depth: int = 0
var _still: int = 0
var _ragdoll_time: float = 0.0
var _flat_other_way: bool = false
var _flat_target: float = 0.0  # the level angle (0 or PI) chosen when lying down the other way
var _turning: bool = false  # turning toward flat (or a slump) this tick: not at rest yet
var _slump_side: int = 0  # the wall it slumps against (+1 right, -1 left), 0 none
var _grounded_time: float = -1.0  # time since the body first touched the ground (-1: not yet)
var _rng := RandomNumberGenerator.new()
## The torso's points (hip and chest bones' origins and ends, and the shoulders' and hips'
## joints), held rigid; their shape (offsets from their center) at the start. The head is
## a limb: it hangs from the neck.
const _CORE: Array[int] = [0, 1, 2, 3, 6, 12, 18, 24]
var _is_core := PackedByteArray()
var _bone_limits: Dictionary = {}  # bone index -> Vector2(low, high)
var _core_shape := PackedVector2Array()


## Starts dying: plays [param death], then ragdolls. [param throw] (px/s) instead skips
## the animation and ragdolls at once, flung that way (a heavy killing hit).
func die(death: Death, throw: Vector2 = Vector2.ZERO) -> void:
	_rng.randomize()
	_death = death
	_depth = body.z_index if body != null else 0
	for bone_name: StringName in HumanoidRig.BONES:
		var bone: Bone2D = rig.find_child(String(bone_name), true, false) as Bone2D
		_bones.append(bone)
	for bone: Bone2D in _bones:
		_parents.append(_bones.find(bone.get_parent() as Bone2D))
	_sway_length = _rng.randf_range(sway_time.x, sway_time.y)
	_hold_length = _rng.randf_range(kneel_hold_time.x, kneel_hold_time.y)
	_dir = -1.0 if death in [Death.FALL_BACK, Death.SWAY_BACK, Death.KNEES_BACK] else 1.0
	rig.clear_arm_override(&"Front")
	rig.clear_arm_override(&"Back")
	if throw != Vector2.ZERO:
		_start_ragdoll(throw)
	elif death == Death.COLLAPSE:
		_start_ragdoll(Vector2.ZERO)
	else:
		rig.posed.connect(_animate)


## Which deaths suit a character with walls [param wall_behind] / [param wall_ahead] of it
## (it doesn't topple into a wall).
static func allowed(wall_behind: bool, wall_ahead: bool) -> Array[Death]:
	var deaths: Array[Death] = [Death.COLLAPSE, Death.KNEES_FORWARD, Death.KNEES_BACK]
	if not wall_ahead:
		deaths.append_array([Death.FALL_FORWARD, Death.SWAY_FORWARD])
	else:
		deaths.erase(Death.KNEES_FORWARD)
	if not wall_behind:
		deaths.append_array([Death.FALL_BACK, Death.SWAY_BACK])
	else:
		deaths.erase(Death.KNEES_BACK)
	return deaths


## Whether solid ground (a wall: not a one-way top) is within [param distance] px of
## [param from] toward [param direction] (world x sign), at depth [param depth].
static func wall_near(space: PhysicsDirectSpaceState2D, from: Vector2, direction: float, distance: float,
		depth: int) -> bool:
	var exclude: Array[RID] = []
	for attempt: int in 3:
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(direction * distance, 0.0),
			_GROUND_MASK, exclude)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return false
		if _counts(hit, depth) and not _one_way(hit):
			return true
		exclude.append(hit.rid)
	return false


# --- Animation ----------------------------------------------------------------------

## Runs after the rig poses each tick, until the ragdoll takes over.
func _animate() -> void:
	var delta: float = get_physics_process_delta_time()
	_time += delta
	var facing: float = float(rig.facing)
	match _death:
		Death.FALL_BACK, Death.FALL_FORWARD:
			_limp(1.0)
			_topple(_time, 0.0)
		Death.SWAY_BACK, Death.SWAY_FORWARD:
			var w: float = smoothstep(0.0, 0.3, _time)
			_limp(w)
			if _time < _sway_length:
				# Unsteady: rocking more and more, head lolling.
				var grow: float = 0.5 + _time / _sway_length
				rig.rotation = facing * sin(_time * 5.0) * 0.06 * grow
				_tip_from = rig.rotation * facing
				_bones[2].rotation += (0.25 + 0.15 * sin(_time * 3.1)) * w
				_bones[1].rotation += 0.08 * sin(_time * 4.3) * w
			else:
				_topple(_time - _sway_length, _tip_from)
		Death.KNEES_FORWARD, Death.KNEES_BACK:
			_limp(1.0)
			var w: float = smoothstep(0.0, 1.0, _time / kneel_drop_time)
			_kneel(w)
			var hold_end: float = kneel_drop_time + _hold_length
			if _time >= hold_end:
				_topple(_time - hold_end, 0.0)
	_record()


## Arms hanging limp, head dropping.
func _limp(weight: float) -> void:
	rig.set_arm_override(&"Front", 0.1, 0.2, 0.0, weight * 0.8)
	rig.set_arm_override(&"Back", -0.05, 0.25, 0.0, weight * 0.8)


## Tips over (around the feet) the chosen way, faster and faster; when the time's up the
## ragdoll carries on with that motion.
func _topple(t: float, from_angle: float) -> void:
	var share: float = t / maxf(topple_time, 0.01)
	rig.rotation = float(rig.facing) * (from_angle + _dir * topple_angle * share * share)
	if share >= 1.0:
		_start_ragdoll(Vector2.ZERO)


## Kneeling, blended in by [param weight]: thighs straight down, shins and feet back along
## the ground, the hips lowered so the knees touch it, the chest a little forward.
func _kneel(weight: float) -> void:
	for i: int in [9, 12]:  # ThighBack, ThighFront
		_bones[i].rotation = lerp_angle(_bones[i].rotation, PI * 0.5 - (0.12 if i == 12 else -0.05), weight)
		_bones[i + 1].rotation = lerp_angle(_bones[i + 1].rotation, 1.55, weight)
		_bones[i + 2].rotation = lerp_angle(_bones[i + 2].rotation, -1.0, weight)
	_bones[1].rotation = lerp_angle(_bones[1].rotation, -PI * 0.5 + 0.22, weight)
	_bones[2].rotation += 0.3 * weight
	# Lower the whole rig so the lower knee rests on the ground.
	var knee: float = maxf(_bones[10].global_position.y, _bones[13].global_position.y)
	var ground: float = body.global_position.y - point_radius * rig.size
	body.rig_offset.y += (ground - knee)
	rig.position.y += (ground - knee)


# --- Ragdoll ------------------------------------------------------------------------

func _start_ragdoll(throw: Vector2) -> void:
	if rig.posed.is_connected(_animate):
		rig.posed.disconnect(_animate)
	rig.frozen = true
	if body != null:
		body.set_physics_process(false)
	_flip = signf(rig.global_transform.determinant())
	_pos = _bone_points()
	_prev = _last if _last.size() == _pos.size() else _pos.duplicate()
	var dt: float = get_physics_process_delta_time()
	if throw != Vector2.ZERO:
		for i: int in _pos.size():
			# The upper body flies a little ahead of the legs, so it tumbles.
			var upper: bool = i >= 2 and i < 18
			_prev[i] = _pos[i] - (throw * (1.15 if upper else 0.85)) * dt
	elif _death == Death.COLLAPSE:
		# Knees buckle forward so the legs fold the right way.
		for knee: int in [20, 26]:  # ShinBack, ShinFront origins
			_prev[knee] = _pos[knee] - Vector2(float(rig.facing) * 70.0, 20.0) * dt
	_radius.resize(_pos.size())
	for i: int in _pos.size():
		_radius[i] = point_radius * rig.size
	_radius[5] = head_radius * rig.size  # the top of the head
	_radius[4] = head_radius * 0.8 * rig.size
	_links.clear()
	for b: int in _bones.size():
		_link(2 * b, 2 * b + 1)
		var p: int = _parents[b]
		if p >= 0:
			_link(2 * b, 2 * p)
			_link(2 * b, 2 * p + 1)
	# Links inside the torso aren't needed: it is kept rigid by fitting (_fit_core).
	_is_core.resize(_pos.size())
	_is_core.fill(0)
	for i: int in _CORE:
		_is_core[i] = 1
	_links = _links.filter(func(link: Vector3) -> bool: return not (_is_core[int(link.x)] == 1 and _is_core[int(link.y)] == 1))
	var center: Vector2 = _core_center()
	_core_shape.clear()
	for i: int in _CORE:
		_core_shape.append(_pos[i] - center)
	_limits.clear()
	for limit: Array in _LIMITS:
		var b: int = HumanoidRig.BONES.find(limit[0])
		# The spine and neck are inside the rigid torso.
		if _is_core[2 * b] == 1 and _is_core[2 * b + 1] == 1:
			continue
		_limits.append(Vector3(b, limit[1], limit[2]))
		_bone_limits[b] = Vector2(limit[1], limit[2])
	_raise_front_leg()
	if throw == Vector2.ZERO:
		# Toppling over pivots on the feet: keep the spin, drop most of the sideways travel
		# (with the legs not pushing the torso, it would otherwise slide off).
		var drift: float = 0.0
		for i: int in _CORE:
			drift += _pos[i].x - _prev[i].x
		drift /= float(_CORE.size())
		for i: int in _pos.size():
			_prev[i].x += drift * (1.0 - topple_travel)
	_lift_clear()
	_phase = 1


func _link(a: int, b: int) -> void:
	_links.append(Vector3(a, b, _pos[a].distance_to(_pos[b])))


## Each bone's origin and end (world), in bone order: [O0, E0, O1, E1, ...].
func _bone_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for bone: Bone2D in _bones:
		points.append(bone.global_position)
		points.append(bone.global_transform * Vector2(bone.get_length(), 0.0))
	return points


func _record() -> void:
	_last = _bone_points()


## Lying dead, the near (front) leg draws over the torso: its parts are raised just above
## the torso's sprite, keeping their own order (thigh over shin over foot).
func _raise_front_leg() -> void:
	var torso: Node = rig.find_child("TorsoSprite", true, false)
	var top: int = (torso as CanvasItem).z_index if torso is CanvasItem else 110
	var parts: Array[StringName] = [&"FootFrontSprite", &"ShinFrontSprite", &"ThighFrontSprite"]
	for k: int in parts.size():
		var sprite: CanvasItem = rig.find_child(String(parts[k]), true, false) as CanvasItem
		if sprite != null:
			sprite.z_index = top + 1 + k


## Moves points that start inside the ground (or closer to it than their radius) up out of
## it, each on its own (a heel the topple dipped into the ground), so the body doesn't pop
## up; the torso as a whole, by its deepest point. Otherwise a point's first ray would start
## inside and miss.
func _lift_clear() -> void:
	var space: PhysicsDirectSpaceState2D = rig.get_world_2d().direct_space_state
	var core_lift: float = 0.0
	for i: int in _pos.size():
		var hit: Dictionary = _cast(space, _pos[i] - Vector2(0.0, 48.0), _pos[i] + Vector2(0.0, _radius[i]))
		if hit.is_empty() or (_one_way(hit) and (hit.position as Vector2).y < _pos[i].y):
			continue  # nothing, or already below a one-way top (inside a crate): it passes through
		var lift: float = _pos[i].y - ((hit.position as Vector2).y - _radius[i])
		if lift <= 0.0:
			continue
		if _is_core[i] == 1:
			core_lift = maxf(core_lift, lift)
		else:
			_pos[i].y -= lift
			_prev[i].y -= lift
	if core_lift > 0.0:
		for i: int in _CORE:
			_pos[i].y -= core_lift
			_prev[i].y -= core_lift


func _core_center() -> Vector2:
	var sum := Vector2.ZERO
	for i: int in _CORE:
		sum += _pos[i]
	return sum / float(_CORE.size())


## Fits the torso's points back to their shape: the best rotation about their center
## (2D shape matching), keeping where the center is.
func _fit_core() -> void:
	var center: Vector2 = _core_center()
	var cross: float = 0.0
	var dot: float = 0.0
	for k: int in _CORE.size():
		var now: Vector2 = _pos[_CORE[k]] - center
		var shape: Vector2 = _core_shape[k]
		cross += shape.x * now.y - shape.y * now.x
		dot += shape.x * now.x + shape.y * now.y
	var angle: float = atan2(cross, dot)
	for k: int in _CORE.size():
		_pos[_CORE[k]] = center + _core_shape[k].rotated(angle)


func _physics_process(delta: float) -> void:
	if _phase != 1:
		return
	_ragdoll_time += delta
	var space: PhysicsDirectSpaceState2D = rig.get_world_2d().direct_space_state
	var start := _pos.duplicate()
	var was_inside: bool = _core_inside(space)  # (already in a wall: free to move out of it)
	# Verlet: keep the motion, add gravity.
	var fall: Vector2 = Vector2(0.0, gravity * delta * delta)
	if _grounded_time >= 0.0:
		_grounded_time += delta
	var calm: float = smoothstep(calm_after, calm_after + calm_time, _grounded_time)
	var keep: float = lerpf(damping, calm_damping, calm)
	# Limbs and head go limp: their swing relative to the torso dies away fast, so gravity
	# pulls them down instead of them wheeling round.
	var torso_motion := Vector2.ZERO
	for i: int in _CORE:
		torso_motion += _pos[i] - _prev[i]
	torso_motion /= float(_CORE.size())
	for i: int in _pos.size():
		var moved: Vector2 = (_pos[i] - _prev[i]) * keep
		if _is_core[i] == 0:
			moved = torso_motion * keep + (moved - torso_motion * keep) * limb_keep
		moved = moved.limit_length(max_step)
		_prev[i] = _pos[i]
		_pos[i] += moved + fall
	for pass_index: int in iterations:
		_fit_core()
		_solve_links()
		_solve_limits()
	# Collide: each point may only get from where it was to where it went.
	var biggest: float = 0.0
	for i: int in _pos.size():
		var motion: Vector2 = _pos[i] - start[i]
		var length: float = motion.length()
		var hit: Dictionary = {}
		if length >= 0.0001:
			hit = _cast(space, start[i], _pos[i] + motion / length * _radius[i])
		if not hit.is_empty():
			var normal: Vector2 = hit.normal
			if normal == Vector2.ZERO:
				_pos[i] = start[i]
			else:
				_pos[i] = (hit.position as Vector2) + normal * _radius[i]
				# Drop the speed into the surface, keep some of the slide.
				var velocity: Vector2 = _pos[i] - _prev[i]
				var along: Vector2 = velocity - normal * velocity.dot(normal)
				_prev[i] = _pos[i] - along * friction
			# Pushed out into a neighboring solid (at a corner)? Stay where it was: a point
			# left inside the ground would miss it next tick and fall through.
			if _inside(space, _pos[i]):
				_pos[i] = start[i]
				_prev[i] = start[i]
		# Static friction: a point resting on the ground that would only slide a little
		# (the joints nudging a limb lying there) stays put, so bodies at rest don't creep.
		var ground: Dictionary = _cast(space, _pos[i] - Vector2(0.0, 1.0), _pos[i] + Vector2(0.0, _radius[i] + 1.5))
		if not ground.is_empty() and (ground.normal as Vector2).y < -0.5:
			if _grounded_time < 0.0:
				_grounded_time = 0.0
			var normal: Vector2 = ground.normal
			var slip: Vector2 = (_pos[i] - start[i]) - normal * (_pos[i] - start[i]).dot(normal)
			if slip.length() < stick_slip:
				_pos[i] -= slip
				_prev[i] = _pos[i]
	# The torso stays one rigid piece after its points' collisions; if fitting it leaves
	# a point in the ground, the torso rises by the deepest one (a small amount), or if
	# that is too much, stays where it was.
	_fit_core()
	_settle_core(space, start)
	if not was_inside and _core_inside(space):
		# Fitting pushed it into a wall: the torso stays where it was this tick.
		for i: int in _CORE:
			_pos[i] = start[i]
			_prev[i] = start[i]
	# Ground friction for the torso as a whole (its points' own friction is undone by fitting).
	var touching: bool = false
	for i: int in _CORE:
		if not _cast(space, _pos[i] - Vector2(0.0, 1.0), _pos[i] + Vector2(0.0, _radius[i] + 2.0)).is_empty():
			touching = true
			break
	if touching:
		for i: int in _CORE:
			_prev[i].x = _pos[i].x - (_pos[i].x - _prev[i].x) * torso_ground_keep
		_lie_flat(space)
	for i: int in _pos.size():
		biggest = maxf(biggest, _pos[i].distance_to(start[i]))
	_apply_bones()
	_still = _still + 1 if biggest < rest_speed else 0
	var hip_speed: float = _pos[0].distance_to(start[0])
	var lying: bool = _grounded_time > rest_after_landing.x and hip_speed < 1.5
	if (not _turning and (_still >= rest_ticks or lying or _grounded_time > rest_after_landing.y)) 			or _ragdoll_time > max_time:
		_phase = 2
		settled.emit()


## Lifts the torso out of the ground if its fit left a point in it (see _physics_process).
func _settle_core(space: PhysicsDirectSpaceState2D, start: PackedVector2Array) -> void:
	var lift: float = 0.0
	for i: int in _CORE:
		var hit: Dictionary = _cast(space, _pos[i] - Vector2(0.0, _radius[i] + 16.0), _pos[i] + Vector2(0.0, _radius[i]))
		if hit.is_empty() or (hit.normal as Vector2).y > -0.5:
			continue
		if _one_way(hit) and start[i].y + _radius[i] > (hit.position as Vector2).y + 1.0:
			continue  # it was already below that crate top (inside the crate): passes through
		lift = maxf(lift, _pos[i].y - ((hit.position as Vector2).y - _radius[i]))
	if lift <= 0.0:
		return
	if lift > 12.0:
		for i: int in _CORE:
			_pos[i] = start[i]
			_prev[i] = start[i]
		return
	for i: int in _CORE:
		_pos[i].y -= lift
		_prev[i].y = minf(_prev[i].y, _pos[i].y)  # no bounce from the lift


## Turns the torso a little toward lying flat (its hip-to-chest line level) about its
## lowest point, unless that would push it into something solid (then it tries the other
## way round, e.g. away from a cliff it sits against on crates). If it came to rest against
## a wall still fairly upright (more than slump_min_tilt from flat, hips near the wall), it
## slumps back against the wall instead: chest leaning into it by slump_lean from upright.
func _lie_flat(space: PhysicsDirectSpaceState2D) -> void:
	var axis: Vector2 = _pos[3] - _pos[0]  # hip origin to chest end
	var angle: float = axis.angle()
	var to_flat: float = angle_difference(angle, 0.0)
	var other: float = angle_difference(angle, PI)
	var other_target: float = PI
	if absf(other) < absf(to_flat):
		var swap: float = to_flat
		to_flat = other
		other = swap
		other_target = 0.0
	if _flat_other_way:
		# The nearer way was blocked (a wall there): lie down the way chosen then (kept, so
		# it doesn't flip back when the torso passes upright).
		to_flat = angle_difference(angle, _flat_target)
	if _slump_side == 0 and absf(to_flat) > slump_min_tilt and not _near_crates(space):
		_slump_side = _wall_side(space)
	if _slump_side != 0:
		to_flat = angle_difference(angle, -PI * 0.5 + float(_slump_side) * slump_lean)
	_turning = false
	if absf(to_flat) < 0.01:
		return
	var turn: float = clampf(to_flat * flat_turn, -flat_turn_max, flat_turn_max)
	var pivot: Vector2 = _pos[_CORE[0]]
	for i: int in _CORE:
		if _pos[i].y > pivot.y:
			pivot = _pos[i]
	var before := PackedVector2Array()
	var before_prev := PackedVector2Array()
	for i: int in _CORE:
		before.append(_pos[i])
		before_prev.append(_prev[i])
		_pos[i] = pivot + (_pos[i] - pivot).rotated(turn)
		_prev[i] = pivot + (_prev[i] - pivot).rotated(turn)
	var blocked: bool = _core_inside(space) and not _core_inside_at(space, before)
	if not blocked:
		for i: int in _CORE:
			if i == 0 or _pos[i] == pivot:
				continue
			var hit: Dictionary = _cast(space, _pos[i] - Vector2(0.0, _radius[i] + 8.0), _pos[i] + Vector2(0.0, _radius[i] * 0.5))
			if not hit.is_empty() and _one_way(hit) and before[_CORE.find(i)].y + _radius[i] > (hit.position as Vector2).y + 1.0:
				continue  # a crate top it is already below (inside the crate) doesn't stop it
			if not hit.is_empty():
				blocked = true  # it would dig into the ground: resting against something
				break
	if blocked and _slump_side == 0 and not _flat_other_way and absf(to_flat) > 0.3:
		_flat_other_way = true  # lie down the other way: tip it over, away from what blocked it
		_flat_target = other_target
		var spin: float = -signf(to_flat) * other_way_spin
		for i: int in _CORE:
			_prev[i] = pivot + (_prev[i] - pivot).rotated(-spin)
	_turning = absf(to_flat) > 0.05 and (not blocked or _flat_other_way and absf(to_flat) > 0.3)
	if blocked:
		for k: int in _CORE.size():
			var i: int = _CORE[k]
			_pos[i] = before[k]
			_prev[i] = before_prev[k]


## Whether crates (one-way shapes) are within slump_wall_reach of the hips: dying in or on
## a crate stack, the body lies flat across the crates rather than slumping.
func _near_crates(space: PhysicsDirectSpaceState2D) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = slump_wall_reach * rig.size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, _pos[0])
	query.collision_mask = _GROUND_MASK
	for result: Dictionary in space.intersect_shape(query, 16):
		if _counts(result, _depth) and _one_way(result) and not (result.collider as Object).has_meta(&"stand_z"):
			return true
	return false


## Which side (+1 right, -1 left, 0 none) has a wall right by the hips, at the body's depth.
func _wall_side(space: PhysicsDirectSpaceState2D) -> int:
	var from: Vector2 = _pos[0] - Vector2(0.0, 10.0 * rig.size)
	var reach: float = slump_wall_reach * rig.size
	for side: int in [-1, 1]:
		if wall_near(space, from, float(side), reach, _depth):
			return side
	return 0


## Whether any of [param points] (the torso's, in _CORE order) is inside solid ground.
func _core_inside_at(space: PhysicsDirectSpaceState2D, points: PackedVector2Array) -> bool:
	for point: Vector2 in points:
		if _inside(space, point):
			return true
	return false


## Whether any torso point is inside solid ground (a wall the fit pushed it into).
func _core_inside(space: PhysicsDirectSpaceState2D) -> bool:
	for i: int in _CORE:
		if _inside(space, _pos[i]):
			return true
	return false


## Sticks: a limb point hanging from the torso moves alone (the torso doesn't feel it);
## between two limb points, both move half.
func _solve_links() -> void:
	for link: Vector3 in _links:
		var a: int = int(link.x)
		var b: int = int(link.y)
		var offset: Vector2 = _pos[b] - _pos[a]
		var length: float = offset.length()
		if length < 0.0001:
			continue
		var error: Vector2 = offset * ((length - link.z) / length)
		if _is_core[a] == 1:
			_pos[b] -= error
		elif _is_core[b] == 1:
			_pos[a] += error
		else:
			_pos[a] += error * 0.5
			_pos[b] -= error * 0.5


## Keeps each limited joint's bend within its range: the child bone's end swings back.
func _solve_limits() -> void:
	for limit: Vector3 in _limits:
		var c: int = int(limit.x)
		var p: int = _parents[c]
		if p < 0:
			continue
		var parent_dir: Vector2 = _pos[2 * p + 1] - _pos[2 * p]
		var origin: Vector2 = _pos[2 * c]
		var child_dir: Vector2 = _pos[2 * c + 1] - origin
		if parent_dir.length_squared() < 0.01 or child_dir.length_squared() < 0.01:
			continue
		var bend: float = _flip * angle_difference(parent_dir.angle(), child_dir.angle())
		# Inside the range (measured around its middle, so a range may cross ±PI)?
		if absf(angle_difference((limit.y + limit.z) * 0.5, bend)) <= (limit.z - limit.y) * 0.5:
			continue
		# Back to the nearer end of the range (around the circle, so a bend past ±PI
		# doesn't snap the long way round): the child's end and the parent's point farther
		# from the joint (its origin, or its end where it starts at the joint, as the hip
		# does) both turn about the joint, half each, so the fix doesn't push the body along.
		var to_low: float = angle_difference(bend, limit.y)
		var to_high: float = angle_difference(bend, limit.z)
		# Capped per pass: a big turn at once would become a burst of speed.
		var fix: float = clampf((to_low if absf(to_low) < absf(to_high) else to_high) * 0.5,
			-limit_step, limit_step)
		var far: int = 2 * p if _pos[2 * p].distance_squared_to(origin) > _pos[2 * p + 1].distance_squared_to(origin) 			else 2 * p + 1
		if _is_core[far] == 1:
			# The torso doesn't give: the limb turns the whole way.
			_pos[2 * c + 1] = origin + child_dir.rotated(_flip * fix * 2.0)
		else:
			_pos[2 * c + 1] = origin + child_dir.rotated(_flip * fix)
			_pos[far] = origin + (_pos[far] - origin).rotated(-_flip * fix)


## Turns each bone (parents first) toward its points; only the root (the hip) is moved.
## So every joint stays exactly where the rig has it (a child bone keeps its place on its
## parent) however the points stretch. Smoothed (bone_follow), so small shivers of the
## points don't show.
func _apply_bones() -> void:
	for b: int in _bones.size():
		var bone: Bone2D = _bones[b]
		# From where the bone is drawn (on its parent) to its simulated end: so hands, feet
		# and the head stay on the points that collide, not drifting into the ground.
		var direction: Vector2 = _pos[2 * b + 1] - bone.global_position
		if direction.length_squared() < 4.0:
			direction = _pos[2 * b + 1] - _pos[2 * b]
		if direction.length_squared() < 0.0001:
			continue
		var turn: float = angle_difference(bone.global_transform.x.angle(), direction.angle())
		# Small turns (the points shivering against the ground) are mostly filtered out;
		# real motion (tumbling) is followed closely.
		var follow: float = lerpf(0.12, bone_follow, smoothstep(0.02, 0.15, absf(turn)))
		# A world turn is a local turn mirrored like the rig.
		bone.rotation += turn * _flip * follow
		# The drawn bone keeps its joint's limits too (a bone is aimed from where it is drawn,
		# which can differ a little from its simulated origin).
		if _bone_limits.has(b):
			var range_of: Vector2 = _bone_limits[b]
			var middle: float = (range_of.x + range_of.y) * 0.5
			var half: float = (range_of.y - range_of.x) * 0.5
			bone.rotation = middle + clampf(angle_difference(middle, bone.rotation), -half, half)
		if b == 0:
			var shift: Vector2 = _pos[0] - bone.global_position
			bone.global_position += shift * lerpf(0.12, bone_follow, smoothstep(0.5, 4.0, shift.length()))


## The first surface on the way from [param from] to [param to] that this body collides
## with: at its own depth, and one-way surfaces only from above.
func _cast(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> Dictionary:
	var exclude: Array[RID] = []
	for attempt: int in 4:
		var query := PhysicsRayQueryParameters2D.create(from, to, _GROUND_MASK, exclude)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var down: bool = to.y > from.y and (hit.normal as Vector2).y < -0.5
		# Crates (one-way, no depth of their own) are ignored: the body falls through them
		# to the ground. Mesa tops (one-way with a depth) hold it from above.
		var crate: bool = _one_way(hit) and not (hit.collider as Object).has_meta(&"stand_z")
		if _counts(hit, _depth) and not crate and (not _one_way(hit) or down):
			return hit
		exclude.append(hit.rid)
	return {}


## Whether [param point] is inside solid ground at this body's depth (inside a one-way
## shape, like a crate, doesn't count).
func _inside(space: PhysicsDirectSpaceState2D, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = _GROUND_MASK
	for result: Dictionary in space.intersect_point(query, 8):
		if _counts(result, _depth) and not _one_way(result):
			return true
	return false


## Whether a hit surface is at depth [param depth] (surfaces without "stand_z" metadata,
## the ground and crates, are at every character's own ground depth).
static func _counts(hit: Dictionary, depth: int) -> bool:
	var collider: Object = hit.collider
	return collider == null or not collider.has_meta(&"stand_z") or int(collider.get_meta(&"stand_z")) == depth


static func _one_way(hit: Dictionary) -> bool:
	var body: CollisionObject2D = hit.collider as CollisionObject2D
	if body == null:
		return false
	var owner_id: int = body.shape_find_owner(int(hit.shape))
	if body.is_shape_owner_one_way_collision_enabled(owner_id):
		return true
	var shape_owner: Object = body.shape_owner_get_owner(owner_id)
	return shape_owner is CollisionShape2D and (shape_owner as CollisionShape2D).one_way_collision
