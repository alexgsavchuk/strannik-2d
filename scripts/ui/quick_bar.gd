class_name QuickBar
extends HudPanel
## The quick belt at the bottom middle of the screen: ten slots, numbered 1–9 and 0 on the
## painted panel, showing the player's quick belt items ([PlayerInventory] get_quick). An
## item in hand gets a warm frame. Items are moved with the mouse like any slot's (see
## [ItemHand]); the number keys draw and stow them. Always shown, like the character frame.

## A slot was made (the HUD wires its hovering for the tooltip).
signal slot_added(slot: ItemSlot)

## Top-left corner (texture px) of each slot's 40 × 40 square, slot 1 first.
@export var slot_positions: Array[Vector2] = [Vector2(4, 20), Vector2(46, 20), Vector2(88, 20),
	Vector2(130, 20), Vector2(172, 20), Vector2(214, 20), Vector2(256, 20), Vector2(298, 20),
	Vector2(340, 20), Vector2(382, 20)]

var _slots: Array[ItemSlot] = []
var _inventory: PlayerInventory
var _combat: PlayerCombat


func _build() -> void:
	for i: int in slot_positions.size():
		var slot := ItemSlot.new()
		slot.setup(self, ItemSlot.Kind.QUICK)
		slot.index = i
		slot.position = px(slot_positions[i])
		add_child(slot)
		slot_added.emit(slot)
		_slots.append(slot)


## Shows [param inventory]'s quick belt, lit by what [param combat] holds.
func bind(inventory: PlayerInventory, combat: PlayerCombat) -> void:
	_inventory = inventory
	_combat = combat
	inventory.quick_belt_changed.connect(refresh)
	if combat != null:
		combat.item_swapped.connect(func(_item: HandItem, _drawn: bool) -> void: refresh())
		combat.hands_released.connect(refresh)
	refresh()


func refresh() -> void:
	if _inventory == null:
		return
	for slot: ItemSlot in _slots:
		var item: ItemDefinition = _inventory.get_quick(slot.index)
		slot.set_stack(ItemStack.new(item, _inventory.get_quick_count(slot.index)) if item != null else null)
		slot.active = item != null and _combat != null and item.hand_item != null and _combat.is_held(item.hand_item)

