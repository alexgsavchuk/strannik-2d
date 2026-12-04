class_name HandItem
extends Resource
## Something carried in a hand and kept on the quick belt (number keys): a weapon or a
## shield. Drawn from and put away into the backpack.

enum Hand {
	## Right hand: the near side when facing right (the rig's *Front arm).
	MAIN,
	## Left hand: the far side when facing right (the rig's *Back arm).
	OFF,
}

@export var display_name: String = ""
@export var hand: Hand = Hand.MAIN
@export var texture: Texture2D
## Placement in the hand bone's space. The bone points along the forearm, toward the knuckles.
@export var position: Vector2 = Vector2.ZERO
@export var rotation_degrees: float = 0.0
@export var scale: Vector2 = Vector2.ONE
## Draw order in the rig (see GearPiece.z_index for the body's values).
@export var z_index: int = 125
## How much of the walk/run arm swing survives while carrying it (0 = arm held still).
@export_range(0.0, 1.0) var carry_arm_swing: float = 0.3
## Carry pose of the arm (see HumanoidRig.set_arm_override): shoulder, elbow, wrist (rad).
@export var carry_pose: Vector3 = Vector3(0.5, 1.3, 0.2)
## Added to the carry pose when moving: half of it walking, all of it running.
@export var carry_move_offset: Vector3 = Vector3.ZERO
