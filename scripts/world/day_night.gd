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


## The time of day in words: Dawn, Morning, High Noon, Afternoon, Late Afternoon, Evening,
## Dusk or Night (dawn, dusk and night are the phases; the day between is split by hour).
func get_period_name() -> String:
	match _phase:
		DAWN:
			return "Dawn"
		DUSK:
			return "Dusk"
		NIGHT:
			return "Night"
	var hour: float = get_hour()
	if hour < 11.0:
		return "Morning"
	if hour < 13.0:
		return "High Noon"
	if hour < 15.0:
		return "Afternoon"
	if hour < 16.5:
		return "Late Afternoon"
	return "Evening"


## The hour as "2 PM" (12-hour; midnight is 12 AM, noon 12 PM).
func get_hour_text() -> String:
	var hour: int = floori(get_hour()) % 24
	var shown: int = hour % 12
	if shown == 0:
		shown = 12
	return "%d %s" % [shown, "AM" if hour < 12 else "PM"]


## Clock time as "2:05 PM" (12-hour, AM/PM; midnight is 12:00 AM, noon 12:00 PM).
func get_time_text() -> String:
	var minutes: int = floori(get_hour() * 60.0) % (24 * 60)
	var hour: int = minutes / 60
	var shown: int = hour % 12
	if shown == 0:
		shown = 12
	return "%d:%02d %s" % [shown, minutes % 60, "AM" if hour < 12 else "PM"]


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
