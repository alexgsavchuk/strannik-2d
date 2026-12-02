class_name SkyCycle
extends Resource
## The looks of a full day, and the sun's path across the screen.

## Sorted by progress. The last one blends into the first.
@export var keyframes: Array[SkyKeyframe] = []

@export_group("Sun path (screen fractions)")
@export var sun_start_x: float = 0.04
@export var sun_end_x: float = 0.96
@export var sun_horizon_y: float = 0.56
@export var sun_peak_y: float = 0.13
## How far before sunrise and after sunset the sun still fades, in day lengths.
@export var sun_fade: float = 0.06


## Index of the keyframe at or before [param progress]; the next one wraps around.
func find_index(progress: float) -> int:
	for i: int in range(keyframes.size() - 1, -1, -1):
		if keyframes[i].progress <= progress:
			return i
	return keyframes.size() - 1


func get_sun_position(day_progress: float) -> Vector2:
	return Vector2(lerpf(sun_start_x, sun_end_x, day_progress),
		lerpf(sun_horizon_y, sun_peak_y, sin(day_progress * PI)))
