class_name ItemDefinition
extends Resource
## One kind of item (a red gem, a green sash, iron 9mm rounds). Stacks and inventories
## hold these with a count; the definition itself never changes in play.

enum Type { TREASURE, AMMO, BACKPACK, BELT, HEAD, FACE, NECK, SHOULDERS, CHEST, HANDS, LEGS, FEET, RING, TRINKET }
## JUNK: next to worthless (droppings and the like). Last, so saved items keep their values.
enum Rarity { COMMON, UNCOMMON, RARE, JUNK }

## Shown names, matching [enum Type] and [enum Rarity].
const TYPE_NAMES: PackedStringArray = ["Treasure", "Ammo", "Backpack", "Belt", "Head", "Face",
	"Neck", "Shoulders", "Chest", "Hands", "Legs", "Feet", "Ring", "Trinket"]
const RARITY_NAMES: PackedStringArray = ["Common Item", "Uncommon Item", "Rare Item", "Junk"]
## Equipment slots each type can be worn in (none: it can't be worn).
const TYPE_SLOTS: Dictionary = {
	Type.BACKPACK: [&"back"], Type.BELT: [&"waist"], Type.HEAD: [&"head"], Type.FACE: [&"face"],
	Type.NECK: [&"neck"], Type.SHOULDERS: [&"shoulders"], Type.CHEST: [&"chest"],
	Type.HANDS: [&"hands"], Type.LEGS: [&"legs"], Type.FEET: [&"feet"],
	Type.RING: [&"ring_1", &"ring_2"], Type.TRINKET: [&"trinket"],
}

@export var display_name: String = ""
@export var type: Type = Type.TREASURE
@export var rarity: Rarity = Rarity.COMMON
## What a crafted item is made of (empty: not applicable).
@export var material: String = ""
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


func get_type_name() -> String:
	return TYPE_NAMES[type]


## The type, plus the subtype if any: "Ammo · 9mm".
func get_type_line() -> String:
	return get_type_name() if subtype.is_empty() else "%s · %s" % [get_type_name(), subtype]


func get_rarity_name() -> String:
	return RARITY_NAMES[rarity]


## Equipment slots it can go in; empty if it can't be worn.
func get_equip_slots() -> Array:
	return TYPE_SLOTS.get(type, [])
