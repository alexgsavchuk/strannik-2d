class_name ItemDefinition
extends Resource
## One kind of item (a red gem, a green sash, iron 9mm rounds). Stacks and inventories
## hold these with a count; the definition itself never changes in play.

## WEAPON and SHIELD (since 2026-12-07) and FIREARM (2026-12-09) are last, so saved items
## keep their values. WEAPON is a melee weapon. FOOD (2026-12-16) likewise.
enum Type { TREASURE, AMMO, BACKPACK, BELT, HEAD, FACE, NECK, SHOULDERS, CHEST, HANDS, LEGS, FEET, RING, TRINKET, WEAPON, SHIELD, FIREARM, FOOD }
## JUNK: next to worthless (droppings and the like). Last, so saved items keep their values.
enum Rarity { COMMON, UNCOMMON, RARE, JUNK }
## What a crafted item is made of: one material each (NONE: not applicable, e.g. gems).
enum ItemMaterial { NONE, CLOTH, LEATHER, IRON, WOOD }

## Shown names, matching [enum Type] and [enum Rarity].
const TYPE_NAMES: PackedStringArray = ["Treasure", "Ammo", "Backpack", "Belt", "Head", "Face",
	"Neck", "Shoulders", "Chest", "Hands", "Legs", "Feet", "Ring", "Trinket", "Melee", "Shield", "Firearm", "Food"]
const RARITY_NAMES: PackedStringArray = ["Common Item", "Uncommon Item", "Rare Item", "Junk"]
const MATERIAL_NAMES: PackedStringArray = ["", "Cloth", "Leather", "Iron", "Wood"]
## Equipment slots each type can be worn in (none: it can't be worn).
const TYPE_SLOTS: Dictionary = {
	Type.BACKPACK: [&"back"], Type.BELT: [&"waist"], Type.HEAD: [&"head"], Type.FACE: [&"face"],
	Type.NECK: [&"neck"], Type.SHOULDERS: [&"shoulders"], Type.CHEST: [&"chest"],
	Type.HANDS: [&"hands"], Type.LEGS: [&"legs"], Type.FEET: [&"feet"],
	Type.RING: [&"ring_1", &"ring_2"], Type.TRINKET: [&"trinket"],
}

@export var display_name: String = ""
@export var type: Type = Type.TREASURE
## Taking it from loot shows "+1 <name>" rising over where it was (off for gems).
@export var show_collected_text: bool = true
@export var rarity: Rarity = Rarity.COMMON
## What a crafted item is made of (NONE: not applicable).
@export var material: ItemMaterial = ItemMaterial.NONE
## Extra detail after the type, e.g. "9mm" for ammo (empty: none).
@export var subtype: String = ""
@export_multiline var description: String = ""
## Worth of one item, in gold.
@export var worth: int = 0
## Most that fit in one slot (1: doesn't stack).
@export var max_stack: int = 1
## Slot picture (40 × 40, background included).
@export var icon: Texture2D
## Sprites worn on the rig when equipped (none: nothing shows).
@export var gear: GearDefinition
## Backpack slots it gives when worn on the back (backpacks only).
@export var bag_slots: int = 0
## What it is in the hand (weapons and shields): kept on the quick belt, drawn with its
## number key ([PlayerCombat]).
@export var hand_item: HandItem

@export_group("Use")
## Food (and other consumables later) is used up: double click it (backpack or quick belt)
## or press its quick belt key. Eating it heals heal_amount health at once...
@export var heal_amount: int = 0
## ...and heal_per_second health a second for heal_duration s after (0: none). Eating
## another of it starts its time over; different foods' heals add up.
@export var heal_per_second: float = 0.0
@export var heal_duration: float = 0.0
## Seconds before it (or anything sharing its cooldown_group) can be used again.
@export var use_cooldown: float = 0.0
## Items with the same group share one cooldown (empty: its own).
@export var cooldown_group: StringName = &""
## The sprite held in the hand while it is used (eaten), and its size there.
@export var held_texture: Texture2D
@export var held_scale: float = 1.0

@export_group("Forage")
## Grows on bushes (GeneratedWorld.bush_forage): one of these is drawn on a bush that has
## some, and goes when the bush is picked clean.
@export var bush_textures: Array[Texture2D] = []


## Used up when used (food).
func is_consumable() -> bool:
	return type == Type.FOOD


## What its cooldown is kept under: its group, or itself.
func cooldown_key() -> Variant:
	return cooldown_group if cooldown_group != &"" else self


func get_type_name() -> String:
	return TYPE_NAMES[type]


## The type, plus the subtype if any: "Ammo · 9mm".
func get_type_line() -> String:
	return get_type_name() if subtype.is_empty() else "%s · %s" % [get_type_name(), subtype]


## The material's name ("Iron"), empty for none.
func get_material_name() -> String:
	return MATERIAL_NAMES[material]


## The tooltip's stat lines: a weapon's damage per hit (a sword's quick swing; a gun's shot) (from its hand item), a food's
## health. Empty: none.
func get_stat_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if hand_item is MeleeWeapon:
		var weapon: MeleeWeapon = hand_item
		lines.append("%s damage" % _damage_range(weapon.base_damage * weapon.quick_damage_scale,
			weapon.base_damage * weapon.quick_damage_scale, weapon.damage_variance))
	elif hand_item is Gun:
		var gun: Gun = hand_item
		lines.append("%s damage" % _damage_range(gun.base_damage, gun.base_damage, gun.damage_variance))
	if heal_amount > 0:
		lines.append("+%d health instantly" % heal_amount)
	if heals_over_time():
		lines.append(get_heal_over_time_line())
	return lines


## Heals over time once eaten (heal_per_second for heal_duration).
func heals_over_time() -> bool:
	return heal_per_second > 0.0 and heal_duration > 0.0


## "1 health/sec for 10 mins".
func get_heal_over_time_line() -> String:
	var rate: String = str(roundi(heal_per_second)) if is_equal_approx(heal_per_second, roundf(heal_per_second)) \
		else String.num(heal_per_second, 2)
	return "%s health/sec for %s" % [rate, duration_text(heal_duration)]


## A length of time in its largest unit: "10 mins", "1 min", "45 secs", "90 secs".
static func duration_text(seconds: float) -> String:
	var s: int = roundi(seconds)
	if s >= 60 and s % 60 == 0:
		return "%d min%s" % [s / 60, "" if s == 60 else "s"]
	return "%d sec%s" % [s, "" if s == 1 else "s"]


## Time left, for an effect's tooltip: "9 min 30 sec", "9 min", "45 sec".
static func time_left_text(seconds: float) -> String:
	var s: int = ceili(seconds)
	var m: int = s / 60
	s %= 60
	if m > 0 and s > 0:
		return "%d min %d sec" % [m, s]
	return "%d min" % m if m > 0 else "%d sec" % s


## Time left, short, for an effect's icon: "9m" (whole minutes left), under a minute "45s".
static func time_left_short(seconds: float) -> String:
	var s: int = ceili(seconds)
	return "%dm" % (s / 60) if s >= 60 else "%ds" % s


## "9–11" for damage from [param low] to [param high] before a ±[param variance] roll,
## rounded as hits are (at least 1).
static func _damage_range(low: float, high: float, variance: float) -> String:
	var a: int = maxi(roundi(low * (1.0 - variance)), 1)
	var b: int = maxi(roundi(high * (1.0 + variance)), 1)
	return str(a) if a == b else "%d–%d" % [a, b]


func get_rarity_name() -> String:
	return RARITY_NAMES[rarity]


## Equipment slots it can go in; empty if it can't be worn.
func get_equip_slots() -> Array:
	return TYPE_SLOTS.get(type, [])
