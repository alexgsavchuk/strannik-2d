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
## Each member's size (1 = the rig's own size, as the player), picked at random in this
## range (min, max).
@export var size_range: Vector2 = Vector2(1.0, 1.0)
## Health of each member.
@export var max_health: float = 60.0
## Chance (0..1) a member drops coins when it dies, and how many (min, max).
@export_range(0.0, 1.0) var coin_drop_chance: float = 0.5
@export var coin_drop_count: Vector2i = Vector2i(1, 3)

@export_group("Groups")
## Members per group, inclusive.
@export var min_group_size: int = 1
@export var max_group_size: int = 3
## How far (px) members wander from where their group appeared.
@export var wander_radius: float = 320.0
