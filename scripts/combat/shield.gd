class_name Shield
extends HandItem
## A shield. Hold block to raise it toward the cursor. While blocking it stands in front of
## the character (seen edge-on, so narrow), tilted to face where he aims, and shows its
## face ([member block_texture]) instead of its inside.

@export var block_texture: Texture2D
## Offset from the hand in rig space (+x = ahead of the character), rotation from upright
## (before the aim tilt), and scale (narrow in x: the face is turned toward the enemy).
@export var block_position: Vector2 = Vector2(6.0, 4.0)
@export var block_rotation_degrees: float = 0.0
@export var block_scale: Vector2 = Vector2(0.78, 1.5)
## Share of the aim angle the raised shield tilts by (1 = its face points at the cursor),
## and the most it tilts either way (degrees).
@export_range(0.0, 1.0) var block_aim_tilt: float = 0.8
@export var block_max_tilt_degrees: float = 55.0
@export var block_z_index: int = 125
## Arm pose while blocking: shoulder (relative to the aim: 0 points at the cursor), elbow, wrist.
@export var block_pose: Vector3 = Vector3(-0.75, 1.2, 0.0)
