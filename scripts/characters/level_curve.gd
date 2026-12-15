class_name LevelCurve
extends Resource
## How much XP each level takes (placeholder until balancing): level 1 needs
## first_level_xp, and each level after needs growth times the one before.

@export var first_level_xp: int = 100
@export var growth: float = 1.5


## XP needed to go from [param level] to the next.
func xp_for(level: int) -> int:
	return roundi(first_level_xp * pow(growth, maxi(level - 1, 0)))
