class_name BloodStains
extends Node
## Blood that builds up on a fighter (the player): each blow he lands spatters him (body,
## gear and what he holds) a little more, up to [member max_amount]; once he has been out
## of combat [member fade_delay] s it slowly fades, gone after [member fade_time] s from
## the most. Drawn by the rig's shader ([method HumanoidRig.set_blood]).

## Blood a blow adds: this at strength 0, twice it at strength 1.
@export var per_blow: float = 0.03
@export_range(0.0, 1.0) var max_amount: float = 0.85
## Reddening with it, at max_amount (none by default: only the blotches).
@export_range(0.0, 1.0) var max_tint: float = 0.0
@export var fade_delay: float = 25.0
@export var fade_time: float = 150.0

var _rig: HumanoidRig
var _amount: float = 0.0
var _quiet: float = 0.0


## The rig this blood is drawn on.
func track(rig: HumanoidRig) -> void:
	_rig = rig
	_apply()


## A blow landed with [param strength] 0..1.
func add_blow(strength: float) -> void:
	_amount = minf(_amount + per_blow * (1.0 + clampf(strength, 0.0, 1.0)), max_amount)
	_quiet = 0.0
	_apply()


## Still fighting (a swing): keeps the blood from fading.
func keep() -> void:
	_quiet = 0.0


func get_amount() -> float:
	return _amount


func _process(delta: float) -> void:
	_quiet += delta
	if _amount <= 0.0 or _quiet < fade_delay:
		return
	_amount = maxf(_amount - max_amount / maxf(fade_time, 0.01) * delta, 0.0)
	_apply()


func _apply() -> void:
	if is_instance_valid(_rig):
		_rig.set_blood(max_tint * _amount / maxf(max_amount, 0.01), _amount)
