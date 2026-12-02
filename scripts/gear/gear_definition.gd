class_name GearDefinition
extends Resource
## A wearable item: which slot it fills and the sprites it attaches to the limb rig.

@export var display_name: String = ""
## Equipment slot, e.g. &"head", &"chest", &"waist", &"back". One item per slot.
@export var slot: StringName = &"chest"
@export var pieces: Array[GearPiece] = []
