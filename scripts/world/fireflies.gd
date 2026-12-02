class_name Fireflies
extends Node2D
## A pool of fireflies that drift over the ground near the camera at night and light it up.

## Night progress over which they come out and go back (see [method DayNight.get_progress]).
const _OUT_START: float = 1.03
const _OUT_END: float = 1.25
const _BACK_START: float = 1.8
const _BACK_END: float = 1.96
## How far ahead they see cliffs, so they rise before reaching them.
const _LOOK_AHEAD: float = 128.0

@export var day_night: DayNight
@export var world: GeneratedWorld
@export var wind: Wind
@export var firefly_scene: PackedScene
@export_range(0, 80) var count: int = 16
@export var speed_min: float = 14.0
@export var speed_max: float = 38.0
## Heights above the ground they keep to.
@export var height_min: float = 24.0
@export var height_max: float = 300.0
## Narrowest strip around the camera they are spread over. Keeps them from crowding
## when zoomed in (each drawn tile block can only be lit by 16 lights).
@export var min_spread: float = 2600.0
@export_range(0.0, 4.0) var light_energy: float = 1.0
## How far a gale pushes them, in pixels per second.
@export var wind_push: float = 40.0

var _flies: Array[Firefly] = []
var _was_active: bool = false


func _ready() -> void:
	for i: int in count:
		var fly: Firefly = firefly_scene.instantiate()
		fly.setup(randf_range(speed_min, speed_max), randf_range(0.0, 0.9))
		add_child(fly)
		_flies.append(fly)
	hide()
	world.generated.connect(func(_layout: WorldLayout) -> void: _was_active = false)


func _process(delta: float) -> void:
	var activity: float = _get_activity()
	visible = activity > 0.0
	if not visible or world.layout == null:
		_was_active = false
		return
	var view: Rect2 = get_canvas_transform().affine_inverse() * get_viewport_rect()
	var spread: float = maxf(view.size.x * 1.2, min_spread)
	var left: float = view.get_center().x - spread * 0.5
	if not _was_active:
		for fly: Firefly in _flies:
			_place(fly, left + randf() * spread)
		_was_active = true
	var push: float = wind.get_force() * wind_push
	for fly: Firefly in _flies:
		fly.fly(delta, push)
		_keep_in_strip(fly, left, spread)
		_keep_at_height(fly, delta)
		fly.blink(delta, activity > fly.threshold, light_energy)


## 0 by day, 1 in the middle of the night. Follows the clock, so it works at any time scale.
func _get_activity() -> float:
	var progress: float = day_night.get_progress()
	return smoothstep(_OUT_START, _OUT_END, progress) * (1.0 - smoothstep(_BACK_START, _BACK_END, progress))


## Fireflies left behind by the camera or the wind reappear on the other side, out of view.
func _keep_in_strip(fly: Firefly, left: float, spread: float) -> void:
	if fly.position.x >= left and fly.position.x <= left + spread:
		return
	_place(fly, left + fposmod(fly.position.x - left, spread))


func _place(fly: Firefly, x: float) -> void:
	fly.position = Vector2(x, _ground_y(x) - randf_range(height_min, height_max))


func _keep_at_height(fly: Firefly, delta: float) -> void:
	var here: float = _ground_y(fly.position.x)
	var ground: float = minf(here,
		minf(_ground_y(fly.position.x - _LOOK_AHEAD), _ground_y(fly.position.x + _LOOK_AHEAD)))
	var target: float = clampf(fly.position.y, ground - height_max, ground - height_min)
	fly.position.y = lerpf(fly.position.y, target, 1.0 - exp(-2.5 * delta))
	fly.position.y = minf(fly.position.y, here - height_min * 0.5)


## Ground height under [param x]; over chasms, that of the nearest ground to the left or right.
func _ground_y(x: float) -> float:
	var column: int = world.get_column(x)
	var layout: WorldLayout = world.layout
	for offset: int in layout.width():
		for candidate: int in [column - offset, column + offset]:
			if candidate >= 0 and candidate < layout.width() and layout.has_ground(candidate):
				return world.get_surface_position(candidate).y
	return 0.0
