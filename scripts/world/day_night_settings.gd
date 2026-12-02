class_name DayNightSettings
extends Resource
## Lengths of the day/night cycle, in real seconds. Dawn and dusk are the ends of the day.

@export var day_seconds: float = 600.0
@export var night_seconds: float = 360.0
@export var dawn_seconds: float = 90.0
@export var dusk_seconds: float = 90.0
## Clock time of sunrise. A full cycle is 24 hours on the clock.
@export_range(0.0, 24.0) var sunrise_hour: float = 5.0


func cycle_seconds() -> float:
	return day_seconds + night_seconds
