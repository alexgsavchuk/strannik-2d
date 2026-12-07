class_name InteractionHover
extends Node2D
## The game's mouse cursor and hovering over things in the world. Shows the arrow
## cursor normally, and the hand when the mouse is over something interactable (a node
## in the "interactable" group with an "interact_name" meta, e.g. bushes) that is within
## [member reach] of the player. The hovered thing is highlighted slightly and its name
## shows as a tooltip above it, with a note ("(Empty)", its "interact_note" metadata) and
## what clicking does (its "interact_action" metadata: "Click to search", "Click to forage";
## "Click to loot all" while open; "(Empty)" replaces it once found empty) under it.
##
## The selected thing (whose loot panel is open, [method set_selected]) stays highlighted,
## gets a white outline, and a faint dashed line joins it to its panel.

signal hovered_changed(target: Node2D)
## The hovered thing was clicked (attack) or interact (F) was pressed while hovering it.
## The click is used up, so it doesn't swing a weapon.
signal interacted(target: Node2D)

@export var player: Node2D
@export var arrow_cursor: Texture2D
@export var hand_cursor: Texture2D
## Pointing hand (over items on the HUD) and grabbing hand (while an item is held). They
## are the cursors of the POINTING_HAND and DRAG shapes, which HUD controls ask for.
@export var point_cursor: Texture2D
@export var grab_cursor: Texture2D
## Cursor hotspots (px in the cursor image): the arrow's tip, the hand's fingertips.
@export var arrow_hotspot: Vector2 = Vector2(4, 4)
@export var hand_hotspot: Vector2 = Vector2(16, 3)
@export var point_hotspot: Vector2 = Vector2(14, 2)
@export var grab_hotspot: Vector2 = Vector2(16, 12)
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
## The tooltip's second line (see _note).
@export var note_font_size: int = 15
@export var note_color: Color = Color(0.85, 0.85, 0.85, 0.7)
## What clicking does, for things without "interact_action" metadata (crates say "Click
## to search", bushes "Click to forage"), and for the open thing while it holds something.
@export var default_action: String = "Click to loot"
## Seconds after a swing or hit during which clicks swing instead of looting.
@export var fight_window: float = 1.5
@export var open_action: String = "Click to loot all"
@export_group("Selection")
@export var outline_shader: Shader = preload("res://assets/shaders/selection_outline.gdshader")
@export var outline_color: Color = Color(1.0, 1.0, 1.0, 0.95)
## Outline thickness (world px).
@export var outline_width: float = 3.5
@export var link_color: Color = Color(1.0, 1.0, 1.0, 0.6)
@export var link_width: float = 1.5
@export var link_dash: float = 7.0

var _hovered: Node2D = null
## Kept highlighted while not hovered (e.g. whatever the loot panel shows).
var _selected: Node2D = null
var _lit: Array[Node2D] = []
var _note: Label
var _action: Label
var _hand_shown: bool = false
## The loot panel of the selected thing (the dashed line's other end).
var _selected_panel: Control = null
var _outline: Node2D = null  # under the selected sprite: its outline copies
var _outline_material: ShaderMaterial
var _link: Node2D  # in the tooltip's (screen-space) canvas layer: draws the dashed line


func _ready() -> void:
	_set_cursor(false)
	if point_cursor != null:
		Input.set_custom_mouse_cursor(point_cursor, Input.CURSOR_POINTING_HAND, point_hotspot)
	if grab_cursor != null:
		Input.set_custom_mouse_cursor(grab_cursor, Input.CURSOR_DRAG, grab_hotspot)
	if tooltip != null:
		tooltip.visible = false
		# A smaller, fainter second line under the name: the thing's "interact_note"
		# metadata in parentheses, e.g. "(Empty)".
		_note = Label.new()
		_note.add_theme_font_size_override(&"font_size", note_font_size)
		_note.add_theme_color_override(&"font_color", note_color)
		_note.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, note_color.a))
		_note.add_theme_constant_override(&"outline_size", 5)
		tooltip.add_child(_note)
		# Same styling: what clicking does.
		_action = _note.duplicate() as Label
		tooltip.add_child(_action)
		_link = Node2D.new()
		_link.name = "SelectionLink"
		_link.draw.connect(_draw_link)
		tooltip.add_sibling.call_deferred(_link)
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = outline_shader
	_outline_material.set_shader_parameter(&"outline_color", outline_color)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_DRAG)


func get_hovered() -> Node2D:
	return _hovered


## Keeps [param target] highlighted even when the mouse is elsewhere, outlined, and joined
## by a dashed line to [param panel] (its loot panel) if given. Null: none.
func set_selected(target: Node2D, panel: Control = null) -> void:
	_selected = target
	_selected_panel = panel
	_update_highlights()
	_update_outline()


func _unhandled_input(event: InputEvent) -> void:
	if _hovered == null or ItemSlot.holding:
		return
	# Mid-fight, a click swings the sword rather than looting what it is over (F still loots).
	if event.is_action_pressed(&"attack") and _fighting():
		return
	if event.is_action_pressed(&"attack") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		interacted.emit(_hovered)


func _process(_delta: float) -> void:
	var target: Node2D = null if _mouse_over_gui() else _find_target(get_global_mouse_position())
	if target != _hovered:
		_hovered = target
		_update_highlights()
		_set_cursor(_hovered != null)
		hovered_changed.emit(_hovered)
	_update_tooltip()
	if _outline != null and not is_instance_valid(_selected):
		_update_outline()
	_follow_outline()
	if _link != null:
		_link.queue_redraw()


func _find_target(mouse: Vector2) -> Node2D:
	if player == null:
		return null
	var chest: Vector2 = player.global_position + chest_offset
	var best: Node2D = null
	var best_z: int = -1000000
	for node: Node in get_tree().get_nodes_in_group(&"interactable"):
		var sprite: Sprite2D = node as Sprite2D
		if sprite == null or absf(sprite.global_position.x - chest.x) > reach + 400.0 				or not sprite.is_visible_in_tree():
			continue  # far ones first, cheaply: the endless world has many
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


## Highlights the hovered and the selected thing, and only those. Each is switched on or
## off once ([method _set_highlight] isn't safe to repeat on swaying plants).
func _update_highlights() -> void:
	var wanted: Array[Node2D] = []
	for item: Variant in [_hovered, _selected]:  # untyped: either may have been freed
		if is_instance_valid(item) and not wanted.has(item):
			wanted.append(item)
	for item: Node2D in _lit.duplicate():
		if not is_instance_valid(item):
			_lit.erase(item)
		elif not wanted.has(item):
			_set_highlight(item, false)
			_lit.erase(item)
	for item: Node2D in wanted:
		if not _lit.has(item):
			_set_highlight(item, true)
			_lit.append(item)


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
	# The hovered thing's tooltip; with nothing hovered, the selected (open) thing's stays.
	var shown: Node2D = _hovered
	if shown == null and is_instance_valid(_selected):
		shown = _selected
	if shown == null:
		tooltip.visible = false
		return
	var sprite: Sprite2D = shown as Sprite2D
	var rect: Rect2 = sprite.get_rect()
	var top: Vector2 = sprite.to_global(Vector2(rect.get_center().x, rect.position.y))
	var screen: Vector2 = get_viewport().get_canvas_transform() * top
	tooltip.text = str(shown.get_meta(&"interact_name", ""))
	tooltip.reset_size()
	var note: String = str(shown.get_meta(&"interact_note", ""))
	# "(Empty)" replaces the action once found empty; the open thing offers to loot all.
	var action: String = ""
	if note.is_empty():
		action = open_action if shown == _selected else str(shown.get_meta(&"interact_action", default_action))
	var below: float = tooltip.size.y - 6.0  # where the next line goes
	var extra: float = 0.0
	for line: Array in [[_note, "(%s)" % note if not note.is_empty() else ""], [_action, action]]:
		var label: Label = line[0]
		label.visible = not (line[1] as String).is_empty()
		if not label.visible:
			continue
		label.text = line[1]
		label.reset_size()
		label.position = Vector2((tooltip.size.x - label.size.x) * 0.5, below).round()
		below += label.size.y - 6.0
		extra += label.size.y - 6.0
	tooltip.position = (screen - Vector2(tooltip.size.x * 0.5, tooltip.size.y + extra + tooltip_gap)).round()
	tooltip.visible = true


func _mouse_over_gui() -> bool:
	var viewport: Viewport = get_viewport()
	return viewport.has_method(&"gui_get_hovered_control") and viewport.call(&"gui_get_hovered_control") != null


func _set_cursor(hand: bool) -> void:
	_hand_shown = hand
	var texture: Texture2D = hand_cursor if hand else arrow_cursor
	if texture != null:
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hand_hotspot if hand else arrow_hotspot)


## Builds (or removes) the outline under the selected sprite: silhouettes of it nudged
## outline_width px in eight directions, drawn behind it.
func _update_outline() -> void:
	if _outline != null and is_instance_valid(_outline):
		_outline.queue_free()
	_outline = null
	var sprite: Sprite2D = _selected as Sprite2D if is_instance_valid(_selected) else null
	if sprite == null or outline_shader == null:
		return
	var material := _outline_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"sway", sprite.get_meta(&"sway_phase_in_red", false))
	_outline = Node2D.new()
	_outline.name = "SelectionOutline"
	_outline.show_behind_parent = true
	for i: int in 8:
		var copy := Sprite2D.new()
		copy.texture = sprite.texture
		copy.centered = sprite.centered
		copy.offset = sprite.offset
		copy.flip_h = sprite.flip_h
		copy.flip_v = sprite.flip_v
		copy.region_enabled = sprite.region_enabled
		copy.region_rect = sprite.region_rect
		copy.region_filter_clip_enabled = sprite.region_filter_clip_enabled
		copy.hframes = sprite.hframes
		copy.vframes = sprite.vframes
		copy.frame = sprite.frame
		copy.material = material
		copy.set_meta(&"direction", Vector2.from_angle(TAU * float(i) / 8.0))
		_outline.add_child(copy)
	sprite.add_child(_outline)
	_follow_outline()


## Keeps the outline matching its sprite: the same sway (wind, phase), and a constant
## thickness in world px whatever the sprite's scale.
func _follow_outline() -> void:
	if _outline == null or not is_instance_valid(_outline):
		return
	var sprite: Sprite2D = _outline.get_parent() as Sprite2D
	var scale: Vector2 = sprite.global_scale.abs()
	var source: ShaderMaterial = sprite.material as ShaderMaterial
	for copy: Sprite2D in _outline.get_children():
		var direction: Vector2 = copy.get_meta(&"direction")
		copy.position = direction * outline_width / Vector2(maxf(scale.x, 0.01), maxf(scale.y, 0.01))
		copy.self_modulate = sprite.self_modulate
	if source != null and source.shader != null:
		var material: ShaderMaterial = (_outline.get_child(0) as Sprite2D).material
		for parameter: StringName in [&"wind_force", &"wind_phase", &"lean_degrees", &"rock_degrees", &"sway_rate"]:
			var value: Variant = source.get_shader_parameter(parameter)
			if value != null:
				material.set_shader_parameter(parameter, value)


## The dashed line from the selected thing to its panel (screen space).
func _draw_link() -> void:
	if not is_instance_valid(_selected) or _selected_panel == null or not _selected_panel.is_visible_in_tree():
		return
	var sprite: Sprite2D = _selected as Sprite2D
	if sprite == null:
		return
	var to_screen: Transform2D = get_viewport().get_canvas_transform() * sprite.get_global_transform()
	var rect: Rect2 = sprite.get_rect()
	var corners: Array[Vector2] = [to_screen * rect.position, to_screen * Vector2(rect.end.x, rect.position.y),
		to_screen * rect.end, to_screen * Vector2(rect.position.x, rect.end.y)]
	var item_rect := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		item_rect = item_rect.expand(corner)
	var panel_rect: Rect2 = _selected_panel.get_global_rect()
	var from: Vector2 = _nearest_in(item_rect, panel_rect.get_center())
	var to: Vector2 = _nearest_in(panel_rect, item_rect.get_center())
	if from.distance_to(to) > link_dash:
		_link.draw_dashed_line(from, to, link_color, link_width, link_dash)


static func _nearest_in(rect: Rect2, point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))


## Whether the player is in the middle of fighting (PlayerCombat.is_fighting).
func _fighting() -> bool:
	var combat: PlayerCombat = player.get_node_or_null(^"Combat") as PlayerCombat if player != null else null
	return combat != null and combat.is_fighting(fight_window)
