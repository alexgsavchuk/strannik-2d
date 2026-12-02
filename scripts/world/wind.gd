class_name Wind
extends Node
## Wind for a level: how strong, and which way. Drives the sway of foliage materials.
## Other systems can read [method get_force] or listen to [signal wind_changed].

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

var _force: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	_force = get_target_force()
	_update_materials()


func _process(delta: float) -> void:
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
	return amount if direction == Direction.RIGHT else -amount


func _update_materials() -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"wind_force", _force)
		material.set_shader_parameter(&"wind_phase", _phase)
