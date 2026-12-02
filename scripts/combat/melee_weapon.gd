class_name MeleeWeapon
extends HandItem
## A one-handed melee weapon. Click attack for a quick swing; hold it to wind up a
## heavy swing, released on letting go. Swings arc around the aim direction (toward the
## cursor). Poses are Vector3(shoulder, elbow, wrist); the shoulder is relative to
## pointing at the cursor (+ = above it), the wrist + tips the blade back, - rolls it
## forward and down (see HumanoidRig.set_arm_override).

@export_group("Quick swing")
@export var quick_windup_pose: Vector3 = Vector3(1.3, 1.0, 0.5)
@export var quick_strike_pose: Vector3 = Vector3(-1.05, 0.2, -1.0)
@export var quick_swing_time: float = 0.11
@export var quick_recover_time: float = 0.2
@export var quick_damage: float = 10.0

@export_group("Heavy swing")
## Holding attack longer than this (s) makes the release a heavy swing.
@export var hold_threshold: float = 0.18
## Time (s) to wind up fully; the arm rises continuously while attack is held, and a
## heavy swing released earlier starts from a partial wind-up.
@export var heavy_charge_time: float = 0.55
## Arm high and back, blade angled back and down behind the head.
@export var heavy_windup_pose: Vector3 = Vector3(2.3, 0.8, -0.5)
@export var heavy_strike_pose: Vector3 = Vector3(-1.3, 0.15, -1.0)
@export var heavy_swing_time: float = 0.17
@export var heavy_recover_time: float = 0.35
@export var heavy_damage: float = 25.0

@export_group("Parry")
