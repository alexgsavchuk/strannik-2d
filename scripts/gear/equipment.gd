class_name Equipment
extends Node
## Puts gear on a limb rig: each [GearPiece] becomes a sprite on its bone. Lives as a child
## of the rig. Body sprites are only hidden or swapped, never removed, so unequipping
## (or gear knocked off later) reveals them again.

signal equipment_changed(slot: StringName)

## Far-side tint, matching the far limbs of the rig.
const FAR_TINT := Color(0.74, 0.74, 0.78)

## Worn when the character spawns.
@export var starting_gear: Array[GearDefinition] = []

var _worn: Dictionary = {}  # slot -> GearDefinition
var _sprites: Dictionary = {}  # slot -> Array[Sprite2D]
var _body_textures: Dictionary = {}  # body Sprite2D -> its own texture

@onready var _rig: Node2D = get_parent()


func _ready() -> void:
	for item: GearDefinition in starting_gear:
		if item != null:
			equip(item)


## Wears [param item], replacing whatever is in its slot.
func equip(item: GearDefinition) -> void:
	unequip(item.slot)
	var sprites: Array[Sprite2D] = []
	for piece: GearPiece in item.pieces:
		var bone: Bone2D = _rig.find_child(String(piece.bone)) as Bone2D
		if bone == null:
			push_warning("%s: no bone named %s" % [item.display_name, piece.bone])
			continue
		var sprite := Sprite2D.new()
		sprite.name = "Gear_%s_%s" % [item.slot, piece.bone]
		sprite.texture = piece.texture
		sprite.position = piece.position
		sprite.rotation_degrees = piece.rotation_degrees
		sprite.z_index = piece.z_index
		if piece.far_side:
			sprite.self_modulate = FAR_TINT
		bone.add_child(sprite)
		sprites.append(sprite)
	_worn[item.slot] = item
	_sprites[item.slot] = sprites
	_refresh_body()
	equipment_changed.emit(item.slot)


func unequip(slot: StringName) -> void:
	if not _worn.has(slot):
		return
	for sprite: Sprite2D in _sprites[slot]:
		sprite.queue_free()
	_worn.erase(slot)
	_sprites.erase(slot)
	_refresh_body()
	equipment_changed.emit(slot)


func get_item(slot: StringName) -> GearDefinition:
	return _worn.get(slot)


## Applies the strongest hide mode per bone across everything worn.
func _refresh_body() -> void:
	var strongest: Dictionary = {}  # bone -> GearPiece
	for item: GearDefinition in _worn.values():
		for piece: GearPiece in item.pieces:
			var current: GearPiece = strongest.get(piece.bone)
			if current == null or piece.hide_mode > current.hide_mode:
				strongest[piece.bone] = piece
	for bone_name: StringName in HumanoidRig.BONES:
		var body: Sprite2D = _body_sprite(bone_name)
		if body == null:
			continue
		if not _body_textures.has(body):
			_body_textures[body] = body.texture
		var piece: GearPiece = strongest.get(bone_name)
		var mode: GearPiece.HideMode = piece.hide_mode if piece != null else GearPiece.HideMode.NONE
		body.visible = mode != GearPiece.HideMode.FULL
		body.texture = piece.body_replacement \
			if mode == GearPiece.HideMode.PARTIAL and piece.body_replacement != null \
			else _body_textures[body]


## The rig's own sprite on a bone (the pelvis sprite sits on Hip).
func _body_sprite(bone_name: StringName) -> Sprite2D:
	var sprite_name: String = "PelvisSprite" if bone_name == &"Hip" else String(bone_name) + "Sprite"
	var bone: Node = _rig.find_child(String(bone_name))
	return bone.get_node_or_null(sprite_name) as Sprite2D if bone != null else null
