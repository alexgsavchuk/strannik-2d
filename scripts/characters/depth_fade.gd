class_name DepthFade
extends Node
## Cross-fades a character between draw depths (z_index) instead of popping: when he
## steps from a background mesa to the ground (or back), whatever lies between the two
## depths (trees, bushes) covers or uncovers him gradually.
##
## During a fade he is drawn twice: the character itself at the farther depth, and a
## ghost at the nearer one, fading in (coming forward) or out (going back). The ghost is
## a second [RigPainter] of the same rig (so it always matches his pose) inside a
## [CanvasGroup], which fades it as one picture: limbs don't show through each other.
## Depth changes are rare (landing on another surface), so the ghost is built per fade.
## The ghost draws with a copy of the rig's material (hit_flash.gdshader), so it shows the
## same blood and flash; its `fade` is the ghost's opacity, since the group's fade reaches
## the parts' vertex alpha, which the shader reads to keep blood off the swing trail.

## What the ghost copies from the rig's material every frame.
const SYNCED: Array[StringName] = [&"flash", &"blood_tint", &"blood_amount", &"fade"]

## Length (s) of a fade.
@export var fade_time: float = 0.3

var _body: CanvasItem  # whose z_index is the character's depth
var _rig: Node2D
var _target_z: int = 0
var _ghost: CanvasGroup
var _ghost_material: ShaderMaterial
var _rig_material: ShaderMaterial
var _age: float = 0.0
var _forward: bool = false


## [param body] carries the character's z_index; [param rig] is what is drawn.
func setup(body: CanvasItem, rig: Node2D) -> void:
	_body = body
	_rig = rig
	_target_z = body.z_index


## The depth it is at, or heading to (mid-fade).
func get_depth() -> int:
	return _target_z


## Moves the character to depth [param z], fading.
func set_depth(z: int) -> void:
	if z == _target_z:
		return
	_finish()
	var from: int = _body.z_index
	_target_z = z
	if fade_time <= 0.0 or from == z:
		_body.z_index = z
		return
	# The character goes to (or stays at) the farther depth; the ghost takes the nearer.
	_forward = z > from
	_body.z_index = from if _forward else z
	_build_ghost(maxi(from, z))
	_age = 0.0
	_update_ghost()


func _process(delta: float) -> void:
	if _ghost == null:
		return
	_age += delta
	if _age >= fade_time:
		_finish()
		return
	_update_ghost()


func _update_ghost() -> void:
	var t: float = smoothstep(0.0, 1.0, _age / fade_time)
	_ghost.modulate.a = t if _forward else 1.0 - t
	if _ghost_material != null:
		for parameter: StringName in SYNCED:
			_ghost_material.set_shader_parameter(parameter, _rig_material.get_shader_parameter(parameter))
		var fade: Variant = _rig_material.get_shader_parameter(&"fade")
		_ghost_material.set_shader_parameter(&"fade", (float(fade) if fade != null else 1.0) * _ghost.modulate.a)


## Ends a fade at once: the character at its target depth, the ghost gone.
func _finish() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
		_ghost_material = null
	if _body != null:
		_body.z_index = _target_z


func _build_ghost(z: int) -> void:
	_ghost = CanvasGroup.new()
	_ghost.name = "DepthGhost"
	_ghost.z_as_relative = false
	_ghost.z_index = z + _rig.z_index + RigPainter.RIG_Z
	var painter := RigPainter.new()
	var rig_painter: CanvasItem = _rig.get(&"painter") as CanvasItem
	_rig_material = rig_painter.material as ShaderMaterial if rig_painter != null else null
	if _rig_material != null:
		_ghost_material = _rig_material.duplicate() as ShaderMaterial
		painter.material = _ghost_material
	painter.setup(_rig)
	_ghost.add_child(painter)
	_rig.get_parent().add_child(_ghost)
