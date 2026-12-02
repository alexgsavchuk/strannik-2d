class_name InteractionHover
extends Node2D
## The game's mouse cursor and hovering over things in the world. Shows the arrow
## cursor normally, and the hand when the mouse is over something interactable (a node
## in the "interactable" group with an "interact_name" meta, e.g. bushes) that is within
## [member reach] of the player. The hovered thing is highlighted slightly and its name
## shows as a tooltip above it.

signal hovered_changed(target: Node2D)

@export var player: Node2D
@export var arrow_cursor: Texture2D
@export var hand_cursor: Texture2D
## Cursor hotspots (px in the cursor image): the arrow's tip, the hand's fingertips.
@export var arrow_hotspot: Vector2 = Vector2(4, 4)
@export var hand_hotspot: Vector2 = Vector2(16, 3)
## Tooltip label (in a HUD CanvasLayer), placed above the hovered thing.
@export var tooltip: Label
## How far (px) from the player's chest an interactable can be hovered.
@export var reach: float = 280.0
## Player chest offset from its origin (its feet).
@export var chest_offset: Vector2 = Vector2(0.0, -80.0)
## Brightening of the hovered thing (multiplies its modulate).
@export var highlight: Color = Color(1.22, 1.22, 1.14)
## Gap (screen px) between the tooltip and the top of the hovered thing.
@export var tooltip_gap: float = 6.0

var _hovered: Node2D = null
var _hand_shown: bool = false


func _ready() -> void:
	_set_cursor(false)
	if tooltip != null:
		tooltip.visible = false


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)


func get_hovered() -> Node2D:
	return _hovered


func _process(_delta: float) -> void:
	var target: Node2D = null if _mouse_over_gui() else _find_target(get_global_mouse_position())
	if target != _hovered:
		if is_instance_valid(_hovered):
			_set_highlight(_hovered, false)
		_hovered = target
		if _hovered != null:
			_set_highlight(_hovered, true)
		_set_cursor(_hovered != null)
		hovered_changed.emit(_hovered)
	_update_tooltip()


func _find_target(mouse: Vector2) -> Node2D:
	if player == null:
		return null
	var chest: Vector2 = player.global_position + chest_offset
	var best: Node2D = null
	var best_z: int = -1000000
	for node: Node in get_tree().get_nodes_in_group(&"interactable"):
		var sprite: Sprite2D = node as Sprite2D
		if sprite == null or not sprite.is_visible_in_tree():
			continue
		var rect: Rect2 = sprite.get_rect()
		var local: Vector2 = sprite.to_local(mouse)
		if not rect.has_point(local) or not sprite.is_pixel_opaque(local):
			continue
		var center: Vector2 = sprite.to_global(rect.get_center())
		if center.distance_to(chest) > reach:
			continue
		var z: int = _draw_z(sprite)
		if z > best_z:
			best = sprite
			best_z = z
	return best


## Brightens [param item] by [member highlight], or undoes it. Swaying plants keep their
## sway phase in self_modulate's red channel, which modulate also scales, so that channel
## is divided back to keep the sway steady.
func _set_highlight(item: CanvasItem, on: bool) -> void:
	item.modulate = highlight if on else Color.WHITE
	if item.get_meta(&"sway_phase_in_red", false):
		if on:
			item.set_meta(&"phase_red", item.self_modulate.r)
			item.self_modulate.r = item.self_modulate.r / maxf(highlight.r, 0.001)
		elif item.has_meta(&"phase_red"):
			item.self_modulate.r = float(item.get_meta(&"phase_red"))


func _draw_z(item: CanvasItem) -> int:
	var z: int = 0
	var node: Node = item
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative:
			break
		node = node.get_parent()
	return z


func _update_tooltip() -> void:
	if tooltip == null:
		return
	if _hovered == null:
		tooltip.visible = false
		return
	var sprite: Sprite2D = _hovered as Sprite2D
	var rect: Rect2 = sprite.get_rect()
	var top: Vector2 = sprite.to_global(Vector2(rect.get_center().x, rect.position.y))
	var screen: Vector2 = get_viewport().get_canvas_transform() * top
	tooltip.text = str(_hovered.get_meta(&"interact_name", ""))
	tooltip.reset_size()
	tooltip.position = (screen - Vector2(tooltip.size.x * 0.5, tooltip.size.y + tooltip_gap)).round()
	tooltip.visible = true


func _mouse_over_gui() -> bool:
	var viewport: Viewport = get_viewport()
	return viewport.has_method(&"gui_get_hovered_control") and viewport.call(&"gui_get_hovered_control") != null


func _set_cursor(hand: bool) -> void:
	_hand_shown = hand
	var texture: Texture2D = hand_cursor if hand else arrow_cursor
	if texture != null:
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hand_hotspot if hand else arrow_hotspot)
