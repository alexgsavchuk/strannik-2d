extends Node2D
## Ragdoll test bench (scenes/tests/ragdoll_bench.tscn). Plays death scenarios
## deterministically (fixed fps, fixed seeds) and measures the physics ragdoll.
##
## A scenario is "<terrain>_<kill>_<state>_<facing>":
##   terrain: flat, slope (25°, falling away behind the victim), ledge (3-tile drop behind),
##            pit (2 wide, 2 deep, behind)
##   kill:    shot_front, shot_back, headshot, heavy, melee (the real sword path),
##            explosion_below
##   state:   standing, running, midjump
##   facing:  right, left (terrain mirrored with it, so the two should be mirror images
##            over the first mirror_window_s after the kill: later, float rounding grows in
##            a tumbling chain and the twins may come to rest apart, legitimately)
## plus "handoff_<state>_<facing>": death with no hit, to measure the hand-off pop alone.
##
## Arguments (after "--"):
##   --all              every scenario (numeric checks, one after another)
##   --scenario=a,b     those scenarios
##   --visual           one scenario, for Movie Maker: the camera follows the body, a debug
##                      overlay is drawn, the overlay is hidden for the last frames (the
##                      resting pose), and meta.json says which frame was the kill
##   --out=<dir>        output folder (default res://test_output/ragdoll)
## Writes <out>/report.json (numeric mode). See tools/ragdoll_bench.ps1 to run everything.

const TERRAINS: Array[String] = ["flat", "slope", "ledge", "pit"]
const KILLS: Array[String] = ["shot_front", "shot_back", "headshot", "heavy", "melee", "explosion_below"]
const STATES: Array[String] = ["standing", "running", "midjump"]
const FACINGS: Array[String] = ["right", "left"]
## Ticks after the kill to record (visual), and the longest a numeric run waits for rest.
const RECORD_TICKS: int = 150
const MAX_TICKS: int = 360
const TILE: float = 64.0
const SLOPE_DEGREES: float = 25.0
## Pass/fail thresholds (see docs/tech/characters.md, "Ragdoll bench").
const THRESHOLDS: Dictionary = {
	"joint_violation_peak_deg": 8.0,
	"joint_violation_rest_deg": 2.0,
	"separation_px": 2.0,
	"below_ground_peak_px": 6.0,
	"below_ground_rest_px": 3.0,
	"rest_after_contact_s": 2.0,
	"rest_after_kill_s": 3.5,
	"peak_speed": 1600.0,
	"peak_spin": 30.0,
	"pop_position_px": 2.0,
	"pop_velocity": 60.0,
	"mirror_position_px": 8.0,
	"mirror_angle_deg": 10.0,
	# The mirror check compares the twins over this long after the kill (approved
	# 2026-12-04: the twins start ~1e-6 px apart from Godot's own character motion, and a
	# tumbling chain grows that ~10× per 10 frames, so resting poses may differ by 100 px
	# without any mirroring bug; a real one shows within a few frames).
	"mirror_window_s": 0.25,
}

var _npc_scene: PackedScene = preload("res://scenes/characters/npc.tscn")
var _definition: NpcDefinition
var _queue: Array[String] = []
var _visual: bool = false
var _out: String = ""
var _results: Dictionary = {}

# The scenario being played.
var _name: String = ""
var _terrain: String = ""
var _kill: String = ""
var _state: String = ""
var _facing: float = 1.0
var _tick: int = 0
var _kill_tick: int = 0
var _npc: NpcController
var _world: Node2D
var _ragdoll: PhysicsRagdoll
var _metrics: Dictionary = {}
var _anim_now: Array[Vector2] = []  # bone origins at the last animated pose
var _anim_velocity: Array[Vector2] = []  # of each bone's middle
var _anim_middle: Array[Vector2] = []
var _overlay: RagdollOverlay
var _done_ticks: int = 0

@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	# Measure after everything else this tick (the ragdoll steps first).
	process_physics_priority = 100
	seed(1234)
	_definition = (load("res://resources/characters/bandit.tres") as NpcDefinition).duplicate()
	_definition.size_range = Vector2.ONE
	_definition.name_variants = []
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path("res://test_output/ragdoll")
	for arg: String in args:
		if arg == "--all":
			_queue = all_scenarios()
		elif arg.begins_with("--scenario="):
			for name: String in arg.trim_prefix("--scenario=").split(",", false):
				_queue.append(name)
		elif arg == "--visual":
			_visual = true
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	if _queue.is_empty():
		_queue = ["flat_melee_standing_right"]
	DirAccess.make_dir_recursive_absolute(_out)
	_next()


static func all_scenarios() -> Array[String]:
	var names: Array[String] = []
	for terrain: String in TERRAINS:
		for kill: String in KILLS:
			for state: String in STATES:
				for facing: String in FACINGS:
					names.append("%s_%s_%s_%s" % [terrain, kill, state, facing])
	for state: String in STATES:
		for facing: String in FACINGS:
			names.append("handoff_%s_%s" % [state, facing])
	return names


## The scenarios recorded for contact sheets (Movie Maker): all kills standing on flat
## ground, melee and heavy on every terrain, a shot while running and mid-jump; both facings.
static func visual_scenarios() -> Array[String]:
	var names: Array[String] = []
	for facing: String in FACINGS:
		for kill: String in KILLS:
			names.append("flat_%s_standing_%s" % [kill, facing])
		for terrain: String in ["slope", "ledge", "pit"]:
			for kill: String in ["melee", "heavy"]:
				names.append("%s_%s_standing_%s" % [terrain, kill, facing])
		names.append("flat_shot_front_running_%s" % facing)
		names.append("flat_shot_front_midjump_%s" % facing)
	return names


# --- Running scenarios -------------------------------------------------------------------

func _next() -> void:
	_clear()
	if _queue.is_empty():
		_finish()
		return
	_name = _queue.pop_front()
	var parts: PackedStringArray = _name.split("_")
	_facing = 1.0 if parts[parts.size() - 1] == "right" else -1.0
	_state = parts[parts.size() - 2]
	if parts[0] == "handoff":
		_terrain = "flat"
		_kill = "none"
	else:
		_terrain = parts[0]
		_kill = "_".join(parts.slice(1, parts.size() - 2))
	# Same random draws (the rig's hit kicks) for a scenario and its mirrored twin.
	seed(hash(_name.trim_suffix("_right").trim_suffix("_left")))
	_build_terrain()
	_spawn_victim()
	_tick = 0
	_kill_tick = 45 if _state != "midjump" else 42
	_metrics = {
		"terrain": _terrain, "kill": _kill, "state": _state, "facing": "right" if _facing > 0.0 else "left",
		"joint_violation_peak_deg": {}, "joint_violation_rest_deg": {},
		"separation_px": 0.0, "below_ground_peak_px": 0.0, "below_ground_rest_px": 0.0,
		"rest_after_kill_s": -1.0, "rest_after_contact_s": -1.0,
		"peak_speed": 0.0, "peak_spin": 0.0,
		"start_offset_px": 0.0, "pop_position_px": 0.0, "pop_velocity": 0.0,
		"mirror_track": [],
	}


func _physics_process(_delta: float) -> void:
	if _npc == null:
		return
	_tick += 1
	_drive_victim()
	if _tick == _kill_tick:
		_record_animation()
		_do_kill()
	elif _tick > _kill_tick and _ragdoll != null:
		_measure()
		var since: int = _tick - _kill_tick
		if _visual:
			_camera.global_position = _ragdoll.part_center(0)
			if since == RECORD_TICKS + 1:
				_overlay.visible = false
			if since >= RECORD_TICKS + 3:
				_finish()
		elif (_ragdoll.is_frozen() and since > 30) or since >= MAX_TICKS:
			_conclude()
			_next()
	if _visual and _tick <= _kill_tick:
		_camera.global_position = _npc.global_position + Vector2(0.0, -80.0)


## The victim's own motion before the kill: standing still, running toward where it
## faces, or a jump just before the kill (killed on the way up).
func _drive_victim() -> void:
	if _tick > _kill_tick:
		return
	match _state:
		"running":
			_npc.puppet_move = _facing if _tick > 5 else 0.0
			_npc.puppet_run = true
		"midjump":
			if _tick == 30:
				_npc.puppet_jump = true
			_npc.puppet_hold_jump = _tick >= 30
	_npc._look = _npc.global_position + Vector2(_facing * 400.0, -150.0)


func _do_kill() -> void:
	var back := Vector2(-_facing, 0.0)  # away from where it faces: a hit from the front
	var torso: Vector2 = _bone(&"Torso").global_transform * Vector2(25.0, 0.0)
	var head: Vector2 = _bone(&"Head").global_transform * Vector2(12.0, 0.0)
	var feet: Vector2 = _npc.global_position
	var hit: RagdollHit = null
	match _kill:
		"shot_front":
			hit = RagdollHit.make(torso, back * 420.0 + Vector2(0.0, -60.0), RagdollHit.Kind.SHOT)
		"shot_back":
			hit = RagdollHit.make(torso, -back * 420.0 + Vector2(0.0, -60.0), RagdollHit.Kind.SHOT)
		"headshot":
			hit = RagdollHit.make(head, back * 420.0, RagdollHit.Kind.SHOT)
			hit.headshot = true
		"heavy":
			hit = RagdollHit.make(torso, back * 700.0 + Vector2(0.0, -280.0), RagdollHit.Kind.HEAVY)
		"explosion_below":
			hit = RagdollHit.make(feet + back * 20.0 + Vector2(0.0, 30.0), Vector2(0.0, -900.0), RagdollHit.Kind.EXPLOSION)
		"melee":
			var melee := MeleeHit.new()
			melee.point = torso
			melee.direction = Vector2(back.x, -0.2).normalized()
			melee.strength = 0.4
			melee.knockback_distance = 32.0 * back.x
			melee.knockback_lift = 0.45
			melee.heavy = false
			melee.damage = 999
			melee.attacker = self
			_npc.take_hit(melee)
			_ragdoll = _npc._physics_ragdoll
	if _kill != "melee":
		_ragdoll = _npc.kill_with(hit)
	if _ragdoll == null:
		push_error("bench: no ragdoll for " + _name)
		_next()
		return
	var offset: float = 0.0
	for b: int in _ragdoll.part_count():
		offset = maxf(offset, _ragdoll.part_origin(b).distance_to(_anim_now[b]))
	_metrics.start_offset_px = offset
	if _visual:
		_overlay = RagdollOverlay.new()
		_overlay.ragdoll = _ragdoll
		_overlay.z_index = 3000
		add_child(_overlay)
		var meta := FileAccess.open(_out.path_join("meta.json"), FileAccess.WRITE)
		meta.store_string(JSON.stringify({"name": _name, "kill_frame": _tick, "record_ticks": RECORD_TICKS}))


func _record_animation() -> void:
	var motion: Array = _npc.rig.get_bone_motion()
	var bones: Array = motion[0]
	var now: Array = motion[1]
	var before: Array = motion[2]
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	_anim_now.clear()
	_anim_velocity.clear()
	_anim_middle.clear()
	for b: int in bones.size():
		var pose: Transform2D = now[b]
		var middle := Vector2((bones[b] as Bone2D).get_length() * 0.5, 0.0)
		_anim_now.append(pose.origin)
		_anim_middle.append(pose * middle)
		# The velocity of the bone's middle (where the part's center of mass is).
		_anim_velocity.append((pose * middle - (before[b] as Transform2D) * middle) / dt if before.size() == bones.size() else Vector2.ZERO)


# --- Measuring ---------------------------------------------------------------------------

func _measure() -> void:
	var parents: PackedInt32Array = _ragdoll.get_parents()
	var since: int = _tick - _kill_tick
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var violations: Dictionary = _metrics.joint_violation_peak_deg
	var below: float = 0.0
	for b: int in _ragdoll.part_count():
		var name: String = String(HumanoidRig.BONES[b])
		if parents[b] >= 0:
			var excess: float = absf(rad_to_deg(_ragdoll.joint_excess(b)))
			violations[name] = maxf(float(violations.get(name, 0.0)), excess)
			_metrics.separation_px = maxf(_metrics.separation_px, _ragdoll.joint_anchor(b).distance_to(_ragdoll.part_origin(b)))
		below = maxf(below, _below_ground(b))
		_metrics.peak_speed = maxf(_metrics.peak_speed, _ragdoll.part_velocity(b).length())
		_metrics.peak_spin = maxf(_metrics.peak_spin, absf(_ragdoll.part_spin(b)))
		# The pop: the first physics frame against the animation carried on one tick.
		if since == 1 and _kill == "none":
			var expected: Vector2 = _anim_middle[b] + _anim_velocity[b] * dt
			_metrics.pop_position_px = maxf(_metrics.pop_position_px, _ragdoll.part_center(b).distance_to(expected))
			_metrics.pop_velocity = maxf(_metrics.pop_velocity,
				(_ragdoll.part_velocity(b) - _anim_velocity[b]).length() - _ragdoll.settings.gravity * dt)
	_metrics.below_ground_peak_px = maxf(_metrics.below_ground_peak_px, below)
	# For the mirror check: center of mass and torso angle each tick of the window.
	if since >= 1 and float(since) * dt <= THRESHOLDS.mirror_window_s:
		var com := Vector2.ZERO
		var mass: float = 0.0
		for b: int in _ragdoll.part_count():
			com += _ragdoll.part_center(b) * _ragdoll.part_mass(b)
			mass += _ragdoll.part_mass(b)
		com /= mass
		(_metrics.mirror_track as Array).append([com.x, com.y, rad_to_deg(_ragdoll.part_angle(1))])
	if _ragdoll.is_frozen() and _metrics.rest_after_kill_s < 0.0:
		_metrics.rest_after_kill_s = float(since) * dt
		var contact: float = _ragdoll.get_first_contact()
		_metrics.rest_after_contact_s = _ragdoll.get_time() - contact if contact >= 0.0 else -1.0
		var rest: Dictionary = _metrics.joint_violation_rest_deg
		for b: int in _ragdoll.part_count():
			if parents[b] >= 0:
				rest[String(HumanoidRig.BONES[b])] = absf(rad_to_deg(_ragdoll.joint_excess(b)))
		_metrics.below_ground_rest_px = below


## How far (px) part [param b]'s capsule reaches below the terrain surface (0 if not).
## The capsule's ends are its bone's ends; its cap circles sit radius inside them.
func _below_ground(b: int) -> float:
	var radius: float = _ragdoll.part_radius(b)
	var a: Vector2 = _ragdoll.part_origin(b)
	var e: Vector2 = _ragdoll.part_end(b)
	var axis: Vector2 = (e - a)
	var inner: float = maxf(axis.length() * 0.5 - radius, 0.0)
	var center: Vector2 = (a + e) * 0.5
	var direction: Vector2 = axis.normalized() if axis.length() > 0.001 else Vector2.RIGHT
	var deepest: float = 0.0
	for point: Vector2 in [center - direction * inner, center, center + direction * inner]:
		deepest = maxf(deepest, point.y + radius - _surface_y(point.x))
	return deepest


func _conclude() -> void:
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	if _metrics.rest_after_kill_s < 0.0:
		_metrics.rest_after_kill_s = float(MAX_TICKS) * dt  # never came to rest
	var com := Vector2.ZERO
	var mass: float = 0.0
	for b: int in _ragdoll.part_count():
		com += _ragdoll.part_center(b) * _ragdoll.part_mass(b)
		mass += _ragdoll.part_mass(b)
	com /= mass
	_metrics.rest_com = [com.x, com.y]
	_metrics.rest_torso_angle_deg = rad_to_deg(_ragdoll.part_angle(1))
	_metrics.checks = _checks(_metrics)
	_metrics.pass = not (_metrics.checks as Dictionary).values().has(false)
	_results[_name] = _metrics


func _checks(m: Dictionary) -> Dictionary:
	var checks: Dictionary = {}
	var peak: float = 0.0
	for value: Variant in (m.joint_violation_peak_deg as Dictionary).values():
		peak = maxf(peak, float(value))
	var rest: float = 0.0
	for value: Variant in (m.joint_violation_rest_deg as Dictionary).values():
		rest = maxf(rest, float(value))
	checks.joint_violation_peak = peak <= THRESHOLDS.joint_violation_peak_deg
	checks.joint_violation_rest = rest <= THRESHOLDS.joint_violation_rest_deg
	checks.separation = m.separation_px <= THRESHOLDS.separation_px
	checks.below_ground_peak = m.below_ground_peak_px <= THRESHOLDS.below_ground_peak_px
	checks.below_ground_rest = m.below_ground_rest_px <= THRESHOLDS.below_ground_rest_px
	checks.rest_after_kill = m.rest_after_kill_s >= 0.0 and m.rest_after_kill_s <= THRESHOLDS.rest_after_kill_s
	checks.rest_after_contact = m.rest_after_contact_s >= 0.0 and m.rest_after_contact_s <= THRESHOLDS.rest_after_contact_s
	checks.peak_speed = m.peak_speed <= THRESHOLDS.peak_speed + 1.0
	checks.peak_spin = m.peak_spin <= THRESHOLDS.peak_spin + 0.01
	checks.start_offset = m.start_offset_px <= 0.5
	if m.kill == "none":
		checks.pop_position = m.pop_position_px <= THRESHOLDS.pop_position_px
		checks.pop_velocity = m.pop_velocity <= THRESHOLDS.pop_velocity
	return checks


func _finish() -> void:
	if not _visual:
		_mirror_checks()
		var passed: int = 0
		for name: String in _results:
			passed += 1 if _results[name].pass else 0
		var report := {"thresholds": THRESHOLDS, "passed": passed, "total": _results.size(), "scenarios": _results}
		var file := FileAccess.open(_out.path_join("report.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "  "))
		print("ragdoll bench: %d/%d scenarios pass -> %s" % [passed, _results.size(), _out.path_join("report.json")])
	get_tree().quit()


## Each left-facing scenario against its right-facing twin over the first mirror_window_s
## after the kill: the center of mass mirrored about the victim's start (x = 0) and the
## torso's angle mirrored, the worst tick of the window.
func _mirror_checks() -> void:
	for name: String in _results:
		if not name.ends_with("_right"):
			continue
		var twin: String = name.trim_suffix("_right") + "_left"
		if not _results.has(twin):
			continue
		var r: Dictionary = _results[name]
		var l: Dictionary = _results[twin]
		var position_error: float = 0.0
		var angle_error: float = 0.0
		var rt: Array = r.mirror_track
		var lt: Array = l.mirror_track
		for k: int in mini(rt.size(), lt.size()):
			var a: Array = rt[k]
			var c: Array = lt[k]
			position_error = maxf(position_error, Vector2(float(a[0]) + float(c[0]), float(a[1]) - float(c[1])).length())
			angle_error = maxf(angle_error, absf(rad_to_deg(angle_difference(deg_to_rad(float(a[2])), PI - deg_to_rad(float(c[2]))))))
		if rt.is_empty() or lt.is_empty():
			position_error = INF  # no track: fail rather than pass silently
		for result: Dictionary in [r, l]:
			result.erase("mirror_track")
			result.mirror_position_px = position_error
			result.mirror_angle_deg = angle_error
			result.checks.mirror = position_error <= THRESHOLDS.mirror_position_px and angle_error <= THRESHOLDS.mirror_angle_deg
			result.pass = not (result.checks as Dictionary).values().has(false)


# --- Scene ---------------------------------------------------------------------------

## Takes the last scenario out of the world at once (queue_free alone left its terrain in
## the physics space for one more frame, under the next victim: the next scenario then
## depended on the one before it).
func _clear() -> void:
	for node: Node in [_npc, _world, _overlay]:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_npc = null
	_world = null
	_overlay = null
	_ragdoll = null


## Ground height (y, px, down) at world x for the current terrain. "Behind" the victim (u > 0)
## is -facing in x, so the terrain mirrors with the facing.
func _surface_y(x: float) -> float:
	var u: float = -_facing * x
	match _terrain:
		"slope":
			return tan(deg_to_rad(SLOPE_DEGREES)) * u
		"ledge":
			return 0.0 if u < 40.0 else 3.0 * TILE
		"pit":
			return 2.0 * TILE if u >= 40.0 and u < 40.0 + 2.0 * TILE else 0.0
	return 0.0


func _build_terrain() -> void:
	_world = Node2D.new()
	_world.name = "Terrain"
	add_child(_world)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	_world.add_child(body)
	# The surface sampled from u = -1600 to 1600 (fine near the features), then down to a
	# deep bottom; a polygon in world x (mirrored with the facing).
	var points := PackedVector2Array()
	var us: Array[float] = []
	var u: float = -1600.0
	while u <= 1600.0:
		us.append(u)
		u += 8.0
	for edge: float in [40.0, 40.0 + 2.0 * TILE]:  # vertical walls: both sides of each
		us.append(edge - 0.01)
		us.append(edge)
	us.sort()
	for value: float in us:
		var x: float = -_facing * value
		points.append(Vector2(x, _surface_y(x)))
	if _facing < 0.0:
		points.reverse()
	points.append(Vector2(points[points.size() - 1].x, 2000.0))
	points.append(Vector2(points[0].x, 2000.0))
	# Collision as thin columns (each a convex quad from the surface down to the bottom): one
	# big concave polygon fails Godot's convex decomposition on the slope, ledge and pit.
	var surface: PackedVector2Array = points.slice(0, points.size() - 2)
	for i: int in surface.size() - 1:
		var a: Vector2 = surface[i]
		var c: Vector2 = surface[i + 1]
		if absf(c.x - a.x) < 0.001:
			continue  # a wall: the columns on either side make it
		var quad := CollisionShape2D.new()
		var convex := ConvexPolygonShape2D.new()
		convex.points = PackedVector2Array([a, c, Vector2(c.x, 2000.0), Vector2(a.x, 2000.0)])
		quad.shape = convex
		body.add_child(quad)
	var visual := Polygon2D.new()
	visual.polygon = points
	visual.color = Color(0.32, 0.27, 0.22)
	_world.add_child(visual)
	var grass := Line2D.new()
	grass.points = points.slice(0, points.size() - 2)
	grass.width = 6.0
	grass.default_color = Color(0.4, 0.55, 0.38)
	_world.add_child(grass)


func _spawn_victim() -> void:
	_npc = _npc_scene.instantiate()
	_npc.name = "Victim"
	add_child(_npc)
	_npc.spawn_at(Vector2(0.0, _surface_y(0.0)))
	_npc.setup(_definition, 0.0, 7)
	_npc.puppet = true
	_npc.physics_ragdoll = true  # the bench tests the physics ragdoll whatever the game default
	_npc._dir = int(_facing)
	_npc._look = _npc.global_position + Vector2(_facing * 400.0, -150.0)
	_npc.rig.look_target = _npc._look
	_camera.global_position = _npc.global_position + Vector2(0.0, -80.0)
	_camera.reset_smoothing()


func _bone(bone_name: StringName) -> Bone2D:
	return _npc.rig.find_child(String(bone_name), true, false) as Bone2D
