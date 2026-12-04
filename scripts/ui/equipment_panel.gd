class_name EquipmentPanel
extends HudPanel
## The worn items, each over its painted slot.

## A slot was made (the HUD wires its mouse events).
signal slot_added(slot: ItemSlot)

## Top-left corner (texture px) of each equipment slot's 40 × 40 square.
@export var slot_positions: Dictionary = {
	&"face": Vector2(16, 56), &"head": Vector2(68, 56), &"neck": Vector2(120, 56),
	&"back": Vector2(16, 119), &"chest": Vector2(68, 119), &"shoulders": Vector2(120, 119),
	&"trinket": Vector2(16, 161), &"waist": Vector2(68, 161), &"hands": Vector2(120, 161),
	&"ring_1": Vector2(16, 224), &"legs": Vector2(68, 224), &"ring_2": Vector2(120, 224),
	&"feet": Vector2(68, 266),
}

var _slots: Dictionary = {}  # slot name -> ItemSlot


func _build() -> void:
	for slot_name: StringName in slot_positions:
		var slot := ItemSlot.new()
		slot.setup(self, ItemSlot.Kind.EQUIPMENT)
		slot.equip_slot = slot_name
		slot.position = px(slot_positions[slot_name])
		add_child(slot)
		slot_added.emit(slot)
		_slots[slot_name] = slot


func show_worn(inventory: PlayerInventory) -> void:
	for slot_name: StringName in _slots:
		var item: ItemDefinition = inventory.get_worn(slot_name)
		(_slots[slot_name] as ItemSlot).set_stack(ItemStack.new(item, 1) if item != null else null)
