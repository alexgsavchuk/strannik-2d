class_name PlantWobble
extends Node
## Makes bushes wobble when a character moves through them: each bush is a damped spring
## shown as a skew around its base (on top of the wind sway). Running in hits harder
## than walking.

@export var world: GeneratedWorld
## The character pushing through (needs a velocity, like CharacterBody2D).
@export var body: CharacterBody2D
## Horizontal reach (share of a bush's drawn width) and height (px) within which the body
## touches it.
@export_range(0.1, 1.0) var touch_width: float = 0.38
@export var touch_height: float = 60.0
## How hard moving through pushes (rad/s per px/s of speed) on entry, and while inside.
@export var entry_kick: float = 0.016
@export var push: float = 0.025
## Spring stiffness (1/s²), damping ratio, and the largest lean (rad).
@export var stiffness: float = 140.0
@export_range(0.05, 1.0) var damping: float = 0.22
@export var max_lean: float = 0.45

var _bushes: Array[Sprite2D] = []
var _lean: PackedFloat32Array
var _lean_speed: PackedFloat32Array
var _inside: PackedByteArray


func _ready() -> void:
	if world != null:
		world.generated.connect(func(_layout: WorldLayout) -> void: _collect.call_deferred())
		_collect.call_deferred()


func _collect() -> void:
	_bushes = world.get_bushes()
	_lean = PackedFloat32Array(); _lean.resize(_bushes.size())
	_lean_speed = PackedFloat32Array(); _lean_speed.resize(_bushes.size())
	_inside = PackedByteArray(); _inside.resize(_bushes.size())


func _physics_process(delta: float) -> void:
	if body == null:
		return
	var feet: Vector2 = body.global_position
	var speed: float = body.velocity.x
	var damp: float = 2.0 * damping * sqrt(stiffness)
	for i: int in _bushes.size():
		var bush: Sprite2D = _bushes[i]
		if not is_instance_valid(bush):
			continue
		var at: Vector2 = bush.global_position
		var half: float = bush.texture.get_width() * bush.global_scale.x * touch_width
		var touching: bool = absf(feet.x - at.x) < half and absf(feet.y - at.y) < touch_height
		if touching and absf(speed) > 20.0:
			# Positive skew leans the top right: pushed along with the motion.
			if _inside[i] == 0:
				_lean_speed[i] += speed * entry_kick
			_lean_speed[i] += speed * push * delta
		_inside[i] = 1 if touching else 0
		if _lean[i] == 0.0 and _lean_speed[i] == 0.0:
			continue
		_lean_speed[i] += (-stiffness * _lean[i] - damp * _lean_speed[i]) * delta
		_lean[i] = clampf(_lean[i] + _lean_speed[i] * delta, -max_lean, max_lean)
		if absf(_lean[i]) < 0.001 and absf(_lean_speed[i]) < 0.01:
			_lean[i] = 0.0
			_lean_speed[i] = 0.0
		bush.skew = _lean[i]
