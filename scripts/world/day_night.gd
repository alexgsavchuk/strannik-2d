class_name DayNight
extends Node
## The world clock. Knows nothing about visuals: other systems read it or listen to its signals.

## Emitted when the phase changes: [constant DAWN], [constant DAY], [constant DUSK] or [constant NIGHT].
signal phase_changed(phase: StringName)

const DAWN: StringName = &"dawn"
const DAY: StringName = &"day"
const DUSK: StringName = &"dusk"
const NIGHT: StringName = &"night"

@export var settings: DayNightSettings
@export_range(0.0, 24.0) var start_hour: float = 7.0
## 1 is normal speed, 0 stops the clock.
@export_range(0.0, 120.0) var time_scale: float = 1.0

## Seconds since sunrise.
var _time: float = 0.0
var _phase: StringName = DAY


func _ready() -> void:
	set_hour(start_hour)


func _process(delta: float) -> void:
	_set_time(_time + delta * time_scale)


## Clock time, 0 to 24.
func get_hour() -> float:
	return fposmod(settings.sunrise_hour + _time / settings.cycle_seconds() * 24.0, 24.0)


func set_hour(hour: float) -> void:
	_set_time(fposmod(hour - settings.sunrise_hour, 24.0) / 24.0 * settings.cycle_seconds())


## 0 at sunrise, 1 at sunset, just under 2 at the end of the night.
func get_progress() -> float:
	if _time < settings.day_seconds:
		return _time / settings.day_seconds
	return 1.0 + (_time - settings.day_seconds) / settings.night_seconds


func get_phase() -> StringName:
	return _phase


func _set_time(seconds: float) -> void:
	_time = fposmod(seconds, settings.cycle_seconds())
	var phase: StringName = _find_phase()
	if phase != _phase:
		_phase = phase
		phase_changed.emit(phase)


func _find_phase() -> StringName:
	if _time >= settings.day_seconds:
		return NIGHT
	if _time < settings.dawn_seconds:
		return DAWN
	if _time >= settings.day_seconds - settings.dusk_seconds:
		return DUSK
	return DAY
