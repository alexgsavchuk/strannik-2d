class_name ItemDefinition
extends Resource
## One kind of item (a red gem, a green sash, iron 9mm rounds). Stacks and inventories
## hold these with a count; the definition itself never changes in play.

## WEAPON and SHIELD (since 2026-12-07) and FIREARM (2026-12-09) are last, so saved items
## keep their values. WEAPON is a melee weapon.
enum Type { TREASURE, AMMO, BACKPACK, BELT, HEAD, FACE, NECK, SHOULDERS, CHEST, HANDS, LEGS, FEET, RING, TRINKET, WEAPON, SHIELD, FIREARM }
## JUNK: next to worthless (droppings and the like). Last, so saved items keep their values.
enum Rarity { COMMON, UNCOMMON, RARE, JUNK }
## What a crafted item is made of: one material each (NONE: not applicable, e.g. gems).
enum ItemMaterial { NONE, CLOTH, LEATHER, IRON, WOOD }

## Shown names, matching [enum Type] and [enum Rarity].
const TYPE_NAMES: PackedStringArray = ["Treasure", "Ammo", "Backpack", "Belt", "Head", "Face",
	"Neck", "Shoulders", "Chest", "Hands", "Legs", "Feet", "Ring", "Trinket", "Melee", "Shield", "Firearm"]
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


func get_type_name() -> String:
	return TYPE_NAMES[type]


## The type, plus the subtype if any: "Ammo · 9mm".
func get_type_line() -> String:
	return get_type_name() if subtype.is_empty() else "%s · %s" % [get_type_name(), subtype]


## The material's name ("Iron"), empty for none.
func get_material_name() -> String:
	return MATERIAL_NAMES[material]


func get_rarity_name() -> String:
	return RARITY_NAMES[rarity]


## Equipment slots it can go in; empty if it can't be worn.
func get_equip_slots() -> Array:
	return TYPE_SLOTS.get(type, [])
