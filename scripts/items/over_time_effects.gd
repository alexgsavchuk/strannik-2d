class_name OverTimeEffects
extends RefCounted
## The over-time effects of consumables the player has used: for now, food's heal over
## time ([member ItemDefinition.heal_per_second] for [member ItemDefinition.heal_duration]).
## Only one food at a time: eating any food (the same or another) replaces the one that
## is active, starting its time over. The level steps it and heals by what [method step] returns; the HUD shows
## [member effects] by the level bar.


## One item's effect: its time left (s), and the health owed so far (healed in whole HP).
class Effect:
	var item: ItemDefinition
	var left: float = 0.0
	var owed: float = 0.0


var effects: Array[Effect] = []


## [param item] was used: its effect replaces the active food's. Nothing if it has none.
func add(item: ItemDefinition) -> void:
	if item == null or not item.heals_over_time():
		return
	effects.clear()
	var effect := Effect.new()
	effect.item = item
	effect.left = item.heal_duration
	effects.append(effect)


## Moves on [param delta] s; returns the whole health due now. While not [param hurt]
## (full health) the time still runs but nothing is owed.
func step(delta: float, hurt: bool) -> float:
	var due: float = 0.0
	for i: int in range(effects.size() - 1, -1, -1):
		var effect: Effect = effects[i]
		var dt: float = minf(delta, effect.left)
		effect.left -= delta
		if hurt:
			effect.owed += effect.item.heal_per_second * dt
			var whole: float = floorf(effect.owed)
			effect.owed -= whole
			due += whole
		else:
			effect.owed = 0.0
		if effect.left <= 0.0:
			effects.remove_at(i)
	return due


func clear() -> void:
	effects.clear()
