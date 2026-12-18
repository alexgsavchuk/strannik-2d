class_name QuickBar
extends HudPanel
## The quick belt at the bottom middle of the screen: ten slots, numbered 1–9 and 0 on the
## painted panel, showing the player's quick belt items ([PlayerInventory] get_quick). An
## item in hand gets a warm frame. Items are moved with the mouse like any slot's (see
## [ItemHand]); the number keys draw and stow them. Always shown, like the character frame.
## A gun's slot shows, small in its bottom-right corner, the rounds of its ammo he has
## ([method PlayerInventory.count_ammo]; red at 0).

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
	inventory.backpack_changed.connect(_refresh_ammo)  # ammo looted, shot, moved
	if combat != null:
		combat.item_swapped.connect(func(_item: HandItem, _drawn: bool) -> void: refresh())
		combat.hands_released.connect(refresh)
		combat.shot_fired.connect(func(_gun: Gun, _m: Vector2, _e: Vector2, _n: Vector2, _s: Node2D) -> void:
			_refresh_ammo())
	refresh()


func refresh() -> void:
	if _inventory == null:
		return
	for slot: ItemSlot in _slots:
		var item: ItemDefinition = _inventory.get_quick(slot.index)
		slot.set_stack(ItemStack.new(item, _inventory.get_quick_count(slot.index)) if item != null else null)
		slot.active = item != null and _combat != null and item.hand_item != null and _combat.is_held(item.hand_item)
	_refresh_ammo()


## Each gun's ammo left, in its slot's corner.
func _refresh_ammo() -> void:
	if _inventory == null:
		return
	for slot: ItemSlot in _slots:
		var item: ItemDefinition = _inventory.get_quick(slot.index)
		var gun: Gun = item.hand_item as Gun if item != null else null
		if gun == null:
			slot.set_note("")
			continue
		var rounds: int = _inventory.count_ammo(gun.ammo_subtype)
		slot.set_note(str(rounds), Color(0.92, 0.89, 0.82) if rounds > 0 else Color(0.95, 0.35, 0.3))

