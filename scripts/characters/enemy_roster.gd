class_name EnemyRoster
extends Resource
## Every kind of enemy (bandits, ...), each an [NpcDefinition]: names, sizes, outfits,
## health and XP. Spawners take enemies from here; nothing names one in code.

@export var enemies: Array[NpcDefinition] = []
