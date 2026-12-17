class_name ItemHand
extends Control
## The item stack on the mouse cursor, and the rules for moving items between the
## backpack, the equipment slots and the loot list. The [GameHud] forwards every slot's
## mouse presses here.
##
## - Left press on an item picks up the whole stack. Dragging it onto another slot and
##   letting go drops it there; letting go where it was keeps it on the cursor until the
##   next click on a slot ("click to pick up, click to put down").
## - Shift + left picks up half (rounded down, at least one). Right picks up one; right
##   on a stack of the same item adds one more to the hand (backpack and equipment only).
## - Dropping on an empty slot puts it there, on the same item merges (what doesn't fit
##   stays in the hand), on a different item swaps them. Equipment slots take only an
##   item that fits them. A drag that can't be (fully) dropped puts the rest back.
## - Loot rows: double click or Shift + click moves the whole stack straight into the
##   backpack; dragging (it's picked up once the mouse moves) puts it on a chosen slot.
##   A single click does nothing, so rows never shift under a double click. Right click
##   does nothing there. Nothing can be dropped into the loot.
## - Double click equips a backpack item (swapping out what was worn) or unequips a worn
##   one into the first empty backpack slot. Weapons and shields (a hand item) go on the
##   first empty quick belt slot instead; double click on the belt puts one in the backpack.
## - Double click on food (backpack or quick belt) eats one (since 2026-12-16), if it is off
##   cooldown and the hands are free.
## - The quick belt also holds stacks of food (since 2026-12-16), moved, split and merged
##   like backpack stacks.
## - The quick belt holds single items with a hand item, like an equipment slot: they move
##   between its slots and to and from the backpack (or straight from the loot). Put on the
##   belt from elsewhere (a drop or a double click), it is drawn into the hand at once.
## - Letting go away from any slot, clicking a panel or the world, Esc, or closing a
##   panel puts the stack back where it came from.

signal holding_changed(holding: bool)
## An item was put somewhere other than where it came from (not put back): from a slot of
## kind [param from] into one of kind [param to] ([enum ItemSlot.Kind]).
signal item_moved(from: int, to: int)
## [param count] of [param item] went from the loot list into the player's slots.
signal loot_taken(item: ItemDefinition, count: int)

## Mouse travel (screen px) that makes a press a drag.
const DRAG_DISTANCE: float = 6.0
## Opacity of the held item (the darkened drop target shows through a little).
const VIEW_ALPHA: float = 0.85

var inventory: PlayerInventory
var loot_panel: LootPanel
## Finds the slot under a screen point (set by the HUD).
var slot_at: Callable
## The held item keeps the offset from the cursor its slot had when it was picked up.
var _grab_offset: Vector2 = Vector2.ZERO

var held: ItemStack
var _origin: Dictionary = {}  # {kind, index, slot}
var _press_position: Vector2
var _press_ref: Dictionary = {}
## A loot row pressed but not picked up yet: it's picked up once the mouse moves.
var _pending_ref: Dictionary = {}
var _pressing: bool = false
var _view: ItemSlot


func setup(style_panel: HudPanel) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = ItemSlot.new()
	_view.setup(style_panel, ItemSlot.Kind.BACKPACK)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.modulate.a = VIEW_ALPHA
	_view.visible = false
	add_child(_view)


func is_holding() -> bool:
	return held != null


func _process(_delta: float) -> void:
	var target: ItemSlot = null
	if held != null:
		_view.position = get_global_mouse_position() + _grab_offset
		if slot_at.is_valid():
			target = slot_at.call(get_global_mouse_position())
	# The slot under the cursor is tracked here: while dragging, Godot sends no hover
	# events to other controls.
	var old: Variant = ItemSlot.drop_target  # may have been freed (loot rows are rebuilt)
	if target != old:
		ItemSlot.drop_target = target
		if is_instance_valid(old):
			old.queue_redraw()
		if target != null:
			target.queue_redraw()


# --- Mouse events from slots -------------------------------------------------------

func on_pressed(slot: ItemSlot, event: InputEventMouseButton) -> void:
	var ref: Dictionary = _ref(slot)
	if held == null:
		_grab_offset = slot.get_global_rect().position - event.global_position
	if ref.kind == ItemSlot.Kind.LOOT and event.button_index == MOUSE_BUTTON_LEFT 			and (event.double_click or event.shift_pressed):
		cancel()
		var stack: ItemStack = _stack_at(ref)
		if stack != null and _pick(ref, stack.count):
			_store_held()
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		cancel()
		_toggle_worn(ref)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		# Right-click takes one from the backpack or equipment, never from a loot list.
		var quick_food: bool = ref.kind == ItemSlot.Kind.QUICK and _stack_at(ref) != null and _stack_at(ref).item.is_consumable()
		if ref.kind != ItemSlot.Kind.LOOT and (ref.kind != ItemSlot.Kind.QUICK or quick_food):
			_take_one(ref)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if held != null:
		_drop_or_cancel(ref)
		return
	var stack: ItemStack = _stack_at(ref)
	if stack == null:
		return
	if ref.kind == ItemSlot.Kind.LOOT:
		_pending_ref = ref
		_pressing = true
		_press_position = event.global_position
		_press_ref = ref
		return
	var amount: int = maxi(stack.count / 2, 1) if event.shift_pressed else stack.count
	if _pick(ref, amount):
		_pressing = true
		_press_position = event.global_position
		_press_ref = ref


## The release is caught here, not on the slot: taking from the loot list rebuilds its
## rows, so the pressed row may be gone by then.
func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _pressing and not _pending_ref.is_empty() 			and motion.global_position.distance_to(_press_position) > DRAG_DISTANCE:
		var ref: Dictionary = _pending_ref
		_pending_ref = {}
		var stack: ItemStack = _stack_at(ref)
		if stack != null:
			_pick(ref, stack.count)
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _pressing:
		_on_released(button)


func _on_released(event: InputEventMouseButton) -> void:
	_pressing = false
	_pending_ref = {}
	if held == null:
		return
	var moved: bool = event.global_position.distance_to(_press_position) > DRAG_DISTANCE
	if not moved:
		return  # a click: the stack stays on the cursor
	var target: ItemSlot = slot_at.call(event.global_position) if slot_at.is_valid() else null
	if target != null and not _same(_ref(target), _press_ref):
		_drop_or_cancel(_ref(target))
	if held != null:
		cancel()  # dropped nowhere, refused, or only partly merged: the rest goes back


## Puts the held stack back where it came from (or wherever it fits).
func cancel() -> void:
	_pressing = false
	_pending_ref = {}
	if held == null:
		return
	var stack: ItemStack = held
	var origin_stack: ItemStack = _stack_at(_origin)
	if _origin.kind != ItemSlot.Kind.LOOT and (origin_stack == null or origin_stack.item == stack.item):
		stack = _put(_origin, stack)
	if stack != null and _origin.kind == ItemSlot.Kind.LOOT and _loot() != null:
		stack = _left(stack, _loot().add(stack.item, stack.count))
	if stack != null:
		stack = _left(stack, inventory.backpack.add(stack.item, stack.count))
	if stack != null and _loot() != null:
		stack = _left(stack, _loot().add(stack.item, stack.count))
	_set_held(stack)


# --- Actions -----------------------------------------------------------------------

func _take_one(ref: Dictionary) -> void:
	var stack: ItemStack = _stack_at(ref)
	if stack == null:
		return
	if held != null and (held.item != stack.item or held.count >= maxi(held.item.max_stack, 1)):
		return
	_pick(ref, 1)


func _drop_or_cancel(ref: Dictionary) -> void:
	if ref.kind == ItemSlot.Kind.LOOT:
		cancel()
		return
	var before: ItemStack = held
	_set_held(_put(ref, held))
	var placed: bool = held == null or held.item != before.item or held.count < before.count
	if placed and not _same(ref, _origin):
		if _origin.kind == ItemSlot.Kind.LOOT:
			var kept: int = held.count if held != null and held.item == before.item else 0
			loot_taken.emit(before.item, before.count - kept)
		item_moved.emit(_origin.kind, ref.kind)
		if ref.kind == ItemSlot.Kind.QUICK and _origin.kind != ItemSlot.Kind.QUICK:
			inventory.draw_quick(ref.index)


## Moves the held stack into the backpack; what doesn't fit goes back to the loot.
func _store_held() -> void:
	var count: int = held.count
	var item: ItemDefinition = held.item
	var stack: ItemStack = _left(held, inventory.backpack.add(held.item, held.count))
	if stack == null or stack.count < count:
		if _origin.kind == ItemSlot.Kind.LOOT:
			loot_taken.emit(item, count - (stack.count if stack != null else 0))
		item_moved.emit(_origin.kind, ItemSlot.Kind.BACKPACK)
	if stack != null and _loot() != null:
		stack = _left(stack, _loot().add(stack.item, stack.count))
	_set_held(stack)


## Double click: wear a backpack item, or put a worn one in the backpack.
func _toggle_worn(ref: Dictionary) -> void:
	var stack: ItemStack = _stack_at(ref)
	if stack == null:
		return
	if stack.item.is_consumable():
		# Food: eaten, one at a time.
		if ref.kind == ItemSlot.Kind.QUICK:
			inventory.use_quick(ref.index)
		elif ref.kind == ItemSlot.Kind.BACKPACK:
			inventory.use_backpack(ref.index)
		return
	if ref.kind == ItemSlot.Kind.EQUIPMENT:
		var free: int = inventory.backpack.first_empty()
		if free >= 0 and inventory.set_worn(ref.slot, null):
			inventory.backpack.set_stack(free, ItemStack.new(stack.item, 1))
			item_moved.emit(ItemSlot.Kind.EQUIPMENT, ItemSlot.Kind.BACKPACK)
		return
	if ref.kind == ItemSlot.Kind.QUICK:
		var spare: int = inventory.backpack.first_empty()
		if spare >= 0:
			inventory.set_quick(ref.index, null)
			inventory.backpack.set_stack(spare, ItemStack.new(stack.item, 1))
			item_moved.emit(ItemSlot.Kind.QUICK, ItemSlot.Kind.BACKPACK)
		return
	if ref.kind != ItemSlot.Kind.BACKPACK:
		return
	if PlayerInventory.fits_belt(stack.item):
		var belt: int = inventory.first_empty_quick()
		if belt >= 0 and stack.count == 1:
			inventory.backpack.set_stack(ref.index, null)
			inventory.set_quick(belt, stack.item)
			item_moved.emit(ItemSlot.Kind.BACKPACK, ItemSlot.Kind.QUICK)
			inventory.draw_quick(belt)
		return
	var slots: Array = stack.item.get_equip_slots()
	if slots.is_empty() or stack.count != 1:
		return
	var slot: StringName = slots[0]
	for candidate: StringName in slots:
		if inventory.get_worn(candidate) == null:
			slot = candidate
			break
	var old: ItemDefinition = inventory.get_worn(slot)
	inventory.backpack.set_stack(ref.index, null)
	if not inventory.set_worn(slot, stack.item):
		inventory.backpack.set_stack(ref.index, stack)
		return
	if old != null:
		# A bag swap compacts the backpack, so the old item goes in the first free slot.
		var where: int = ref.index if inventory.backpack.get_stack(ref.index) == null else inventory.backpack.first_empty()
		if where >= 0:
			inventory.backpack.set_stack(where, ItemStack.new(old, 1))
		else:
			inventory.set_worn(slot, old)  # no room: undo
			inventory.backpack.add(stack.item, 1)
			return
	item_moved.emit(ItemSlot.Kind.BACKPACK, ItemSlot.Kind.EQUIPMENT)


# --- Containers --------------------------------------------------------------------

func _ref(slot: ItemSlot) -> Dictionary:
	return {"kind": slot.kind, "index": slot.index, "slot": slot.equip_slot}


func _same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.kind == b.kind and a.index == b.index and a.slot == b.slot


func _loot() -> Inventory:
	return loot_panel.get_contents() if loot_panel != null and loot_panel.is_open() else null


func _container(ref: Dictionary) -> Inventory:
	match ref.kind:
		ItemSlot.Kind.BACKPACK:
			return inventory.backpack
		ItemSlot.Kind.LOOT:
			return _loot()
	return null


func _stack_at(ref: Dictionary) -> ItemStack:
	if ref.kind == ItemSlot.Kind.QUICK:
		var tool: ItemDefinition = inventory.get_quick(ref.index)
		return ItemStack.new(tool, inventory.get_quick_count(ref.index)) if tool != null else null
	if ref.kind == ItemSlot.Kind.EQUIPMENT:
		var item: ItemDefinition = inventory.get_worn(ref.slot)
		return ItemStack.new(item, 1) if item != null else null
	var container: Inventory = _container(ref)
	return container.get_stack(ref.index) if container != null else null


## Moves [param amount] from [param ref] into the hand (added to it if it holds the same
## item). False if nothing could be taken.
func _pick(ref: Dictionary, amount: int) -> bool:
	var stack: ItemStack = _stack_at(ref)
	if stack == null or amount <= 0:
		return false
	if ref.kind == ItemSlot.Kind.EQUIPMENT:
		if not inventory.set_worn(ref.slot, null):
			return false  # e.g. the bag
	elif ref.kind == ItemSlot.Kind.QUICK:
		var left: int = stack.count - amount
		inventory.set_quick(ref.index, stack.item if left > 0 else null, left)
	else:
		var container: Inventory = _container(ref)
		var rest: int = stack.count - amount
		container.set_stack(ref.index, ItemStack.new(stack.item, rest) if rest > 0 else null)
	if held == null:
		_origin = ref
		_set_held(ItemStack.new(stack.item, amount))
	else:
		held.count += amount
		_set_held(held)
	return true


## Puts [param stack] into [param ref]; returns what's left in the hand (null: none).
func _put(ref: Dictionary, stack: ItemStack) -> ItemStack:
	if ref.kind == ItemSlot.Kind.QUICK:
		if not PlayerInventory.fits_belt(stack.item) or (stack.count != 1 and not stack.item.is_consumable()):
			return stack
		var was: ItemDefinition = inventory.get_quick(ref.index)
		var was_count: int = inventory.get_quick_count(ref.index)
		if was == stack.item and stack.item.is_consumable():
			# The same food: merged, up to a full stack.
			var moved: int = mini(stack.count, maxi(stack.item.max_stack, 1) - was_count)
			inventory.set_quick(ref.index, was, was_count + moved)
			return ItemStack.new(stack.item, stack.count - moved) if stack.count > moved else null
		inventory.set_quick(ref.index, stack.item, stack.count)
		return ItemStack.new(was, was_count) if was != null else null
	if ref.kind == ItemSlot.Kind.EQUIPMENT:
		if stack.count != 1 or not inventory.fits(stack.item, ref.slot):
			return stack
		var old: ItemDefinition = inventory.get_worn(ref.slot)
		if not inventory.set_worn(ref.slot, stack.item):
			return stack
		return ItemStack.new(old, 1) if old != null else null
	var container: Inventory = _container(ref)
	if container == null:
		return stack
	var target: ItemStack = container.get_stack(ref.index)
	if target == null:
		container.set_stack(ref.index, stack)
		return null
	if target.item == stack.item:
		var moved: int = mini(stack.count, maxi(target.item.max_stack, 1) - target.count)
		container.set_stack(ref.index, ItemStack.new(target.item, target.count + moved))
		return ItemStack.new(stack.item, stack.count - moved) if stack.count > moved else null
	container.set_stack(ref.index, stack)
	return target


func _left(stack: ItemStack, left: int) -> ItemStack:
	return ItemStack.new(stack.item, left) if left > 0 else null


func _set_held(stack: ItemStack) -> void:
	var was: bool = held != null
	held = stack
	ItemSlot.held_item = held.item if held != null else null
	if is_instance_valid(ItemSlot.drop_target):
		ItemSlot.drop_target.queue_redraw()
	_view.set_stack(held)
	_view.visible = held != null
	if held != null:
		_view.position = get_global_mouse_position() + _grab_offset
	if was != (held != null):
		holding_changed.emit(held != null)
