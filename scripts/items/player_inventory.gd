class_name PlayerInventory
extends Node
## The player's worn items and backpack. Worn items with gear are put on the rig through
## [member equipment]; the backpack's size comes from the item worn on the back.

signal equipment_changed
signal backpack_changed
signal quick_belt_changed

## The rig's [Equipment] node, which draws worn gear.
@export var equipment: Equipment
## Worn at the start (each goes in its type's first slot).
@export var starting_equipment: Array[ItemDefinition] = []
## In the backpack at the start.
@export var starting_backpack: Array[ItemAmount] = []
## The quick belt: items with a hand item (weapons, shields) on the number keys, slot 1
## first. Pushed to [member combat]'s quick_belt.
@export var quick_belt_size: int = 10
@export var starting_quick_belt: Array[ItemDefinition] = []
## Who draws the quick belt's items.
@export var combat: PlayerCombat

var backpack := Inventory.new()
var _worn: Dictionary = {}  # slot -> ItemDefinition
var _quick: Array[ItemDefinition] = []


func _ready() -> void:
	backpack.changed.connect(func() -> void: backpack_changed.emit())
	for item: ItemDefinition in starting_equipment:
		if item != null:
			wear(item)
	for amount: ItemAmount in starting_backpack:
		if amount != null and amount.item != null:
			backpack.add(amount.item, amount.count)
	_quick.resize(quick_belt_size)
	for i: int in mini(starting_quick_belt.size(), quick_belt_size):
		_quick[i] = starting_quick_belt[i]
	_push_quick_belt()
	if combat != null:
		combat.ammo_provider = self


## Back to what he starts with (a new run): everything worn, carried and on the quick
## belt is gone, and the starting equipment, backpack and belt are given again.
func reset_to_start() -> void:
	for i: int in _quick.size():
		set_quick(i, null)
	for i: int in backpack.capacity():
		backpack.set_stack(i, null)
	for slot: StringName in _worn.keys():
		var old: ItemDefinition = _worn[slot]
		if old != null and old.gear != null and equipment != null:
			equipment.unequip(old.gear.slot)
	_worn.clear()
	backpack.resize(0)
	for item: ItemDefinition in starting_equipment:
		if item != null:
			wear(item)
	for amount: ItemAmount in starting_backpack:
		if amount != null and amount.item != null:
			backpack.add(amount.item, amount.count)
	for i: int in mini(starting_quick_belt.size(), quick_belt_size):
		_quick[i] = starting_quick_belt[i]
	_push_quick_belt()
	equipment_changed.emit()


## How many rounds of ammo with [param subtype] (e.g. "9mm") are in the backpack: guns
## fire these (PlayerCombat.ammo_provider).
func count_ammo(subtype: String) -> int:
	var total: int = 0
	for i: int in backpack.capacity():
		var stack: ItemStack = backpack.get_stack(i)
		if _is_ammo(stack, subtype):
			total += stack.count
	return total


## Uses up [param count] rounds of ammo with [param subtype], from the last stacks first.
func use_ammo(subtype: String, count: int) -> void:
	var left: int = count
	for i: int in range(backpack.capacity() - 1, -1, -1):
		if left <= 0:
			break
		var stack: ItemStack = backpack.get_stack(i)
		if not _is_ammo(stack, subtype):
			continue
		var used: int = mini(left, stack.count)
		left -= used
		if used >= stack.count:
			backpack.set_stack(i, null)
		else:
			backpack.set_stack(i, ItemStack.new(stack.item, stack.count - used))


static func _is_ammo(stack: ItemStack, subtype: String) -> bool:
	return stack != null and stack.item != null and stack.item.type == ItemDefinition.Type.AMMO 		and stack.item.subtype == subtype


## Whether [param item] can go on the quick belt (it has a hand item).
static func fits_belt(item: ItemDefinition) -> bool:
	return item != null and item.hand_item != null


## Draws the quick belt's item [param index] into its hand (animated, as its number key
## does), unless it is in hand already. Called when an item is put on the belt.
func draw_quick(index: int) -> void:
	var item: ItemDefinition = get_quick(index)
	if item != null and item.hand_item != null and combat != null and not combat.is_held(item.hand_item):
		combat.draw(item.hand_item)


## The first empty quick belt slot, or -1.
func first_empty_quick() -> int:
	return _quick.find(null)


## The item in quick belt slot [param index] (0 = key 1), or null.
func get_quick(index: int) -> ItemDefinition:
	return _quick[index] if index >= 0 and index < _quick.size() else null


func set_quick(index: int, item: ItemDefinition) -> void:
	if index < 0 or index >= _quick.size():
		return
	var old: ItemDefinition = _quick[index]
	_quick[index] = item
	# Taken off the belt while in hand: it leaves the hand (unless it's still on the belt).
	if old != null and old.hand_item != null and combat != null and not _quick.has(old):
		combat.remove_held(old.hand_item)
	_push_quick_belt()


func _push_quick_belt() -> void:
	if combat != null:
		var belt: Array[HandItem] = []
		for item: ItemDefinition in _quick:
			belt.append(item.hand_item if item != null else null)
		combat.quick_belt = belt
	quick_belt_changed.emit()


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
