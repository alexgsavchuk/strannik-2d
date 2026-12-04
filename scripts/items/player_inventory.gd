class_name PlayerInventory
extends Node
## The player's worn items and backpack. Worn items with gear are put on the rig through
## [member equipment]; the backpack's size comes from the item worn on the back.

signal equipment_changed
signal backpack_changed

## The rig's [Equipment] node, which draws worn gear.
@export var equipment: Equipment
## Worn at the start (each goes in its type's first slot).
@export var starting_equipment: Array[ItemDefinition] = []
## In the backpack at the start.
@export var starting_backpack: Array[ItemAmount] = []

var backpack := Inventory.new()
var _worn: Dictionary = {}  # slot -> ItemDefinition


func _ready() -> void:
	backpack.changed.connect(func() -> void: backpack_changed.emit())
	for item: ItemDefinition in starting_equipment:
		if item != null:
			wear(item)
	for amount: ItemAmount in starting_backpack:
		if amount != null and amount.item != null:
			backpack.add(amount.item, amount.count)


func get_worn(slot: StringName) -> ItemDefinition:
	return _worn.get(slot)


## The worn backpack (null: none).
func get_bag() -> ItemDefinition:
	return get_worn(&"back")


## Wears [param item] in its type's first slot (at the start; what was there is gone).
func wear(item: ItemDefinition) -> void:
	var slots: Array = item.get_equip_slots()
	if slots.is_empty() or not set_worn(slots[0], item):
		push_warning("%s can't be worn" % item.display_name)


## Whether [param item] can go in equipment slot [param slot].
func fits(item: ItemDefinition, slot: StringName) -> bool:
	return item != null and slot in item.get_equip_slots()


## Puts [param item] in equipment slot [param slot] (null: empties it), swapping its gear
## on the rig. The caller keeps whatever was there. Refused (false) if the item doesn't
## fit the slot, or for the back: taking the bag off (its contents would have nowhere to
## go), or a bag too small for what's carried.
func set_worn(slot: StringName, item: ItemDefinition) -> bool:
	if item != null and not fits(item, slot):
		return false
	if slot == &"back" and (item == null or item.bag_slots < backpack.used()):
		return false
	var old: ItemDefinition = _worn.get(slot)
	if old != null and old.gear != null and equipment != null:
		equipment.unequip(old.gear.slot)
	if item != null:
		_worn[slot] = item
		if item.gear != null and equipment != null:
			equipment.equip(item.gear)
	else:
		_worn.erase(slot)
	if slot == &"back":
		backpack.compact()
		backpack.resize(item.bag_slots)
	equipment_changed.emit()
	return true


## Moves what fits of [param stack] into the backpack; returns how many didn't fit.
func pick_up(stack: ItemStack) -> int:
	return backpack.add(stack.item, stack.count)
