class_name RagdollOverlay
extends Node2D
## Debug drawing over a [PhysicsRagdoll] (the ragdoll bench): for each joint, its allowed
## range as an arc around the joint (from the parent part's direction), the child part's
## current direction as a line (green inside the range, red past it), and the body's center
## of mass as a dot.

var ragdoll: PhysicsRagdoll

const RADIUS: float = 16.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(ragdoll):
		return
	var parents: PackedInt32Array = ragdoll.get_parents()
	var ranges: Array[Vector2] = ragdoll.get_ranges()
	var com := Vector2.ZERO
	var mass: float = 0.0
	for b: int in ragdoll.part_count():
		com += ragdoll.part_center(b) * ragdoll.part_mass(b)
		mass += ragdoll.part_mass(b)
		var p: int = parents[b]
		if p < 0:
			continue
		var at: Vector2 = ragdoll.part_origin(b)
		var base: float = ragdoll.part_angle(p)
		var allowed: Vector2 = ranges[b]
		draw_arc(at, RADIUS, base + allowed.x, base + allowed.y, 16, Color(1.0, 1.0, 1.0, 0.55), 1.5)
		var over: bool = absf(ragdoll.joint_excess(b)) > deg_to_rad(ragdoll.settings.limit_slack)
		var color: Color = Color(1.0, 0.15, 0.1) if over else Color(0.3, 1.0, 0.4)
		draw_line(at, at + Vector2.from_angle(ragdoll.part_angle(b)) * RADIUS * 1.3, color, 2.0)
		draw_circle(at, 2.0, color)
	if mass > 0.0:
		com /= mass
		draw_circle(com, 5.0, Color(1.0, 0.85, 0.1))
		draw_circle(com, 2.0, Color(0.1, 0.1, 0.1))
