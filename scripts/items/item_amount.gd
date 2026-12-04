class_name ItemAmount
extends Resource
## An item and how many: for starting inventories and loot tables.

@export var item: ItemDefinition
## How many (in a loot table: the most rolled).
@export var count: int = 1
## Loot tables: the fewest rolled.
@export var min_count: int = 1
## Loot tables rolling each entry on its own (LootTable.Mode.EACH_BY_CHANCE): the chance
## (0–1) that this entry is in the loot.
@export_range(0.0, 1.0) var chance: float = 1.0
