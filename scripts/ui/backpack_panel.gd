class_name BackpackPanel
extends HudPanel
## The backpack: its items on the painted slot grid, titled with the worn bag's name, and
## the gold count beside the coins in its bottom band.

## A slot was made (the HUD wires its mouse events).
signal slot_added(slot: ItemSlot)

## Left edge and vertical center (texture px) of the gold count.
@export var gold_position: Vector2 = Vector2(38.0, 347.0)
@export var gold_font_size: int = 13
## The painted grid (texture px): first slot's top-left, distance between slots, size.
@export var grid_origin: Vector2 = Vector2(4.0, 36.0)
@export var grid_step: Vector2 = Vector2(42.0, 42.0)
@export var grid_columns: int = 4
@export var grid_rows: int = 7

var _gold: Label
var _slots: Array[ItemSlot] = []


func _build() -> void:
	_gold = make_label("0", gold_font_size)
	_gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold.size = px(Vector2(100.0, 20.0))
	_gold.position = px(gold_position - Vector2(0.0, 10.0))
	add_child(_gold)
	for i: int in grid_columns * grid_rows:
		var slot := ItemSlot.new()
		slot.setup(self, ItemSlot.Kind.BACKPACK)
		slot.index = i
		slot.position = px(grid_origin + grid_step * Vector2(i % grid_columns, i / grid_columns))
		add_child(slot)
		slot_added.emit(slot)
		_slots.append(slot)


func set_gold(amount: int) -> void:
	_gold.text = str(amount)



## Shows [param inventory]'s backpack; slots past its size stay empty.
func show_backpack(inventory: PlayerInventory) -> void:
	var bag: ItemDefinition = inventory.get_bag()
	set_title(bag.display_name if bag != null else "Backpack")
	for slot: ItemSlot in _slots:
		slot.set_stack(inventory.backpack.get_stack(slot.index))
