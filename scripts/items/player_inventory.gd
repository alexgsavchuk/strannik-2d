class_name PlayerInventory
extends Node
## The player's worn items and backpack. Worn items with gear are put on the rig through
## [member equipment]; the backpack's size comes from the item worn on the back.

signal equipment_changed
signal backpack_changed
signal quick_belt_changed
## [param item] was used (one taken from where it was; food: the eating has begun).
signal item_used(item: ItemDefinition)

## The rig's [Equipment] node, which draws worn gear.
@export var equipment: Equipment
## Worn at the start (each goes in its type's first slot).
@export var starting_equipment: Array[ItemDefinition] = []
## In the backpack at the start.
@export var starting_backpack: Array[ItemAmount] = []
## The quick belt: items with a hand item (weapons, shields) on the number keys, slot 1
## first, pushed to [member combat]'s quick_belt; and stacks of food (since 2026-12-16),
## eaten by their key (or a double click).
@export var quick_belt_size: int = 10
@export var starting_quick_belt: Array[ItemDefinition] = []
## Who draws the quick belt's items.
@export var combat: PlayerCombat

var backpack := Inventory.new()
var _worn: Dictionary = {}  # slot -> ItemDefinition
var _quick: Array[ItemDefinition] = []
var _quick_counts: Array[int] = []
## Cooldowns (ItemDefinition.cooldown_key() -> [seconds left, seconds in all]).
var _cooldowns: Dictionary = {}


func _ready() -> void:
	backpack.changed.connect(func() -> void: backpack_changed.emit())
	for item: ItemDefinition in starting_equipment:
		if item != null:
			wear(item)
	for amount: ItemAmount in starting_backpack:
		if amount != null and amount.item != null:
			backpack.add(amount.item, amount.count)
	_quick.resize(quick_belt_size)
	_quick_counts.resize(quick_belt_size)
	for i: int in mini(starting_quick_belt.size(), quick_belt_size):
		_quick[i] = starting_quick_belt[i]
		_quick_counts[i] = 1
	_push_quick_belt()
	if combat != null:
		combat.ammo_provider = self
		combat.quick_slot_pressed.connect(_on_quick_slot_pressed)


func _process(delta: float) -> void:
	for key: Variant in _cooldowns.keys():
		var left: Array = _cooldowns[key]
		left[0] = float(left[0]) - delta
		if float(left[0]) <= 0.0:
			_cooldowns.erase(key)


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
		_quick_counts[i] = 1
	_cooldowns.clear()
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


## Whether [param item] can go on the quick belt (it has a hand item, or is food).
static func fits_belt(item: ItemDefinition) -> bool:
	return item != null and (item.hand_item != null or item.is_consumable())


## How much of [param item]'s cooldown is left (1 = just used, 0 = ready). A gun's comes from
## [member combat] (the wait between shots, or the reload).
func get_cooldown(item: ItemDefinition) -> float:
	if item == null:
		return 0.0
	if item.hand_item != null and combat != null:
		return combat.get_item_cooldown(item.hand_item)
	var left: Variant = _cooldowns.get(item.cooldown_key())
	if left == null:
		return 0.0
	return clampf(float(left[0]) / maxf(float(left[1]), 0.001), 0.0, 1.0)


## Whether [param item] (a consumable) can be used now: off cooldown, and the hands free to
## eat.
func can_use(item: ItemDefinition) -> bool:
	return item != null and item.is_consumable() and get_cooldown(item) <= 0.0 		and (combat == null or combat.can_eat())


## Uses one [param item] from quick belt slot [param index]. True if it was used.
func use_quick(index: int) -> bool:
	var item: ItemDefinition = get_quick(index)
	if not can_use(item):
		return false
	var left: int = get_quick_count(index) - 1
	set_quick(index, item if left > 0 else null, left)
	_use(item)
	return true


## Uses one [param item] from backpack slot [param index]. True if it was used.
func use_backpack(index: int) -> bool:
	var stack: ItemStack = backpack.get_stack(index)
	if stack == null or not can_use(stack.item):
		return false
	backpack.set_stack(index, ItemStack.new(stack.item, stack.count - 1) if stack.count > 1 else null)
	_use(stack.item)
	return true


func _use(item: ItemDefinition) -> void:
	if item.use_cooldown > 0.0:
		_cooldowns[item.cooldown_key()] = [item.use_cooldown, item.use_cooldown]
	if combat != null:
		combat.eat(item)
	item_used.emit(item)


func _on_quick_slot_pressed(index: int) -> void:
	var item: ItemDefinition = get_quick(index)
	if item != null and item.is_consumable():
		use_quick(index)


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


## How many are in quick belt slot [param index] (food stacks; 1 for a hand item, 0 empty).
func get_quick_count(index: int) -> int:
	return _quick_counts[index] if get_quick(index) != null else 0


## Puts [param count] of [param item] in quick belt slot [param index] (null: empties it).
func set_quick(index: int, item: ItemDefinition, count: int = 1) -> void:
	if index < 0 or index >= _quick.size():
		return
	var old: ItemDefinition = _quick[index]
	_quick[index] = item
	_quick_counts[index] = maxi(count, 1) if item != null else 0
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
