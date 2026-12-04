class_name ItemStack
extends RefCounted
## Some of one item in one slot.

var item: ItemDefinition
var count: int = 1


func _init(p_item: ItemDefinition = null, p_count: int = 1) -> void:
	item = p_item
	count = p_count
