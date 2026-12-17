class_name PhysicsRagdoll
extends Node2D
## A character's body after death, simulated by its own small physics solver (not Godot's
## RigidBody2D/PinJoint2D: their 2D angular limits proved far too soft, see
## docs/tech/characters.md "Physics ragdoll").
##
## [b]Model:[/b] one rigid capsule per rig bone (along the bone, from its origin to its end),
## with mass and rotational inertia from [RagdollSettings]. Joints pin each child bone's
## origin to its parent (no stretch) and hold the child's angle relative to its parent
## within an anatomical range. Parts don't collide with each other (side view: limbs
## overlap the torso).
##
## [b]Solver:[/b] XPBD-style position-based dynamics: each tick is split into substeps; each
## substep moves the parts by their velocities and gravity, then corrects positions and
## angles to satisfy the joints, the angle limits and the ground contacts (each correction
## shared by the parts' inverse mass and inverse inertia), and derives the new velocities
## from the corrections. Constraints are exact up to the solver passes, so limbs can't
## stretch or bend past their limits.
##
## [b]Ground:[/b] once per tick, each capsule is sampled as up to three circles; the
## engine's shape queries find the surface each circle touches (or is about to), as a
## contact plane. Every substep pushes the circles out of those planes, with static and
## sliding friction. Crates are excluded; one-way surfaces (mesa tops, of any depth, as for
## the living) only hold a part coming from above. Its draw depth follows what it lies on
## ([signal depth_changed]): onto a mesa top or off one, it goes behind or in front of the
## trees as a living body would.
##
## [b]Hand-off:[/b] each part starts exactly at its bone, with the bone's motion over the
## last tick (HumanoidRig.get_bone_motion). Every tick each bone is set to its part's
## transform times the offset recorded at the start, which holds the rig's mirroring: the
## parts are never mirrored, the joint ranges are (for a character facing left).
##
## [b]Rest:[/b] once every part is slow for a moment after touching the ground, it stops
## simulating ([signal settled]). At most max_active ragdolls simulate; when another starts,
## the oldest freezes.
##
## Add as a child of the character (it sets itself top_level) and call [method start].

signal settled
## Most of the body has lain on a surface of another draw depth ("stand_z" metadata, 0
## for none) for DEPTH_SETTLE s: the owner moves it there (fading, like the living).
signal depth_changed(depth: int)

## How long (s) the body must lie on another depth before it moves there (no flicker
## while sliding over an edge).
const DEPTH_SETTLE: float = 0.08
## How far (px) below a one-way top a part's bottom may have been at the start of the tick
## and still be held by it (more: it was inside or below, not landing on it).
const ONE_WAY_SLACK: float = 3.0

## Simulating ragdolls, oldest first (for the max_active cap).
static var _active: Array[PhysicsRagdoll] = []

var settings: RagdollSettings
var rig: HumanoidRig

var _bones: Array[Bone2D] = []
var _parents := PackedInt32Array()
var _offsets: Array[Transform2D] = []  # part frame (center, angle) -> bone global transform
# Part state: center of mass, angle (of the bone's x axis), velocities; geometry and mass.
var _x := PackedVector2Array()
var _a := PackedFloat32Array()
var _v := PackedVector2Array()
var _w := PackedFloat32Array()
var _x_prev := PackedVector2Array()
var _a_prev := PackedFloat32Array()
var _half := PackedFloat32Array()  # half the bone's length
var _radius := PackedFloat32Array()
var _mass := PackedFloat32Array()
var _inv_mass := PackedFloat32Array()
var _inv_inertia := PackedFloat32Array()
var _linear_damp := PackedFloat32Array()
var _angular_damp := PackedFloat32Array()
# Per-part overrides for a loose part (make_loose; -1: use the settings).
var _gravity_scale := PackedFloat32Array()
var _restitution := PackedFloat32Array()
var _ground_linear_damp := PackedFloat32Array()
var _ground_angular_damp := PackedFloat32Array()
var _stop_speed := PackedFloat32Array()  # below this on the ground: rolling resistance
## A loose part bounces only off impacts faster than this (px/s), so it doesn't jitter at rest.
const LOOSE_BOUNCE_MIN_SPEED: float = 120.0
## Damping (1/s) of a loose part's slide and spin below its stop speed on the ground.
const LOOSE_STOP_LINEAR_DAMP: float = 30.0
const LOOSE_STOP_ANGULAR_DAMP: float = 40.0
## A loose part's own impacts (sound and dust for each bounce): slower impacts count, its
## own shorter cooldown, not held back by the body's impact_gap, and at least this strength
## (its small mass would make them faint).
const LOOSE_IMPACT_SPEED: float = 140.0
const LOOSE_IMPACT_COOLDOWN: float = 0.12
const LOOSE_IMPACT_MIN_STRENGTH: float = 0.35
# Joints (per child bone): its parent's anchor in the parent's frame, the allowed relative
# angle range (child − parent, world, mirrored for facing), whether it is still attached.
var _anchor := PackedVector2Array()
var _ranges: Array[Vector2] = []
var _range_mid := PackedFloat32Array()  # each range's middle and half width (the solver's)
var _range_half := PackedFloat32Array()
var _attached := PackedByteArray()
# Contacts for this tick: part, circle offset along the part (local x), plane point, normal
var _c_part := PackedInt32Array()
var _c_offset := PackedFloat32Array()
var _c_plane := PackedVector2Array()
var _c_normal := PackedVector2Array()
var _grounded := PackedByteArray()
var _contact_speed := PackedFloat32Array()  # per contact: normal speed before the substep
var _contact_active := PackedByteArray()  # per contact: pushed out during this substep
var _contact_push := PackedFloat32Array()  # per contact: its push-outs (mass × px)
var _correction: float = 0.0  # largest correction (px) this solver pass
var _sleep := PackedFloat32Array()  # per part: how long it has been slow on the ground
var _impact_at := PackedFloat32Array()  # per part: _time of its last dust impact
var _last_impact: float = -INF
var _total_mass: float = 0.0
var _exclude: Array[RID] = []
var _facing: float = 1.0
var _depth: int = 0
var _depth_candidate: int = 0
## Per part: the one-way top ("collider:shape") it is passing through, or "".
var _passing := PackedStringArray()
## One-way bodies (mesa tiers, by RID) the body died standing inside: the whole body passes
## through them until its root rises above their top.
var _inside: Dictionary = {}
var _depth_candidate_time: float = 0.0
var _time: float = 0.0
var _first_contact: float = -1.0
var _still_time: float = 0.0
var _frozen: bool = false
var _end_time: float = 0.0  # a kick (see [method kick]) keeps it simulating until then
var _start_velocities: Array[Vector2] = []
var _space: PhysicsDirectSpaceState2D
var _circle := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()


## Turns [param body_rig] into a ragdoll, standing at depth [param depth] (z of the surfaces
## it lies on), and applies [param hit] (may be null).
func start(body_rig: HumanoidRig, ragdoll_settings: RagdollSettings, depth: int, hit: RagdollHit = null) -> void:
	rig = body_rig
	settings = ragdoll_settings
	_depth = depth
	top_level = true
	global_transform = Transform2D.IDENTITY
	_space = get_world_2d().direct_space_state
	var motion: Array = rig.get_bone_motion()
	var bones: Array = motion[0]
	var now: Array = motion[1]
	var before: Array = motion[2]
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	_facing = signf(rig.global_transform.determinant())
	var total_share: float = 0.0
	for part: RagdollPart in settings.parts:
		total_share += part.mass_share
	for b: int in bones.size():
		var bone: Bone2D = bones[b]
		_bones.append(bone)
		_parents.append(bones.find(bone.get_parent()) if bone.get_parent() is Bone2D else -1)
		var pose: Transform2D = now[b] if now.size() == bones.size() else bone.global_transform
		var part: RagdollPart = settings.get_part(bone.name)
		var length: float = bone.get_length() * pose.x.length()
		var radius: float = (part.radius if part != null else 6.0) * absf(pose.get_scale().y)
		var mass: float = maxf(settings.total_mass * (part.mass_share if part != null else 1.0) / maxf(total_share, 0.001), 0.05)
		var middle_local := Vector2(bone.get_length() * 0.5, 0.0)
		var center: Vector2 = pose * middle_local
		var angle: float = pose.x.angle()
		_x.append(center)
		_a.append(angle)
		_x_prev.append(center)
		_a_prev.append(angle)
		_half.append(length * 0.5)
		_radius.append(radius)
		_mass.append(mass)
		_inv_mass.append(1.0 / mass)
		# A capsule about its center, roughly: a rod of its length plus its thickness.
		var inertia: float = mass * ((length * length) / 12.0 + radius * radius * 0.25)
		_inv_inertia.append(1.0 / maxf(inertia, 0.001))
		_linear_damp.append(part.linear_damp if part != null else 0.6)
		_angular_damp.append(part.angular_damp if part != null else 3.0)
		_gravity_scale.append(1.0)
		_restitution.append(-1.0)
		_ground_linear_damp.append(-1.0)
		_ground_angular_damp.append(-1.0)
		_stop_speed.append(0.0)
		_passing.append("")
		_offsets.append(Transform2D(angle, center).affine_inverse() * pose)
		_grounded.append(0)
		_sleep.append(0.0)
		_impact_at.append(-INF)
		_total_mass += mass
		# The bone's motion over the last tick: its middle's velocity and its spin.
		var velocity := Vector2.ZERO
		var spin: float = 0.0
		if before.size() == bones.size():
			var prior: Transform2D = before[b]
			velocity = (center - prior * middle_local) / dt
			spin = angle_difference(prior.x.angle(), angle) / dt
		_v.append(velocity.limit_length(settings.max_speed))
		_w.append(clampf(spin, -settings.max_spin, settings.max_spin))
		_start_velocities.append(_v[b])
	_make_joints()
	_exclude_other_surfaces()
	_find_mesas_inside()
	_raise_front_leg()
	rig.frozen = true
	_active.append(self)
	if _active.size() > maxi(settings.max_active, 1):
		var oldest: PhysicsRagdoll = _active[0]
		if is_instance_valid(oldest) and oldest != self:
			oldest.freeze_now()
	if hit != null:
		apply_hit(hit)
	_update_bones()


## The killing hit, as velocity changes: part of the push at the hit point on the part it
## landed on (so the body spins and buckles), at most max_part_hit_speed for that part, the
## rest on the whole body. Headshots and heavy hits push harder; an explosion pushes every
## part away from its center.
func apply_hit(hit: RagdollHit) -> void:
	var total: float = 0.0
	for mass: float in _mass:
		total += mass
	if hit.kind == RagdollHit.Kind.EXPLOSION:
		var speed: float = hit.velocity.length()
		for b: int in _x.size():
			var away: Vector2 = _x[b] - hit.point
			var falloff: float = clampf(1.0 - away.length() / 260.0, 0.35, 1.0)
			_v[b] += (away.normalized() * 0.6 + hit.velocity.normalized() * 0.4).normalized() * speed * falloff
		return
	var struck: int = nearest_part(hit.point)
	var scale: float = 1.0
	if hit.headshot or _bones[struck].name == &"Head":
		scale *= settings.headshot_scale
	if hit.kind == RagdollHit.Kind.HEAVY:
		scale *= settings.heavy_scale
	var impulse: Vector2 = hit.velocity * total * scale
	var local: Vector2 = (impulse * settings.hit_local_share).limit_length(_mass[struck] * settings.max_part_hit_speed)
	_v[struck] += local * _inv_mass[struck]
	_w[struck] += (hit.point - _x[struck]).cross(local) * _inv_inertia[struck]
	var spread: Vector2 = (impulse - local) / total
	for b: int in _x.size():
		_v[b] += spread


## Index of the part whose capsule is nearest [param point].
func nearest_part(point: Vector2) -> int:
	var best: int = 0
	var best_distance: float = INF
	for b: int in _x.size():
		var axis: Vector2 = Vector2.from_angle(_a[b]) * _half[b]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, _x[b] - axis, _x[b] + axis)
		var distance: float = point.distance_to(closest) - _radius[b]
		if distance < best_distance:
			best_distance = distance
			best = b
	return best


## Detaches a part from its parent (dismemberment): it and the parts below it fall free.
## Returns whether it was attached.
func sever(bone_name: StringName) -> bool:
	for b: int in _bones.size():
		if _bones[b].name == bone_name and _parents[b] >= 0 and _attached[b] == 1:
			_attached[b] = 0
			return true
	return false


## Adds [param velocity] (px/s) and [param spin] (rad/s) to the part of [param bone_name]
## (e.g. a severed head flying off).
func launch(bone_name: StringName, velocity: Vector2, spin: float) -> void:
	for b: int in _bones.size():
		if _bones[b].name == bone_name:
			_v[b] += velocity
			_w[b] += spin
			return


## Caps the sideways speed (px/s, either way) of the part of [param bone_name]: a severed
## head mustn't keep the whole blow's knockback and sail off.
func limit_side_speed(bone_name: StringName, max_speed: float) -> void:
	for b: int in _bones.size():
		if _bones[b].name == bone_name:
			_v[b].x = clampf(_v[b].x, -max_speed, max_speed)
			return


## Gives a severed part (e.g. a head) its own feel: [param gravity_scale] × gravity (feels
## heavier), [param restitution] (bounce off the ground, 0..1), and ground damping (1/s) for
## its slide and spin, so it settles instead of rolling on. Below [param stop_speed] (px/s)
## on the ground it is damped hard (rolling resistance: a round part would otherwise roll
## down the gentlest slope for ever). It bounces only off impacts faster than
## LOOSE_BOUNCE_MIN_SPEED.
func make_loose(bone_name: StringName, gravity_scale: float, restitution: float,
		ground_linear_damp: float, ground_angular_damp: float, stop_speed: float = 60.0) -> void:
	for b: int in _bones.size():
		if _bones[b].name == bone_name:
			_gravity_scale[b] = gravity_scale
			_restitution[b] = restitution
			_ground_linear_damp[b] = ground_linear_damp
			_ground_angular_damp[b] = ground_angular_damp
			_stop_speed[b] = stop_speed
			return


## Stops simulating now: the parts stay where they are, and so do the bones.
func freeze_now() -> void:
	if _frozen:
		return
	_frozen = true
	_update_bones()
	_active.erase(self)
	settled.emit()


## Jolted (a stomp nearby): every part gets [param push] (px/s, varied a little) and a
## little spin; a body at rest wakes up and simulates until it settles again.
func kick(push: Vector2) -> void:
	if _x.is_empty():
		return
	for b: int in _x.size():
		_v[b] += push * randf_range(0.8, 1.2)
		_w[b] += randf_range(-2.5, 2.5)
		_sleep[b] = 0.0
	_still_time = 0.0
	_end_time = _time + 2.5
	if _frozen:
		_frozen = false
		_active.append(self)
		if _active.size() > maxi(settings.max_active, 1):
			var oldest: PhysicsRagdoll = _active[0]
			if is_instance_valid(oldest) and oldest != self:
				oldest.freeze_now()


## Where the body is (its hip part's middle).
func get_center() -> Vector2:
	return _x[0] if not _x.is_empty() else global_position


func is_frozen() -> bool:
	return _frozen


func _exit_tree() -> void:
	_active.erase(self)


# --- Setup -----------------------------------------------------------------------------

func _make_joints() -> void:
	_anchor.resize(_bones.size())
	_attached.resize(_bones.size())
	_ranges.resize(_bones.size())
	_range_mid.resize(_bones.size())
	_range_half.resize(_bones.size())
	for b: int in _bones.size():
		var p: int = _parents[b]
		if p < 0:
			_attached[b] = 0
			continue
		_attached[b] = 1
		# The child's origin, in the parent's frame: where the pin holds it.
		_anchor[b] = _to_local(p, _origin(b))
		var part: RagdollPart = settings.get_part(_bones[b].name)
		var low: float = deg_to_rad(part.limit_low if part != null else -45.0)
		var high: float = deg_to_rad(part.limit_high if part != null else 45.0)
		_ranges[b] = Vector2(low, high) if _facing > 0.0 else Vector2(-high, -low)
		_range_mid[b] = (_ranges[b].x + _ranges[b].y) * 0.5
		_range_half[b] = (_ranges[b].y - _ranges[b].x) * 0.5


## Crates (one-way, no depth of their own) near the body are left out of the contact
## queries. (Surfaces of other depths count, like for the living, since 2026-12-07.)
func _exclude_other_surfaces() -> void:
	var area := RectangleShape2D.new()
	area.size = Vector2(2400.0, 2400.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = area
	query.transform = Transform2D(0.0, _x[0])
	query.collision_mask = settings.collision_mask
	for result: Dictionary in _space.intersect_shape(query, 256):
		var other: CollisionObject2D = result.collider as CollisionObject2D
		if other == null or _exclude.has(other.get_rid()):
			continue
		var crate: bool = not other.has_meta(&"stand_z") and _is_one_way(other, int(result.shape))
		if crate:
			_exclude.append(other.get_rid())
	_query.shape = _circle
	_query.collision_mask = settings.collision_mask
	_query.exclude = _exclude


## Dead, the near (front) leg draws over the torso (its parts just above the torso's
## sprite, keeping their order).
func _raise_front_leg() -> void:
	var torso: CanvasItem = rig.find_child("TorsoSprite", true, false) as CanvasItem
	var top: int = torso.z_index if torso != null else 110
	var parts: Array[StringName] = [&"FootFrontSprite", &"ShinFrontSprite", &"ThighFrontSprite"]
	for k: int in parts.size():
		var sprite: CanvasItem = rig.find_child(String(parts[k]), true, false) as CanvasItem
		if sprite != null:
			sprite.z_index = top + 1 + k


# --- Each tick -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _frozen:
		return
	_time += delta
	_find_contacts(delta)
	var steps: int = maxi(settings.substeps, 1)
	var h: float = delta / float(steps)
	var gravity := Vector2(0.0, settings.gravity)
	for step: int in steps:
		for b: int in _x.size():
			var grounded: bool = _grounded[b] == 1
			var linear_damp: float = _linear_damp[b]
			var angular_damp: float = _angular_damp[b]
			if grounded:
				linear_damp = _ground_linear_damp[b] if _ground_linear_damp[b] >= 0.0 else settings.grounded_linear_damp
				angular_damp = _ground_angular_damp[b] if _ground_angular_damp[b] >= 0.0 else settings.grounded_angular_damp
				if _v[b].length() < _stop_speed[b]:
					linear_damp = maxf(linear_damp, LOOSE_STOP_LINEAR_DAMP)
					angular_damp = maxf(angular_damp, LOOSE_STOP_ANGULAR_DAMP)
			_v[b] = (_v[b] + gravity * _gravity_scale[b] * h) * exp(-linear_damp * h)
			_w[b] = _w[b] * exp(-angular_damp * h)
		_measure_contacts()
		for b: int in _x.size():
			_x_prev[b] = _x[b]
			_a_prev[b] = _a[b]
			_x[b] += _v[b] * h
			_a[b] += _w[b] * h
		# Passes until the corrections are tiny (a body at rest converges in a few; impacts
		# use them all).
		for pass_index: int in maxi(settings.iterations, 1):
			_correction = 0.0
			_solve_contacts()
			_solve_joints()
			if pass_index + 1 >= settings.min_iterations and _correction < settings.converged_px:
				break
		for b: int in _x.size():
			_v[b] = ((_x[b] - _x_prev[b]) / h).limit_length(settings.max_speed)
			_w[b] = clampf(angle_difference(_a_prev[b], _a[b]) / h, -settings.max_spin, settings.max_spin)
		_damp_joints(h)
		_solve_contact_velocities(h)
		for b: int in _x.size():
			_v[b] = _v[b].limit_length(settings.max_speed)
			_w[b] = clampf(_w[b], -settings.max_spin, settings.max_spin)
			if _sleep[b] >= settings.part_sleep_time and _v[b].length() < settings.wake_speed:
				_v[b] = Vector2.ZERO
				_w[b] = 0.0
	for b: int in _x.size():
		var slow: bool = _v[b].length() < settings.part_sleep_speed and absf(_w[b]) < settings.part_sleep_spin
		# Once the body has landed, any slow part may sleep (a torso held up on its own arm
		# never touches the ground itself).
		if _first_contact >= 0.0 and (slow or _sleep[b] >= settings.part_sleep_time):
			_sleep[b] += delta
		else:
			_sleep[b] = 0.0
	_update_bones()
	var slow: bool = true
	for b: int in _x.size():
		if _v[b].length() > settings.rest_speed or absf(_w[b]) > settings.rest_spin:
			slow = false
			break
	_still_time = _still_time + delta if slow and _first_contact >= 0.0 else 0.0
	if _still_time >= settings.rest_hold or _time >= maxf(settings.max_time, _end_time):
		freeze_now()


## Contact planes for this tick: each part's circles (at its two cap centers and its middle)
## against the world, where they are now with room for this tick's motion.
func _find_contacts(delta: float) -> void:
	_c_part.clear()
	_c_offset.clear()
	_c_plane.clear()
	_c_normal.clear()
	var lying_on: Dictionary = {}  # stand_z -> body parts touching a floor of that depth
	for b: int in _x.size():
		var half_inner: float = maxf(_half[b] - _radius[b], 0.0)
		var offsets: Array[float] = [0.0]
		if half_inner >= 1.0:
			offsets = [-half_inner, 0.0, half_inner]
		var reach: float = (_v[b].length() + absf(_w[b]) * _half[b]) * delta + settings.contact_margin
		_circle.radius = _radius[b] + reach
		var touching: bool = false
		for offset: float in offsets:
			var center: Vector2 = _x[b] + Vector2.from_angle(_a[b]) * offset
			var info: Dictionary = _contact_at(b, center, delta)
			if info.is_empty():
				continue
			var normal: Vector2 = info.normal
			var point: Vector2 = info.point
			var other: CollisionObject2D = instance_from_id(int(info.collider_id)) as CollisionObject2D
			_c_part.append(b)
			_c_offset.append(offset)
			_c_plane.append(point)
			_c_normal.append(normal)
			_check_impact(_c_part.size() - 1)
			if (center - point).dot(normal) <= _radius[b] + settings.contact_margin:
				touching = true
				if normal.y < -0.5 and _stop_speed[b] <= 0.0:  # a floor, under an attached part
					var stand: int = int(other.get_meta(&"stand_z", 0)) if other != null else 0
					lying_on[stand] = int(lying_on.get(stand, 0)) + 1
		if touching and _grounded[b] == 0:
			_grounded[b] = 1
		# The body has landed when anything but its lower legs touches the ground (a standing
		# body's feet touch it from the start; a body may lie on its arms, torso off the ground).
		if touching and _first_contact < 0.0 and not String(_bones[b].name).begins_with("Shin") \
				and not String(_bones[b].name).begins_with("Foot"):
			_first_contact = _time
	_update_depth(lying_on, delta)


## The surface part [param b]'s circle at [param center] touches or will reach this tick
## (get_rest_info), or {} if none counts. One-way surfaces (mesa tops) only hold a part
## coming down onto them from above, as for the living: one already cutting through the top
## (a body that died standing in a mesa, whose top crosses it) or rising from under it
## passes, and so does any part once the hips are below that top (no hanging off a ledge
## by a hand or foot), or it would be shoved up out of it and fly. A query only returns one surface, so
## when it finds a top the part passes, it asks again without that mesa (the ground beneath).
func _contact_at(b: int, center: Vector2, delta: float) -> Dictionary:
	_query.transform = Transform2D(0.0, center)
	var info: Dictionary = _space.get_rest_info(_query)
	if not info.is_empty() and _passes_one_way(b, center, delta, info):
		_query.exclude = _exclude + [info.rid]
		info = _space.get_rest_info(_query)
		_query.exclude = _exclude
		if not info.is_empty() and _passes_one_way(b, center, delta, info):
			return {}
	if info.is_empty() or (info.normal as Vector2) == Vector2.ZERO:
		return {}
	return info


## Whether contact [param info] is a one-way top part [param b] doesn't land on (see
## _contact_at). A part found inside a top keeps passing through it (even if its joints drag
## it up close under the surface) until it is wholly above it.
func _passes_one_way(b: int, center: Vector2, delta: float, info: Dictionary) -> bool:
	var other: CollisionObject2D = instance_from_id(int(info.collider_id)) as CollisionObject2D
	if other == null or not _is_one_way(other, int(info.shape)):
		return false
	var point: Vector2 = info.point
	if _inside.has(info.rid):
		# Died inside this mesa: passes until the root (hips) is above its top here.
		if _x[0].y + _radius[0] > point.y:
			return true
		_inside.erase(info.rid)
	if (info.normal as Vector2).y > -0.5 or center.y - _radius[b] > point.y + 2.0:
		return true
	# Once the hips are below this top, it holds nothing of the body: a hand or foot caught
	# on a higher mesa's edge must not hang the body from it (it falls on past).
	if b != 0 and _x[0].y - _radius[0] > point.y + 2.0:
		return true
	var key: String = "%d:%d" % [int(info.collider_id), int(info.shape)]
	var sunk: float = center.y + _radius[b] - point.y
	if _passing[b] == key:
		if sunk > 0.0:
			return true
		_passing[b] = ""
		return false
	if sunk - _v[b].y * delta > settings.contact_margin + ONE_WAY_SLACK:
		# Its bottom was below the top at the start of this tick: it came from inside or below.
		_passing[b] = key
		return true
	return false


## The mesas (one-way bodies) whose top cuts through the body as it starts: a part sunk
## into a one-way top (not resting on it). The living walk through mesas, so a body dying
## in one falls through it rather than hanging on it by its head or shoulders.
func _find_mesas_inside() -> void:
	for b: int in _x.size():
		var half_inner: float = maxf(_half[b] - _radius[b], 0.0)
		for offset: float in [-half_inner, 0.0, half_inner]:
			var center: Vector2 = _x[b] + Vector2.from_angle(_a[b]) * offset
			_circle.radius = _radius[b]
			_query.transform = Transform2D(0.0, center)
			for hit: Dictionary in _space.intersect_shape(_query, 8):
				var other: CollisionObject2D = hit.collider as CollisionObject2D
				if other == null or not _is_one_way(other, int(hit.shape)) or _inside.has(hit.rid):
					continue
				var top: Dictionary = _space.get_rest_info(_query)
				# Resting on the top (the feet of a body standing on the mesa) doesn't count.
				var surface_y: float = (top.point as Vector2).y if not top.is_empty() and top.rid == hit.rid else center.y
				if center.y + _radius[b] - surface_y > settings.contact_margin + ONE_WAY_SLACK:
					_inside[hit.rid] = true


## Moves the body to the depth most of its parts lie on, once that has held DEPTH_SETTLE s.
func _update_depth(lying_on: Dictionary, delta: float) -> void:
	var best: int = _depth
	var best_count: int = 0
	for stand: int in lying_on:
		if int(lying_on[stand]) > best_count:
			best = stand
			best_count = int(lying_on[stand])
	if best == _depth:
		_depth_candidate_time = 0.0
		return
	if best != _depth_candidate:
		_depth_candidate = best
		_depth_candidate_time = 0.0
	_depth_candidate_time += delta
	if _depth_candidate_time >= DEPTH_SETTLE:
		_depth = best
		_depth_candidate_time = 0.0
		depth_changed.emit(_depth)


## A part slamming into the surface of contact [param index] (fast enough, not too soon
## after its last) raises a dust impact through the rig.
func _check_impact(index: int) -> void:
	var b: int = _c_part[index]
	var loose: bool = _stop_speed[b] > 0.0
	var normal: Vector2 = _c_normal[index]
	var into: float = -_contact_velocity(index).dot(normal)
	if loose:
		if _time - _impact_at[b] < LOOSE_IMPACT_COOLDOWN or into < LOOSE_IMPACT_SPEED:
			return
		_impact_at[b] = _time
		var hit: float = clampf(inverse_lerp(LOOSE_IMPACT_SPEED, settings.impact_full_speed, into), 0.0, 1.0)
		rig.notify_impact(_c_plane[index], normal, lerpf(LOOSE_IMPACT_MIN_STRENGTH, 1.0, hit))
		return
	if _time - _impact_at[b] < settings.impact_cooldown or _time - _last_impact < settings.impact_gap:
		return
	if into < settings.impact_speed:
		return
	_impact_at[b] = _time
	_last_impact = _time
	var strength: float = clampf(inverse_lerp(settings.impact_speed, settings.impact_full_speed, into), 0.15, 1.0)
	# Light parts (a hand) raise less than the torso or hips.
	strength *= lerpf(0.45, 1.0, clampf(_mass[b] / (0.15 * _total_mass), 0.0, 1.0))
	rig.notify_impact(_c_plane[index], normal, strength)


# --- Constraints -------------------------------------------------------------------------

## Joints, out from the hips, each in turn: the pin (the child's origin onto its parent's
## anchor, shared by the two parts' generalized inverse masses), then the angle limit (a
## joint past its range turned back toward the nearer end by limit_stiffness of the excess,
## shared by the parts' inverse inertia). Solving each joint's pin and limit together, one
## joint at a time, is what keeps both: with all pins then all limits, whichever ran last
## undid the other. Written out in one loop (the solver's hot path).
func _solve_joints() -> void:
	var stiffness: float = settings.limit_stiffness
	for b: int in _x.size():
		var p: int = _parents[b]
		if p < 0 or _attached[b] == 0:
			continue
		var xb: Vector2 = _x[b]
		var xp: Vector2 = _x[p]
		var ab: float = _a[b]
		var ap: float = _a[p]
		var ib: float = _inv_mass[b]
		var ip: float = _inv_mass[p]
		var jb: float = _inv_inertia[b]
		var jp: float = _inv_inertia[p]
		# Pin.
		var on_parent: Vector2 = xp + _anchor[b].rotated(ap)
		var on_child: Vector2 = xb - Vector2(cos(ab), sin(ab)) * _half[b]
		var gap: Vector2 = on_parent - on_child
		var distance: float = gap.length()
		if distance >= 0.0001:
			if distance > _correction:
				_correction = distance
			var normal: Vector2 = gap / distance
			var arm_b: Vector2 = on_child - xb
			var arm_p: Vector2 = on_parent - xp
			var cb: float = arm_b.cross(normal)
			var cp: float = arm_p.cross(normal)
			var amount: float = distance / (ib + jb * cb * cb + ip + jp * cp * cp)
			xb += normal * (amount * ib)
			ab += cb * amount * jb
			xp -= normal * (amount * ip)
			ap -= cp * amount * jp
		# Limit.
		var off: float = angle_difference(_range_mid[b], angle_difference(ap, ab))
		var half: float = _range_half[b]
		var excess: float = 0.0
		if off > half:
			excess = off - half
		elif off < -half:
			excess = off + half
		if excess != 0.0:
			var moved: float = absf(excess) * _half[b]
			if moved > _correction:
				_correction = moved
			var turn: float = excess * stiffness / (jb + jp)
			ab -= turn * jb
			ap += turn * jp
		_x[b] = xb
		_a[b] = ab
		_x[p] = xp
		_a[p] = ap


## Ground: each contact circle pushed out of its plane (at the circle's lowest point, so the
## part turns as well), then static friction (Coulomb-capped, so a fast impact slides
## rather than locking against the joints). Sliding friction acts on the velocities after
## the substep.
func _solve_contacts() -> void:
	var static_friction: float = settings.static_friction
	var static_slip: float = settings.static_slip
	for index: int in _c_part.size():
		var b: int = _c_part[index]
		var offset: float = _c_offset[index]
		var plane: Vector2 = _c_plane[index]
		var normal: Vector2 = _c_normal[index]
		var center: Vector2 = _x[b] + Vector2.from_angle(_a[b]) * offset
		var depth: float = _radius[b] - (center - plane).dot(normal)
		if depth <= 0.0:
			continue
		_correction = maxf(_correction, depth)
		_contact_active[index] = 1
		var touch: Vector2 = center - normal * _radius[b]
		var arm: Vector2 = touch - _x[b]
		var w: float = _inv_mass[b] + _inv_inertia[b] * (arm.cross(normal) * arm.cross(normal))
		_contact_push[index] += depth / w
		var push: Vector2 = normal * (depth / w)
		_x[b] += push * _inv_mass[b]
		_a[b] += arm.cross(push) * _inv_inertia[b]
		# Static friction, inside the passes (so the joints pass it on to the whole body): the
		# touching point's slide since the substep began is undone if that takes less than
		# static_friction × the ground's push so far this substep (Coulomb).
		var arm_now: Vector2 = touch - _x[b]
		var was: Vector2 = _x_prev[b] + arm_now.rotated(_a_prev[b] - _a[b])
		var slide: Vector2 = touch - was
		var along: Vector2 = slide - normal * slide.dot(normal)
		var length: float = along.length()
		if length < 0.0001:
			continue
		var direction: Vector2 = along / length
		var tangent_w: float = _inv_mass[b] + _inv_inertia[b] * (arm_now.cross(direction) * arm_now.cross(direction))
		var hold: float = length / tangent_w
		if hold > static_friction * _contact_push[index] and length > static_slip:
			continue
		var correction: Vector2 = -direction * hold
		_x[b] += correction * _inv_mass[b]
		_a[b] += arm_now.cross(correction) * _inv_inertia[b]


## Joint friction: each joint's relative spin shrinks by joint_damping (1/s; after landing,
## landed_joint_damping). Each part is
## turned about the joint (its spin and its center's velocity together, with its inertia
## about the joint): damping the spin alone was undone by the pins, since a swinging limb's
## motion is mostly its center moving along the arc.
func _damp_joints(h: float) -> void:
	var damping: float = settings.landed_joint_damping if _first_contact >= 0.0 else settings.joint_damping
	var keep: float = exp(-damping * h)
	for b: int in _x.size():
		var p: int = _parents[b]
		if p < 0 or _attached[b] == 0:
			continue
		var joint: Vector2 = _origin(b)
		var arm_b: Vector2 = _x[b] - joint
		var arm_p: Vector2 = _x[p] - joint
		var k_b: float = 1.0 / (1.0 / _inv_inertia[b] + _mass[b] * arm_b.length_squared())
		var k_p: float = 1.0 / (1.0 / _inv_inertia[p] + _mass[p] * arm_p.length_squared())
		var change: float = (_w[b] - _w[p]) * (1.0 - keep)
		var turn_b: float = -change * k_b / (k_b + k_p)
		var turn_p: float = change * k_p / (k_b + k_p)
		_w[b] += turn_b
		_v[b] += Vector2(-arm_b.y, arm_b.x) * turn_b
		_w[p] += turn_p
		_v[p] += Vector2(-arm_p.y, arm_p.x) * turn_p


## Each contact's speed into the ground (at its touching point) before the substep moves.
func _measure_contacts() -> void:
	var count: int = _c_part.size()
	_contact_speed.resize(count)
	_contact_active.resize(count)
	_contact_active.fill(0)
	_contact_push.resize(count)
	_contact_push.fill(0.0)
	for index: int in count:
		_contact_speed[index] = _contact_velocity(index).dot(_c_normal[index])


## After a substep: every contact that was pushed out leaves its part moving along the
## ground, or back out at contact_restitution × the speed it came in with (the push-outs
## would otherwise throw parts off the ground: jitter that never settles). Then friction,
## once per part over all its contacts.
func _solve_contact_velocities(h: float) -> void:
	for index: int in _c_part.size():
		if _contact_active[index] == 0:
			continue
		var b: int = _c_part[index]
		var normal: Vector2 = _c_normal[index]
		var speed: float = _contact_velocity(index).dot(normal)
		var restitution: float = settings.contact_restitution
		# A loose part bouncing off a real impact: lifted to the bounce speed, not only capped.
		var bounce: bool = false
		if _restitution[b] >= 0.0:
			bounce = -_contact_speed[index] > LOOSE_BOUNCE_MIN_SPEED
			restitution = _restitution[b] if bounce else 0.0
		var target: float = maxf(-restitution * _contact_speed[index], 0.0)
		if speed > target or (bounce and speed < target):
			var arm: Vector2 = _contact_point(index) - _x[b]
			var w: float = _inv_mass[b] + _inv_inertia[b] * (arm.cross(normal) * arm.cross(normal))
			var impulse: Vector2 = normal * ((target - speed) / w)
			_v[b] += impulse * _inv_mass[b]
			_w[b] += arm.cross(impulse) * _inv_inertia[b]
	# Sliding friction (Coulomb), once per part at its push-weighted contact point:
	# dynamic_friction × the ground's normal impulse this substep, against the slide (at
	# most stopping it). Static friction is in the position passes.
	var pushed := PackedFloat32Array()
	pushed.resize(_x.size())
	var points := PackedVector2Array()
	points.resize(_x.size())
	var normals := PackedVector2Array()
	normals.resize(_x.size())
	for index: int in _c_part.size():
		var push: float = _contact_push[index]
		if _contact_active[index] == 0 or push <= 0.0:
			continue
		var b: int = _c_part[index]
		pushed[b] += push
		points[b] += _contact_point(index) * push
		normals[b] += _c_normal[index] * push
	for b: int in _x.size():
		if pushed[b] <= 0.0:
			continue
		var point: Vector2 = points[b] / pushed[b]
		var normal: Vector2 = normals[b].normalized()
		var arm: Vector2 = point - _x[b]
		var velocity: Vector2 = _v[b] + Vector2(-arm.y, arm.x) * _w[b]
		var slide: Vector2 = velocity - normal * velocity.dot(normal)
		var slide_speed: float = slide.length()
		if slide_speed < 0.0001:
			continue
		var direction: Vector2 = slide / slide_speed
		var normal_impulse: float = pushed[b] / h
		var tangent_w: float = _inv_mass[b] + _inv_inertia[b] * (arm.cross(direction) * arm.cross(direction))
		var amount: float = minf(settings.dynamic_friction * normal_impulse, slide_speed / tangent_w)
		var friction: Vector2 = -direction * amount
		_v[b] += friction * _inv_mass[b]
		_w[b] += arm.cross(friction) * _inv_inertia[b]


## Contact [param index]'s touching point on its part (the circle's point nearest the ground).
func _contact_point(index: int) -> Vector2:
	var b: int = _c_part[index]
	return _x[b] + Vector2.from_angle(_a[b]) * _c_offset[index] - _c_normal[index] * _radius[b]


## The velocity of contact [param index]'s touching point.
func _contact_velocity(index: int) -> Vector2:
	var b: int = _c_part[index]
	var arm: Vector2 = _contact_point(index) - _x[b]
	return _v[b] + Vector2(-arm.y, arm.x) * _w[b]


## How far (radians) joint [param b] is past its range (0 inside; + past the high end).
func joint_excess(b: int) -> float:
	var p: int = _parents[b]
	if p < 0 or _attached[b] == 0:
		return 0.0
	var allowed: Vector2 = _ranges[b]
	var middle: float = (allowed.x + allowed.y) * 0.5
	var half: float = (allowed.y - allowed.x) * 0.5
	var off: float = angle_difference(middle, angle_difference(_a[p], _a[b]))
	if off > half:
		return off - half
	if off < -half:
		return off + half
	return 0.0


# --- Helpers ----------------------------------------------------------------------------

## The bone's origin (its joint with its parent) of part [param b], in world space.
func _origin(b: int) -> Vector2:
	return _x[b] - Vector2.from_angle(_a[b]) * _half[b]


func _to_global(b: int, local: Vector2) -> Vector2:
	return _x[b] + local.rotated(_a[b])


func _to_local(b: int, point: Vector2) -> Vector2:
	return (point - _x[b]).rotated(-_a[b])


func _update_bones() -> void:
	for b: int in _bones.size():
		_bones[b].global_transform = Transform2D(_a[b], _x[b]) * _offsets[b]


static func _is_one_way(other: CollisionObject2D, shape_index: int) -> bool:
	return GroundProbe.is_one_way(other, shape_index)


# --- For tests (the ragdoll bench) and debug drawing ---------------------------------------

func part_count() -> int:
	return _x.size()


func get_parents() -> PackedInt32Array:
	return _parents


func get_ranges() -> Array[Vector2]:
	return _ranges


## Part [param b]'s bone origin (its joint), end, center of mass, angle, radius, mass,
## velocity and spin.
func part_origin(b: int) -> Vector2:
	return _origin(b)


func part_end(b: int) -> Vector2:
	return _x[b] + Vector2.from_angle(_a[b]) * _half[b]


func part_center(b: int) -> Vector2:
	return _x[b]


func part_angle(b: int) -> float:
	return _a[b]


func part_radius(b: int) -> float:
	return _radius[b]


func part_mass(b: int) -> float:
	return _mass[b]


func part_velocity(b: int) -> Vector2:
	return _v[b]


func part_spin(b: int) -> float:
	return _w[b]


## Where joint [param b]'s pin holds the child on the parent (world), for stretch checks.
func joint_anchor(b: int) -> Vector2:
	return _to_global(_parents[b], _anchor[b]) if _parents[b] >= 0 else _origin(b)


func get_start_velocities() -> Array[Vector2]:
	return _start_velocities


func get_time() -> float:
	return _time


func get_first_contact() -> float:
	return _first_contact
