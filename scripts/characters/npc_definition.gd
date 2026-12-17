class_name NpcDefinition
extends Resource
## A kind of NPC (e.g. bandits): how its members look and how they appear in the world.
## They all use the shared limb rig; this only picks their heads and gear.

@export var display_name: String = ""
## Names shown over members (each picks one at random); empty: display_name.
@export var name_variants: Array[String] = []
## One is picked at random per member.
@export var heads: Array[Texture2D] = []
## Shift (px, in the head sprite's own space: +y is down the face) so a head sits on the
## neck like the rig's own head does (heads differ in size: a beard hangs lower).
@export var head_offset: Vector2 = Vector2.ZERO
## Worn by every member (none: just the body).
@export var gear: Array[GearDefinition] = []
## Belts: a member wears one of these, picked at random, with belt_chance (0..1).
@export var belts: Array[GearDefinition] = []
@export_range(0.0, 1.0) var belt_chance: float = 0.0
## Clothes colours: each member wears one of these outfits (none: the rig's own colours),
## made lighter or darker as a whole by a factor in outfit_shade (min, max).
@export var outfits: Array[NpcOutfit] = []
@export var outfit_shade: Vector2 = Vector2(0.88, 1.12)
## Each member's size (1 = the rig's own size, as the player), picked at random in this
## range (min, max).
@export var size_range: Vector2 = Vector2(1.0, 1.0)
## Health of each member (min, max): bigger members get more. Where in the range is set by
## its size within size_range (health_size_share of it) and by chance (the rest).
@export var health_range: Vector2 = Vector2(60.0, 60.0)
@export_range(0.0, 1.0) var health_size_share: float = 0.7
## XP the player earns for killing one (0: none, no popup).
@export var xp: int = 0
## Blood on a hurt member, by the share of its health lost (0..1): it reddens up to
## blood_tint and its blood blotches cover up to blood_amount, curved by blood_curve (below
## 1 shows blood from the first hits).
@export_range(0.0, 1.0) var blood_tint: float = 0.4
@export_range(0.0, 1.0) var blood_amount: float = 1.0
@export var blood_curve: float = 0.7
## Chance (0..1) a member drops coins when it dies, and how many (min, max).
@export_range(0.0, 1.0) var coin_drop_chance: float = 0.5
## Chance a killing melee blow cuts its head off (NpcController: the head flies off and the
## neck bleeds). A killing shot rolls it only when the bullet struck the head.
@export_range(0.0, 1.0) var decapitation_chance: float = 0.0
## The severed head's throw: up (px/s, min/max), sideways along the blow (min/max), spin
## (rad/s, either way, up to).
@export var head_lift: Vector2 = Vector2(420.0, 640.0)
@export var head_push: Vector2 = Vector2(90.0, 280.0)
@export var head_spin: float = 9.0
## The head's sideways speed (px/s) right after the throw is capped at this, whatever the
## killing blow's knockback: a head is heavy and doesn't sail off.
@export var head_max_side_speed: float = 200.0
## The loose head (PhysicsRagdoll.make_loose): gravity multiplier (heavier), bounce off the
## ground (0..1), and damping (1/s) of its slide and spin while on the ground, so it comes
## to rest within a second or so instead of rolling away.
@export var head_gravity_scale: float = 1.5
@export_range(0.0, 1.0) var head_bounce: float = 0.45
@export var head_ground_slide_damp: float = 6.0
@export var head_ground_spin_damp: float = 14.0
## Below this speed (px/s) on the ground the head is damped hard (rolling resistance).
@export var head_stop_speed: float = 70.0
@export var coin_drop_count: Vector2i = Vector2i(1, 3)
## Chance a member drops a heart (a health pickup) when it dies, only while the player's
## health is below its max; which one is picked from health_drops by
## health_drop_weights (same order; missing weights count 1).
@export_range(0.0, 1.0) var health_drop_chance: float = 0.0
## Added to health_drop_chance the lower his health: all of it at none left, none at full.
@export_range(0.0, 1.0) var health_drop_low_bonus: float = 0.0
@export var health_drops: Array[PickupDefinition] = []
@export var health_drop_weights: PackedFloat32Array = PackedFloat32Array()



## A member's health for its [param body_size], with [param roll] 0..1 its own chance.
func health_for(body_size: float, roll: float) -> float:
	var by_size: float = inverse_lerp(size_range.x, size_range.y, body_size) 		if size_range.y > size_range.x else 0.5
	var t: float = lerpf(roll, clampf(by_size, 0.0, 1.0), health_size_share)
	return roundf(lerpf(health_range.x, maxf(health_range.y, health_range.x), t))


@export_group("Fighting")
## Chance (0..1) a group is hostile: its members attack the player once he comes within
## aggro_range. The others fight only once provoked: when he hits one of them, or any NPC
## within their aggro_range (then they stay hostile).
@export_range(0.0, 1.0) var hostile_chance: float = 0.0
## Drawn when it starts fighting (none: it doesn't fight back).
@export var weapon: MeleeWeapon
## Carried by shield_chance (0..1) of the members, raised to block the player's swings.
@export var shield: Shield
@export_range(0.0, 1.0) var shield_chance: float = 0.0
## Distance (px) within which it notices the player (hostile) or a fight (any).
@export var aggro_range: float = 650.0
## Seconds (min/max, random each time) between noticing the player, or being called into a
## fight by another NPC, and turning to fight. Being hit is answered at once.
@export var aggro_delay: Vector2 = Vector2(0.15, 0.9)
## The fight is given up once the player has been farther than this (px) for give_up_time (s):
## he can outrun it (it stays hostile, and takes up the fight again once he comes back within
## aggro_range). Keep it above aggro_range, so it doesn't turn straight back.
@export var leash_range: float = 1300.0
@export var give_up_time: float = 3.0
## Gunners (hybrids too) pursue further and longer: their own leash_range and give_up_time.
@export var gun_leash_range: float = 1900.0
@export var gun_give_up_time: float = 5.0
## Distance (px between feet, at size 1) from which it swings. Measured: the test sword
## lands on a target up to ~125 px away.
@export var reach: float = 105.0
## Farther than this (px) from the player it runs to him; nearer, it walks.
@export var run_distance: float = 380.0
## Each member's own pace (share of run / walk speed, min/max, picked once), wobbling by
## up to ±pace_wobble (share) every few seconds, so a group doesn't move in lockstep.
@export var run_pace: Vector2 = Vector2(0.8, 1.0)
@export var walk_pace: Vector2 = Vector2(0.75, 1.0)
@export_range(0.0, 0.5) var pace_wobble: float = 0.12
## On turning to fight, the chance it walks toward the player for a while (walk_first_time
## s, min/max) before breaking into a run, instead of running at once.
@export_range(0.0, 1.0) var walk_first_chance: float = 0.5
@export var walk_first_time: Vector2 = Vector2(0.6, 1.8)
## On turning to fight, the chance it waits draw_delay s (min/max) before drawing its
## weapons (it draws at once if the player comes within twice its reach, or hits it).
@export_range(0.0, 1.0) var draw_delay_chance: float = 0.5
@export var draw_delay: Vector2 = Vector2(0.4, 1.5)
## Never closer than this (px between feet, at size 1): it backs off (bodies don't collide).
@export var min_distance: float = 72.0
## Where it likes to stand, as a share of reach (min, max; picked now and then).
@export var stand_off: Vector2 = Vector2(0.75, 1.05)
## Extra distance (px) for each fighter between it and the player (they queue up).
@export var crowd_gap: float = 70.0
## Flanking: waiting in line behind another fighter, it checks every flank_check s (min,
## max) whether fewer fighters stand on the player's other side; if so, with flank_chance
## it runs past him (hopping over him) to that side.
@export_range(0.0, 1.0) var flank_chance: float = 0.5
@export var flank_check: Vector2 = Vector2(0.8, 1.8)
## Kiting: how long (s) each little step back, step in or pause lasts (min, max), and how
## much more it steps back the closer the player is than it likes.
@export var kite_step: Vector2 = Vector2(0.18, 0.5)
@export var kite_back_bias: float = 2.5
## Pause (s, min/max) between its attacks; a heavy one adds heavy_extra_gap.
@export var attack_gap: Vector2 = Vector2(0.75, 1.6)
@export var heavy_extra_gap: float = 0.35
## Chance an attack is heavy (wound up); more against a blocking player, less when he is
## winding up himself (a quick blow beats him to it).
@export_range(0.0, 1.0) var heavy_chance: float = 0.35
@export_range(0.0, 1.0) var heavy_vs_block_chance: float = 0.75
@export_range(0.0, 1.0) var heavy_vs_windup_chance: float = 0.1
## How long (s, min/max) it winds up a heavy blow.
@export var heavy_hold: Vector2 = Vector2(0.3, 0.55)
## A quick blow is telegraphed: attack held this long (s, min/max; under the weapon's
## hold_threshold, so it stays quick) raises the sword a little first, then it cocks it
## back over quick_prep_time (s; the player's is 0.06) before swinging.
@export var quick_hold: Vector2 = Vector2(0.09, 0.15)
@export var quick_prep_time: float = 0.11
## With a shield: chance it tries to block each swing the player starts at it, its
## reaction time (s, min/max), and how long (s) it keeps the shield up after the swing.
@export_range(0.0, 1.0) var block_chance: float = 0.7
@export var block_reaction: Vector2 = Vector2(0.06, 0.2)
@export var block_linger: float = 0.3
## With a shield, near the player (within guard_range × reach): chance each kite step is
## spent behind the raised shield (guarding), dropped when it attacks.
@export_range(0.0, 1.0) var guard_chance: float = 0.55
@export var guard_range: float = 1.8
## A heavy blow that breaks its guard: the shield stays down this long (s), and it reels
## back (backing off, leaning back) for guard_break_reel s once the shove is over.
@export var guard_break_recover: float = 2.0
@export var guard_break_reel: float = 0.7
## Getting brave: fighting the player from up on a drop taller than it would follow him
## down (the controller's chase_step_down), every leap_check s (random range) a melee
## fighter leaps down to him with leap_chance; it jumps drops up to leap_height px.
@export_range(0.0, 1.0) var leap_chance: float = 0.3
@export var leap_check: Vector2 = Vector2(1.5, 3.0)
@export var leap_height: float = 900.0

@export_group("Gunners")
## Carried instead of the weapon (and shield) by gun_chance (0..1) of the members: they keep
## their distance and shoot (see NpcController._shoot). Their ammo never runs out, but they
## reload when the gun is empty.
@export var gun: Gun
@export_range(0.0, 1.0) var gun_chance: float = 0.0
## How far (px, random range, re-rolled now and then) a gunner likes to stand from the target.
@export var gun_distance: Vector2 = Vector2(320.0, 520.0)
## Shoots only within this distance (px) and with a clear line to the target.
@export var shoot_range: float = 760.0
## Seconds aiming before the first shot of a burst.
@export var aim_time: Vector2 = Vector2(0.45, 0.8)
## Shots per burst, the gap (s) between them, and the pause (s) between bursts.
@export var burst: Vector2i = Vector2i(1, 3)
@export var burst_gap: Vector2 = Vector2(0.3, 0.45)
@export var burst_pause: Vector2 = Vector2(0.9, 1.8)
## Its aim wanders this far (px at the target, up or down) from his chest, picked anew for
## each shot, on top of the gun's own spread: it misses fairly often.
@export var aim_error: float = 190.0
## Share (0..1) of gunners that also carry the weapon (a sword) and fight hybrid: they
## switch to it when the target comes within sword_distance (px) and back to the gun once
## he is beyond gun_distance_back (px). The others are ranged only.
@export_range(0.0, 1.0) var hybrid_chance: float = 0.5
@export var sword_distance: float = 190.0
@export var gun_distance_back: float = 340.0
## Ranged-only gunners: within this distance (px) they back off at full pace (an aimed walk
## is slow), firing from the hip as they go.
@export var flee_distance: float = 170.0
## Ranged-only gunners also get away before he is on them: when he comes within
## retreat_distance (px), or closes in faster than retreat_closing (px/s) within
## retreat_distance + retreat_lookahead, they turn their back and run (retreat_time s,
## random range) until they are back near the distance they like, then turn and shoot.
## Not again for retreat_rest s (then, cornered, they back off firing from the hip).
@export var retreat_distance: float = 300.0
@export var retreat_closing: float = 140.0
@export var retreat_lookahead: float = 220.0
@export var retreat_time: Vector2 = Vector2(1.2, 2.4)
@export var retreat_rest: Vector2 = Vector2(1.2, 2.4)
## Gunners keep each way of moving (closing in, running in, holding, backing off) for
## gun_mode_hold s (random range) before changing it, so they don't flicker between them;
## a ranged-only one also waits it out before turning to run (unless he is within
## flee_distance). Holding with a clear shot inside the distance it likes, a ranged-only
## one backs off as it shoots with backstep_chance at each change.
@export var gun_mode_hold: Vector2 = Vector2(0.7, 1.6)
@export_range(0.0, 1.0) var backstep_chance: float = 0.4
## Ranged-only gunners back off (still facing him) inside this share of the distance they
## like (hybrids: 0.6).
@export_range(0.0, 1.0) var keep_away_share: float = 0.85

@export_group("Groups")
## Members per group, inclusive.
@export var min_group_size: int = 1
@export var max_group_size: int = 3
## How far (px) members wander from where their group appeared.
@export var wander_radius: float = 320.0
