class_name LootTable
extends Resource
## What something holds when first looted.

enum Mode {
	## min_picks to max_picks different entries, picked at random.
	PICK_SOME,
	## Every entry rolled on its own, with its chance (so it may come up empty).
	EACH_BY_CHANCE,
}

@export var entries: Array[ItemAmount] = []
@export var mode: Mode = Mode.PICK_SOME
## PICK_SOME only.
@export var min_picks: int = 1
@export var max_picks: int = 3
## Slots in the rolled container.
@export var capacity: int = 8


## Each rolled entry gives min_count to count of its item.
func roll(rng: RandomNumberGenerator) -> Inventory:
	var contents := Inventory.new(capacity)
	var pool: Array[ItemAmount] = []
	for entry: ItemAmount in entries:
		if entry != null and entry.item != null:
			pool.append(entry)
	var chosen: Array[ItemAmount] = []
	if mode == Mode.EACH_BY_CHANCE:
		for entry: ItemAmount in pool:
			if rng.randf() < entry.chance:
				chosen.append(entry)
	else:
		var picks: int = mini(rng.randi_range(min_picks, max_picks), pool.size())
		for i: int in picks:
			chosen.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	for entry: ItemAmount in chosen:
		contents.add(entry.item, rng.randi_range(mini(entry.min_count, entry.count), maxi(entry.count, 1)))
	return contents
