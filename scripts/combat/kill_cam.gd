class_name KillCam
extends Node
## Now and then, a kill with a charged (heavy) blow where a lot of blood has been spilled
## is showcased: the game eases down to [member slow_scale] speed while the camera zooms
## in on the kill ([method FollowCamera.set_showcase]), holds, then zooms back out and eases
## back to full speed. Timed in real seconds, so the slow motion doesn't slow itself.
##
## "A lot of blood": the [BattleHaze] heat around the kill is at least [member min_heat]
## (the haze shows from 3). Then it happens with [member chance], at most once per
## [member cooldown] s.

## Off for now (2026-12-06): on_kill does nothing. The code is kept.
@export var enabled: bool = false
@export var camera: FollowCamera
@export var haze: BattleHaze
@export_range(0.0, 1.0) var chance: float = 0.5
@export var min_heat: float = 4.0
@export var cooldown: float = 12.0
## Game speed at full slow motion (Engine.time_scale; 1 = normal).
@export_range(0.05, 1.0) var slow_scale: float = 0.5
## Real seconds: easing in, holding, easing out.
@export var ease_in: float = 0.35
@export var hold: float = 1.0
@export var ease_out: float = 0.8

var _rng := RandomNumberGenerator.new()
var _elapsed: float = INF  # real seconds into the current showcase (INF: none)
var _last: float = -INF  # real time (s) of the last one
var _point: Vector2 = Vector2.ZERO
var _ticks: int = 0


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if _elapsed != INF:
		Engine.time_scale = DebugGameSpeed.speed


## An enemy was killed at [param at] (world); [param heavy]: by a charged blow. True if a
## showcase starts.
func on_kill(at: Vector2, heavy: bool) -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	if not enabled or not heavy or _elapsed != INF or now - _last < cooldown:
		return false
	if haze != null and haze.heat_near(at) < min_heat:
		return false
	if _rng.randf() >= chance:
		return false
	_last = now
	_point = at
	_elapsed = 0.0
	_ticks = Time.get_ticks_usec()
	return true


func is_active() -> bool:
	return _elapsed != INF


func _process(_delta: float) -> void:
	if _elapsed == INF:
		return
	# Real time, not the (slowed) delta.
	var now: int = Time.get_ticks_usec()
	_elapsed += float(now - _ticks) / 1_000_000.0
	_ticks = now
	var level: float
	if _elapsed < ease_in:
		level = smoothstep(0.0, ease_in, _elapsed)
	elif _elapsed < ease_in + hold:
		level = 1.0
	else:
		level = 1.0 - smoothstep(ease_in + hold, ease_in + hold + ease_out, _elapsed)
	if _elapsed >= ease_in + hold + ease_out:
		level = 0.0
		_elapsed = INF
	Engine.time_scale = lerpf(1.0, slow_scale, level) * DebugGameSpeed.speed
	if camera != null:
		camera.set_showcase(level, _point)
