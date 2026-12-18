class_name Weather
extends Node
## The level's weather: one of [member stages] at a time, blended gradually into the next.
## Others read [method get_cover] and [method get_rain] (smoothed, 0..1) each frame:
## Atmosphere (sun, sky, world colours), SkyClouds (how many clouds) and Rain; and
## [method get_wind] and [method get_gusts] (Wind).
## For testing it wanders on its own: after a stage's duration it moves one stage
## up or down the list (stages are ordered from clear to the worst weather).

signal stage_changed(stage: WeatherStage)

## Ordered from clear to the worst weather.
@export var stages: Array[WeatherStage] = []
@export var start_stage: int = 0
## Change weather by itself (for testing).
@export var wander: bool = true
## Chance a change goes toward clearer weather rather than worse (when both are possible).
@export_range(0.0, 1.0) var clearing_chance: float = 0.5
## How fast cover and rain follow the stage (per second): about 1 / seconds per full change.
@export var cover_rate: float = 0.06
@export var rain_rate: float = 0.1
@export var wind_rate: float = 0.05

var _index: int = 0
var _cover: float = 0.0
var _rain: float = 0.0
var _wind: float = 0.3
var _gusts: float = 0.1
var _timer: float = 0.0
var _test_rain: bool = false
var _held: bool = false
var _wander_before: bool = true


func _ready() -> void:
	if stages.is_empty():
		return
	_index = clampi(start_stage, 0, stages.size() - 1)
	_cover = stages[_index].cover
	_rain = stages[_index].rain
	_wind = stages[_index].wind
	_gusts = stages[_index].gusts
	_timer = _duration()


## Held (e.g. in Nav): no rain and a clear sky reported (get_rain, get_cover), and the
## weather itself stands still, so it is as it was when let go.
func set_held(on: bool) -> void:
	_held = on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func is_held() -> bool:
	return _held


func _process(delta: float) -> void:
	if stages.is_empty():
		return
	var stage: WeatherStage = stages[_index]
	# Clouds come before the rain and stay after it.
	var rain_target: float = stage.rain if _cover >= stage.cover - 0.1 else minf(stage.rain, _rain)
	_cover = move_toward(_cover, stage.cover, cover_rate * delta)
	_rain = move_toward(_rain, rain_target, rain_rate * delta)
	_wind = move_toward(_wind, stage.wind, wind_rate * delta)
	_gusts = move_toward(_gusts, stage.gusts, wind_rate * delta)
	if not wander:
		return
	_timer -= delta
	if _timer <= 0.0:
		var step: int = -1 if randf() < clearing_chance else 1
		if _index + step < 0 or _index + step >= stages.size():
			step = -step
		set_stage(_index + step)


## Sky cover, 0 (clear) to 1 (overcast). Changes gradually.
func get_cover() -> float:
	return 0.0 if _held else _cover


## Rain, 0 (dry) to 1 (downpour). Changes gradually.
func get_rain() -> float:
	return 0.0 if _held else _rain


## The wind's strength in this weather, 0 (still) to 1 (a gale), before gusts. Changes
## gradually; it stands still while held.
func get_wind() -> float:
	return _wind


## How much the wind gusts around get_wind (±). Changes gradually.
func get_gusts() -> float:
	return _gusts


func get_stage() -> WeatherStage:
	return stages[_index] if not stages.is_empty() else null


func get_stage_index() -> int:
	return _index


## Moves toward stage [param index] (blending in gradually) and holds it for its duration.
func set_stage(index: int) -> void:
	if stages.is_empty():
		return
	_index = clampi(index, 0, stages.size() - 1)
	_timer = _duration()
	stage_changed.emit(stages[_index])


## Testing: heads gradually into the worst stage (heavy rain) and holds it, not wandering;
## called again, heads back to clear and wanders again (if it did before).
func toggle_test_rain() -> void:
	if stages.is_empty():
		return
	_test_rain = not _test_rain
	if _test_rain:
		_wander_before = wander
		wander = false
		set_stage(stages.size() - 1)
	else:
		wander = _wander_before
		set_stage(0)


func is_test_rain() -> bool:
	return _test_rain


func _duration() -> float:
	var range_s: Vector2 = stages[_index].duration
	return randf_range(range_s.x, range_s.y)
