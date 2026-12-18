class_name WeatherStage
extends Resource
## One kind of weather (clear, partly cloudy, rain...). Weather blends between them.

@export var display_name: String = ""
## How much of the sky is covered, 0 (clear) to 1 (overcast). Hides the sun, greys and
## darkens the world, and brings more clouds (see Weather.get_cover).
@export_range(0.0, 1.0) var cover: float = 0.0
## How hard it rains, 0 (dry) to 1 (downpour).
@export_range(0.0, 1.0) var rain: float = 0.0
## How hard the wind blows in it, 0 (still) to 1 (a gale), and how much it gusts around
## that (± this, see Wind).
@export_range(0.0, 1.0) var wind: float = 0.3
@export_range(0.0, 1.0) var gusts: float = 0.1
## Seconds this weather lasts before it may change (min, max).
@export var duration: Vector2 = Vector2(50.0, 110.0)
