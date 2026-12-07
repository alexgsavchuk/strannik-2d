class_name WeatherAudio
extends Node
## Weather sounds (non-positional, Master bus): a rain loop whose volume follows
## [method Weather.get_rain], and thunder cracks now and then in heavy rain.

@export var weather: Weather

@export_group("Rain")
## Loops (set in its import settings).
@export var rain_sound: AudioStream
## Volume at full rain. The recording is quiet (about -41 dB average), hence the boost.
@export var rain_volume_db: float = 10.0
## Loudness follows rain ^ rain_curve (in amplitude), so light rain is quieter but audible.
@export var rain_curve: float = 0.8

@export_group("Thunder")
@export var thunder_sound: AudioStream
## Thunder only while rain is at least this (heavy rain is 1, light rain 0.35).
@export_range(0.0, 1.0) var thunder_min_rain: float = 0.7
## Seconds to the first crack once it is raining that hard, and between cracks.
@export var thunder_first_delay: Vector2 = Vector2(5.0, 18.0)
@export var thunder_interval: Vector2 = Vector2(20.0, 55.0)
## Volume (min, max). The recording peaks at 0.27, so +11 dB still stays under clipping.
@export var thunder_volume_db: Vector2 = Vector2(8.0, 11.0)
@export var thunder_pitch: Vector2 = Vector2(0.86, 1.04)

var _rain: AudioStreamPlayer
var _thunder: AudioStreamPlayer
var _thunder_timer: float = -1.0


func _ready() -> void:
	_rain = AudioStreamPlayer.new()
	_rain.name = "Rain"
	_rain.stream = rain_sound
	add_child(_rain)
	_thunder = AudioStreamPlayer.new()
	_thunder.name = "Thunder"
	_thunder.stream = thunder_sound
	add_child(_thunder)


func _process(delta: float) -> void:
	var rain: float = weather.get_rain() if weather else 0.0
	_update_rain(rain)
	_update_thunder(delta, rain)


func _update_rain(rain: float) -> void:
	if rain_sound == null:
		return
	if rain <= 0.001:
		if _rain.playing:
			_rain.stop()
		return
	_rain.volume_db = rain_volume_db + linear_to_db(pow(rain, rain_curve))
	if not _rain.playing:
		# A random point of the loop, so it doesn't always start the same way.
		_rain.play(randf() * rain_sound.get_length())


func _update_thunder(delta: float, rain: float) -> void:
	if thunder_sound == null:
		return
	if rain < thunder_min_rain:
		_thunder_timer = -1.0
		return
	if _thunder_timer < 0.0:
		_thunder_timer = randf_range(thunder_first_delay.x, thunder_first_delay.y)
		return
	_thunder_timer -= delta
	if _thunder_timer <= 0.0:
		play_thunder()
		_thunder_timer = randf_range(thunder_interval.x, thunder_interval.y)


## A thunder crack now (also for testing).
func play_thunder() -> void:
	if thunder_sound == null:
		return
	_thunder.volume_db = randf_range(thunder_volume_db.x, thunder_volume_db.y)
	_thunder.pitch_scale = randf_range(thunder_pitch.x, thunder_pitch.y)
	_thunder.play()
