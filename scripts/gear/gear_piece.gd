class_name GearPiece
extends Resource
## One sprite of a gear item, attached to one bone of the limb rig.

## What happens to the body sprite on the same bone while this piece is worn.
enum HideMode {
	## The piece is drawn over (or under) the body sprite.
	NONE,
	## The body sprite swaps to [member body_replacement] (e.g. a "bare neck" head).
	PARTIAL,
	## The body sprite is hidden.
	FULL,
}

## Bone name in the rig, e.g. &"Torso", &"Head", &"ForearmFront" (see [member HumanoidRig.BONES]).
@export var bone: StringName = &"Torso"
@export var texture: Texture2D
## Position and rotation in the bone's space. Bones point along +x: Torso and Head
## point up, limbs point down, feet point forward.
@export var position: Vector2 = Vector2.ZERO
@export var rotation_degrees: float = 0.0
## Draw order within the character. Body sprites use multiples of 10, back to front:
## far hand 10, far forearm 20, far upper arm 30, far foot 40, far shin 50, far thigh 60,
## pelvis 70, near foot 80, near shin 90, near thigh 100, torso 110, head 120,
## near hand 130, near forearm 140, near upper arm 150.
@export var z_index: int = 115
## Darken like the far-side limbs (use for pieces on *Back bones).
@export var far_side: bool = false
@export var hide_mode: HideMode = HideMode.NONE
## Used when [member hide_mode] is PARTIAL.
@export var body_replacement: Texture2D
