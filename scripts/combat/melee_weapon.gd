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
## Chained quick swings (one started within chain_window s of the last quick swing ending)
## come up from below instead, with underhand_chance: the arm low and back, the blade
## trailing down, swung up through the aim. The first swing of a chain is always overhand.
@export var chain_window: float = 0.5
@export_range(0.0, 1.0) var underhand_chance: float = 0.4
@export var underhand_windup_pose: Vector3 = Vector3(-1.9, 0.4, -2.1)
@export var underhand_strike_pose: Vector3 = Vector3(1.0, 0.3, 0.8)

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

@export_group("Damage")
## The weapon's base damage per hit; swings deal a multiple of it.
@export var base_damage: float = 10.0
## Damage multiplier of a quick swing, and of a heavy swing at no wind-up and at a full one.
@export var quick_damage_scale: float = 1.0
@export var heavy_damage_scale: Vector2 = Vector2(1.6, 2.5)
## Each hit's damage varies randomly by up to this share either way (rounded to whole points).
@export_range(0.0, 0.5) var damage_variance: float = 0.1

@export_group("Hits")
## Strength (0..1) of a quick swing's hit, and of a heavy swing's at no wind-up and at a
## full one (it scales between them with the wind-up). Drives the target's reaction and
## the impact effects.
@export_range(0.0, 1.0) var quick_hit_strength: float = 0.4
@export var heavy_hit_strength: Vector2 = Vector2(0.7, 1.0)
## How far (tiles, on flat ground, for a target of the player's size) a quick hit and a
## heavy hit at no wind-up and at a full one knock the target back (flight plus slide).
@export var quick_knockback: float = 0.5
@export var heavy_knockback: Vector2 = Vector2(1.2, 2.0)
## Upward share of the knockback's launch speed (0 = a flat shove along the ground).
@export_range(0.0, 2.0) var knockback_lift: float = 0.45

@export_group("Trail")
## Swing trail (see SwingTrail): texture strip, x from the head (the blade now) to the
## tail, y from the inner edge to the outer edge. None = no trail.
@export var trail_texture: Texture2D
## Tint; alpha is the trail's opacity.
@export var trail_color: Color = Color(1.0, 1.0, 1.0, 0.5)
## How much of the blade's path (s) the trail covers; it fades out over the same time.
@export var trail_time: float = 0.1
## Where along the blade (0 = hand, 1 = tip) the trail's inner edge is.
@export_range(0.0, 0.95) var trail_inner: float = 0.3
## Random variation per swing (share) of the trail's width, reach and strength.
@export_range(0.0, 0.5) var trail_jitter: float = 0.15
