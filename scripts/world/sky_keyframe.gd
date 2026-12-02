class_name SkyKeyframe
extends Resource
## How the sky and world look at one moment of the day/night cycle.

## Matches [method DayNight.get_progress]: 0 sunrise, 1 sunset, 2 next sunrise.
@export_range(0.0, 2.0) var progress: float = 0.0
@export var background: Texture2D
## Multiplies everything in the world (not the sky or the HUD).
@export var world_tint: Color = Color.WHITE
@export var sun_color: Color = Color.WHITE
## Strength of the sun's light on the world.
@export_range(0.0, 2.0) var sun_energy: float = 0.3
@export_range(0.0, 1.0) var star_amount: float = 0.0
