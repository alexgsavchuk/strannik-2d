class_name SwingTrail
extends Node2D
## A fading trail behind a swung blade. Instead of a fixed picture, it is a strip built
## along the blade's real path, so it fits any swing (quick or heavy, any reach or
## angle): each tick [method add_sample] records where the blade is, and the trail
## covers the last [member MeleeWeapon.trail_time] seconds of it, mapped onto the
## weapon's trail texture (x: head to tail, y: inner edge to outer edge).
##
## Lives under the rig, so it moves and flips with the character; the rig's [RigPainter] draws
## it among the limbs (see [method paint]). One per combat node,
## reused for every swing.

## Arc step (rad) the strip is subdivided into between samples (swings are fast, so
## samples are far apart; they are joined along arcs around the pivot, not straight).
const ARC_STEP: float = 0.05

var _weapon: MeleeWeapon
var _samples: Array[Dictionary] = []  # {time, pivot, inner_angle, inner_radius, outer_angle, outer_radius}
var _time: float = 0.0
## Ages are measured from here: the newest sample while recording (so the head stays on
## the blade between physics ticks), then the running clock.
var _now: float = 0.0
var _recording: bool = false
var _width_scale: float = 1.0
var _reach_scale: float = 1.0
var _alpha_scale: float = 1.0
var _points: Array[Dictionary] = []  # fine strip: {inner, outer, u}


func _ready() -> void:
	visible = false


## Starts a new trail for [param weapon], with a little random variation in size and
## strength so swings don't all look the same.
func begin(weapon: MeleeWeapon, rng: RandomNumberGenerator) -> void:
	_weapon = weapon
	_samples.clear()
	_time = 0.0
	_now = 0.0
	_recording = weapon.trail_texture != null
	var jitter: float = weapon.trail_jitter
	_width_scale = rng.randf_range(1.0 - jitter, 1.0 + jitter)
	_reach_scale = rng.randf_range(1.0 - jitter * 0.4, 1.0 + jitter * 0.4)
	_alpha_scale = rng.randf_range(1.0 - jitter, 1.0)
	visible = _recording


## Stops adding to the trail; what's there fades out as it ages.
func end() -> void:
	_recording = false


## Records the blade's position (rig space): [param pivot] is what it swings around
## (the shoulder), [param grip] the hand and [param tip] the blade's tip.
func add_sample(pivot: Vector2, grip: Vector2, tip: Vector2) -> void:
	if not _recording:
		return
	var outer: Vector2 = pivot + (tip - pivot) * _reach_scale
	var blade: Vector2 = outer - grip
	var inner: Vector2 = outer - blade * clampf((1.0 - _weapon.trail_inner) * _width_scale, 0.05, 1.0)
	var inner_angle: float = (inner - pivot).angle()
	var outer_angle: float = (outer - pivot).angle()
	if not _samples.is_empty():
		# Keep angles continuous, so the strip never wraps the long way round.
		var last: Dictionary = _samples[-1]
		inner_angle = float(last.inner_angle) + wrapf(inner_angle - float(last.inner_angle), -PI, PI)
		outer_angle = float(last.outer_angle) + wrapf(outer_angle - float(last.outer_angle), -PI, PI)
	_samples.append({"time": _time, "pivot": pivot,
		"inner_angle": inner_angle, "inner_radius": (inner - pivot).length(),
		"outer_angle": outer_angle, "outer_radius": (outer - pivot).length()})


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_now = float(_samples[-1].time) if _recording and not _samples.is_empty() else maxf(_time, _now)
	if not _recording and (_samples.is_empty() or _time - float(_samples[-1].time) > _weapon.trail_time):
		visible = false
		_samples.clear()
		return


## The rig's [RigPainter] draws the trail (in its place among the limbs), so it doesn't
## draw itself.
func paint(canvas: CanvasItem) -> void:
	if _weapon == null or _samples.size() < 2:
		return
	_build_strip()
	var color: Color = _weapon.trail_color
	color.a *= _alpha_scale
	var colors := PackedColorArray([color, color, color, color])
	for i: int in range(_points.size() - 1):
		var a: Dictionary = _points[i]
		var b: Dictionary = _points[i + 1]
		canvas.draw_primitive(PackedVector2Array([a.inner, a.outer, b.outer, b.inner]), colors,
			PackedVector2Array([Vector2(a.u, 0.0), Vector2(a.u, 1.0), Vector2(b.u, 1.0), Vector2(b.u, 0.0)]),
			_weapon.trail_texture)


## Fills _points from the newest sample back to trail_time ago, joined along arcs.
## u is the age as a share of trail_time (0 = the blade now, 1 = the tail).
func _build_strip() -> void:
	_points.clear()
	var length: float = maxf(_weapon.trail_time, 0.001)
	for i: int in range(_samples.size() - 1, 0, -1):
		var newer: Dictionary = _samples[i]
		var older: Dictionary = _samples[i - 1]
		var sweep: float = maxf(absf(float(newer.outer_angle) - float(older.outer_angle)),
			absf(float(newer.inner_angle) - float(older.inner_angle)))
		var steps: int = clampi(ceili(sweep / ARC_STEP), 1, 64)
		var start: int = 0 if _points.is_empty() else 1
		for s: int in range(start, steps + 1):
			var k: float = float(s) / float(steps)
			var age: float = _now - lerpf(float(newer.time), float(older.time), k)
			if age > length:
				# Cut the tail exactly at trail_time.
				var cut_k: float = inverse_lerp(_now - float(newer.time), _now - float(older.time), length)
				if cut_k > float(s - 1) / float(steps) or _points.is_empty():
					_points.append(_strip_point(newer, older, clampf(cut_k, 0.0, 1.0), 1.0))
				return
			_points.append(_strip_point(newer, older, k, age / length))


func _strip_point(newer: Dictionary, older: Dictionary, k: float, u: float) -> Dictionary:
	var pivot: Vector2 = (newer.pivot as Vector2).lerp(older.pivot, k)
	var inner: Vector2 = pivot + Vector2.from_angle(lerpf(newer.inner_angle, older.inner_angle, k)) \
		* lerpf(newer.inner_radius, older.inner_radius, k)
	var outer: Vector2 = pivot + Vector2.from_angle(lerpf(newer.outer_angle, older.outer_angle, k)) \
		* lerpf(newer.outer_radius, older.outer_radius, k)
	return {"inner": inner, "outer": outer, "u": u}
