class_name Firefly
extends Node2D
## One pooled firefly, moved and lit by [Fireflies]. It is either fully lit or dark, never in between.

const _ON_SECONDS := Vector2(0.7, 2.2)
const _OFF_SECONDS := Vector2(0.8, 3.0)

## Share of the night's activity at which this one comes out.
var threshold: float = 0.0

var _speed: float = 0.0
var _heading: float = 0.0
var _turn_phase: float = 0.0
var _turn_rate: float = 0.0
var _bob_phase: float = 0.0
var _is_on: bool = false
var _blink_left: float = 0.0

@onready var _light: PointLight2D = $Light


func setup(speed: float, comes_out_at: float) -> void:
	_speed = speed
	threshold = comes_out_at
	_heading = randf() * TAU
	_turn_phase = randf() * TAU
	_turn_rate = randf_range(0.25, 0.7)
	_bob_phase = randf() * TAU
	_is_on = randf() < 0.5
	_blink_left = randf() * _ON_SECONDS.y


func fly(delta: float, wind_push: float) -> void:
	_turn_phase += _turn_rate * delta
	_heading += sin(_turn_phase) * 1.3 * delta
	_bob_phase += 2.0 * delta
	var velocity: Vector2 = Vector2.from_angle(_heading) * _speed
	# Flatter than tall, plus a little bobbing.
	velocity.y = velocity.y * 0.6 + sin(_bob_phase) * 8.0
	position += (velocity + Vector2(wind_push, 0.0)) * delta


## Blinks on and off while [param is_out]; otherwise stays dark.
func blink(delta: float, is_out: bool, energy: float) -> void:
	_blink_left -= delta
	if _blink_left <= 0.0:
		_is_on = not _is_on
		var seconds: Vector2 = _ON_SECONDS if _is_on else _OFF_SECONDS
		_blink_left = randf_range(seconds.x, seconds.y)
	visible = is_out and _is_on
	_light.energy = energy
