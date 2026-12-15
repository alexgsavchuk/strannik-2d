class_name MeleeHit
extends RefCounted
## One melee hit on a target: where and how it landed. Made by [PlayerCombat] (the
## player's or an NPC's) and given to the target's [code]take_hit(hit)[/code].

## World point of impact (on the target's body).
var point: Vector2
## Direction the hit drives (unit vector, world space).
var direction: Vector2
## 0..1: a quick swing is weaker, a fully wound-up heavy swing is 1.
var strength: float
## How far (px, + = right) the hit knocks the target back on flat ground, before its own
## size (see [method PlayerController.knock_back_by]).
var knockback_distance: float
## Upward share of the launch speed.
var knockback_lift: float
var heavy: bool
## Whole points of damage (already varied).
var damage: int
var attacker: Node2D
## A bullet, not a blow (set by PlayerCombat._make_shot_hit): a kill shot takes the head
## off only when it struck the head (see NpcController._die).
var shot: bool = false
## Set by the target's take_hit: its shield stopped the blow (no damage, no blood).
var blocked: bool = false
## Set with blocked when the blow was heavy: it broke the guard (the shield is knocked
## aside for a moment and the blocker is shoved back further).
var guard_broken: bool = false
