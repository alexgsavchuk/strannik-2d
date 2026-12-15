class_name Gun
extends HandItem
## A one-handed gun (the revolver): fired with the attack button (left mouse) toward the
## cursor, one shot per click (held, it keeps firing at fire_interval). With the off hand empty, holding the secondary button (right
## mouse) aims: the arm steadies (tighter spread), the view reaches further toward the
## cursor, he walks slower and can't run. With a shield in the off hand, the right button
## blocks instead, so it only fires from the hip. See [PlayerCombat].
##
## Shots are instant (a ray): characters it meets take a hit like a blade's ([MeleeHit]);
## terrain stops it.

@export_group("Aiming")
## Arm pose raised toward the cursor (shoulder relative to the aim, elbow, wrist): the arm
## straight out, the barrel along the forearm.
@export var aim_pose: Vector3 = Vector3(0.0, 0.05, 0.0)
## Seconds to raise the arm from the carry pose to the aim (also the delay of a shot from
## the hip), and to lower it again.
@export var raise_time: float = 0.08
@export var lower_time: float = 0.25
## The arm stays raised this long (s) after a shot before lowering.
@export var ready_time: float = 0.8
## Spread (degrees either side of the cursor) from the hip and fully aimed.
@export var hip_spread_degrees: float = 6.0
@export var aimed_spread_degrees: float = 1.0
## Spread added (degrees) by walking (at full walk; running adds as much again), by being
## in the air, and by each shot (the bloom, which settles back at bloom_recovery per s).
@export var move_spread_degrees: float = 2.5
@export var air_spread_degrees: float = 4.0
@export var shot_bloom_degrees: float = 1.6
@export var bloom_recovery: float = 4.0
## How fast (per s) the spread follows changes in aim and motion.
@export var spread_ease: float = 10.0
## Seconds to settle into a steady aim after pressing aim.
@export var steady_time: float = 0.25
## Walking speed while aiming (share of the normal walk).
@export_range(0.1, 1.0) var aim_walk_scale: float = 0.6

@export_group("Firing")
## Least time (s) between shots.
@export var fire_interval: float = 0.32
## Muzzle (texture px from the sprite's centre, unscaled): where shots and the flash start.
@export var muzzle: Vector2 = Vector2(26.0, -11.0)
## Where a spent cartridge comes out (texture px from the sprite's centre, like muzzle).
@export var eject_point: Vector2 = Vector2(-2.0, -6.0)
## How far (px) a shot reaches.
@export var shot_range: float = 1800.0
## Kick of the arm on a shot (rad, shoulder, upward) and time (s) to settle back.
@export var recoil: float = 0.35
@export var recoil_time: float = 0.14

@export_group("Ammo")
## Rounds it holds when loaded, and the ammo it takes: any Ammo item with this subtype
## (e.g. "9mm"). Each shot uses up one from the backpack.
@export var capacity: int = 6
@export var ammo_subtype: String = "9mm"
## Seconds a reload takes; the arm pose meanwhile (shoulder, elbow, wrist; absolute, like
## carry_pose): the gun brought in front of the chest.
@export var reload_time: float = 1.4
@export var reload_pose: Vector3 = Vector3(0.25, 1.5, -0.55)
## The free (off) hand's pose meanwhile, at the gun, working the rounds in (absolute).
@export var reload_off_pose: Vector3 = Vector3(0.2, 1.95, -0.2)

@export_group("Damage")
@export var base_damage: float = 18.0
@export_range(0.0, 0.5) var damage_variance: float = 0.1
## 0..1, as a swing's: drives the hit's blood, dust and reaction.
@export_range(0.0, 1.0) var hit_strength: float = 0.5
## Knockback (tiles) and upward share of it.
@export var knockback: float = 0.35
@export var knockback_lift: float = 0.25
