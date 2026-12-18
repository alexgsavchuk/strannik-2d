class_name Wind
extends Node
## Wind for a level: how strong, and which way. Drives the sway of foliage materials.
## Other systems can read [method get_force] or listen to [signal wind_changed].
## With a [member weather] (and follow_weather), the weather sets how hard it blows
## (Weather.get_wind) and it gusts around that (Weather.get_gusts, slow noise); when the
## weather changes it may turn around (turn_chance), easing through still air.

## Emitted when the requested wind changes. [param force] is signed: negative blows left.
signal wind_changed(force: float)

enum Direction { LEFT, RIGHT }

## Sway phase wraps here; a large whole number of turns, so materials with a
## different sway_rate don't jump.
const _PHASE_WRAP: float = TAU * 2000.0

## 0 is still air, 1 is a gale.
@export_range(0.0, 1.0, 0.01) var amount: float = 0.35:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		wind_changed.emit(get_target_force())
@export var direction: Direction = Direction.RIGHT:
	set(value):
		direction = value
		wind_changed.emit(get_target_force())
## How fast the wind reaches a new setting, in force per second.
@export_range(0.05, 5.0) var response: float = 0.6
## Sway speed in radians per second, in a breeze and in a gale.
@export var calm_sway_speed: float = 1.0
@export var gale_sway_speed: float = 3.2
## Materials using assets/shaders/foliage_sway.gdshader. Plants using them carry their sway
## phase in self_modulate (see GeneratedWorld.sway_phase_color).
@export var materials: Array[ShaderMaterial] = []

@export_group("Weather")
## Optional (the level sets it): the weather sets the strength (amount is then ignored).
@export var weather: Weather
## Follow the weather; off (e.g. the wind panel's slider was moved): amount and direction.
@export var follow_weather: bool = true
## Chance the wind turns around when the weather changes.
@export_range(0.0, 1.0) var turn_chance: float = 0.3
## How quickly the gusts rise and fall (noise frequency, per s).
@export var gust_frequency: float = 0.12

var _force: float = 0.0
var _phase: float = 0.0
var _gust_noise := FastNoiseLite.new()
var _time: float = 0.0
var _weather_amount: float = 0.0


func _ready() -> void:
	_gust_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_gust_noise.seed = randi()
	_gust_noise.frequency = gust_frequency
	_gust_noise.fractal_octaves = 2
	if weather != null:
		set_weather(weather)
	_force = get_target_force()
	_update_materials()


## Follows [param source]'s wind (see [member weather]).
func set_weather(source: Weather) -> void:
	if weather != null and weather.stage_changed.is_connected(_on_stage_changed):
		weather.stage_changed.disconnect(_on_stage_changed)
	weather = source
	if weather != null:
		weather.stage_changed.connect(_on_stage_changed)
		_weather_amount = _weather_strength()


func _process(delta: float) -> void:
	_time += delta
	if weather != null and follow_weather:
		_weather_amount = _weather_strength()
	_force = move_toward(_force, get_target_force(), response * delta)
	if _force == 0.0:
		_update_materials()
		return
	# Signed, so gusts travel the way the wind blows.
	var speed: float = lerpf(calm_sway_speed, gale_sway_speed, absf(_force))
	_phase = fmod(_phase + signf(_force) * speed * delta, _PHASE_WRAP)
	_update_materials()


## Current wind, from -1 (gale to the left) to 1 (gale to the right). Changes smoothly.
func get_force() -> float:
	return _force


## The wind that [method get_force] is moving toward.
func get_target_force() -> float:
	var strength: float = _weather_amount if weather != null and follow_weather else amount
	return strength if direction == Direction.RIGHT else -strength


## The strength the weather asks for now: its wind, plus or minus its gusts.
func _weather_strength() -> float:
	var gust: float = _gust_noise.get_noise_1d(_time) * 1.6  # roughly -1..1
	return clampf(weather.get_wind() + weather.get_gusts() * clampf(gust, -1.0, 1.0), 0.0, 1.0)


func _on_stage_changed(_stage: WeatherStage) -> void:
	if follow_weather and randf() < turn_chance:
		direction = Direction.LEFT if direction == Direction.RIGHT else Direction.RIGHT


func _update_materials() -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"wind_force", _force)
		material.set_shader_parameter(&"wind_phase", _phase)
