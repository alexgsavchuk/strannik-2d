class_name RagdollPart
extends Resource
## One body part of a [PhysicsRagdoll]: the bone it follows, its body and its joint to
## its parent bone. See [RagdollSettings].
##
## Joint limits are the child bone's local rotation in its parent's frame, in degrees, as
## the rig has it facing right (humanoid_rig.tscn). The ragdoll mirrors them for a
## character facing left. Limits on the root bone (the hip) are ignored.

@export var bone: StringName
## Share of the whole body's mass (masses are normalized to RagdollSettings.total_mass).
@export var mass_share: float = 1.0
## Capsule radius (px, at size 1) around the bone, from its origin to its end.
@export var radius: float = 6.0
## Joint range (degrees, local rotation in the parent bone's frame, facing right).
@export var limit_low: float = -45.0
@export var limit_high: float = 45.0
@export var linear_damp: float = 0.6
@export var angular_damp: float = 3.0
