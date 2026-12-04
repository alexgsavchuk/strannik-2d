class_name Inventory
extends RefCounted
## A fixed number of slots, each empty (null) or holding an [ItemStack]. Used for the
## backpack and for things being looted.

signal changed

var _slots: Array[ItemStack] = []


func _init(capacity: int = 0) -> void:
	resize(capacity)


func capacity() -> int:
	return _slots.size()


## Changes the number of slots. Shrinking drops what was in the removed slots.
func resize(capacity: int) -> void:
	_slots.resize(maxi(capacity, 0))
	changed.emit()


func get_stack(index: int) -> ItemStack:
	return _slots[index] if index >= 0 and index < _slots.size() else null


## How many slots hold something.
func used() -> int:
	var count: int = 0
	for stack: ItemStack in _slots:
		if stack != null:
			count += 1
	return count


## Moves every stack to the front, keeping their order (before shrinking).
func compact() -> void:
	var stacks: Array[ItemStack] = []
	for stack: ItemStack in _slots:
		if stack != null:
			stacks.append(stack)
	for i: int in _slots.size():
		_slots[i] = stacks[i] if i < stacks.size() else null
	changed.emit()


## First empty slot, or -1.
func first_empty() -> int:
	return _slots.find(null)


func is_empty() -> bool:
	for stack: ItemStack in _slots:
		if stack != null:
			return false
	return true


## Adds [param count] of [param item]: topping up its stacks first, then into empty
## slots. Returns how many didn't fit.
func add(item: ItemDefinition, count: int) -> int:
	var left: int = count
	var max_stack: int = maxi(item.max_stack, 1)
	for stack: ItemStack in _slots:
		if left <= 0:
			break
		if stack != null and stack.item == item and stack.count < max_stack:
			var moved: int = mini(left, max_stack - stack.count)
			stack.count += moved
			left -= moved
	for i: int in _slots.size():
		if left <= 0:
			break
		if _slots[i] == null:
			var moved: int = mini(left, max_stack)
			_slots[i] = ItemStack.new(item, moved)
			left -= moved
	if left != count:
		changed.emit()
	return left


## Puts [param stack] in slot [param index] (null empties it).
func set_stack(index: int, stack: ItemStack) -> void:
	_slots[index] = stack
	changed.emit()


## Takes the whole stack out of slot [param index].
func take(index: int) -> ItemStack:
	var stack: ItemStack = _slots[index]
	if stack != null:
		_slots[index] = null
		changed.emit()
	return stack
