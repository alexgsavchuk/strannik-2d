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
## neck bleeds).
@export_range(0.0, 1.0) var decapitation_chance: float = 0.0
## The severed head's throw: up (px/s, min/max), sideways along the blow (min/max), spin
## (rad/s, either way, up to).
@export var head_lift: Vector2 = Vector2(420.0, 640.0)
@export var head_push: Vector2 = Vector2(90.0, 280.0)
@export var head_spin: float = 9.0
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



## A member's health for its [param body_size], with [param roll] 0..1 its own chance.
func health_for(body_size: float, roll: float) -> float:
	var by_size: float = inverse_lerp(size_range.x, size_range.y, body_size) 		if size_range.y > size_range.x else 0.5
	var t: float = lerpf(roll, clampf(by_size, 0.0, 1.0), health_size_share)
	return roundf(lerpf(health_range.x, maxf(health_range.y, health_range.x), t))


@export_group("Groups")
## Members per group, inclusive.
@export var min_group_size: int = 1
@export var max_group_size: int = 3
## How far (px) members wander from where their group appeared.
@export var wander_radius: float = 320.0
