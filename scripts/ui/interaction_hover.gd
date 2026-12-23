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
## gets a white outline, and a faint dashed line joins it to its panel. On opening, the
## line draws out from the thing to where the panel is ([member link_grow_time]), then the
## panel grows and fades in from the line's end ([member panel_grow_time]). Closing plays
## it backwards: the panel shrinks into the line's end, then the line draws back in (the
## panel, a [HudPanel], stays on screen for that: its close_delay).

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
@export var reach: float = 190.0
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
## Seconds after landing a hit during which clicks swing instead of looting (and always
## while a swing is under way).
@export var fight_window: float = 0.6
@export var open_action: String = "Click to loot all"
@export_group("Selection")
@export var outline_shader: Shader = preload("res://assets/shaders/selection_outline.gdshader")
@export var outline_color: Color = Color(1.0, 1.0, 1.0, 0.95)
## Outline thickness (world px).
@export var outline_width: float = 3.5
@export var link_color: Color = Color(1.0, 1.0, 1.0, 0.6)
@export var link_width: float = 1.5
@export var link_dash: float = 7.0
## Opening: seconds for the line to draw out to the panel, then for the panel to appear
## from its end (fading in, growing from panel_start_scale).
@export var link_grow_time: float = 0.2
@export var panel_grow_time: float = 0.2
@export_range(0.0, 1.0) var panel_start_scale: float = 0.7

var _arrow_image: Texture2D = null  # what the ARROW shape shows now (the arrow or the hand)
var _hovered: Node2D = null
## Kept highlighted while not hovered (e.g. whatever the loot panel shows).
var _selected: Node2D = null
var _lit: Array[Node2D] = []
var _note: Label
var _action: Label
var _hand_shown: bool = false
## The loot panel of the selected thing (the dashed line's other end).
var _selected_panel: Control = null
var _outline: Node2D = null  # beside the selected sprite, drawn just before it: its outline copies
var _outline_sprite: Sprite2D = null
var _outline_material: ShaderMaterial
var _link: Node2D  # in the tooltip's (screen-space) canvas layer: draws the dashed line
## How far (s) into the opening the line and panel are: counts up while opening, down
## while closing (_leaving). INF: fully open, nothing animating.
var _reveal: float = INF
var _leaving: bool = false
## What the line joins (the selection, or what was selected while it closes), and the
## panel's last rect on screen (kept for the line once the panel is hidden).
var _link_target: Node2D = null
var _link_panel: Control = null
var _link_panel_rect: Rect2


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
## Clearing it while the panel is still on screen (closing) plays the opening backwards.
func set_selected(target: Node2D, panel: Control = null) -> void:
	var was_target: Node2D = _selected if is_instance_valid(_selected) else null
	var was_panel: Control = _selected_panel if is_instance_valid(_selected_panel) else null
	var total: float = link_grow_time + panel_grow_time
	var opening: bool = target != null and panel != null and (target != was_target or panel != was_panel)
	var leaving: bool = target == null and was_target != null and was_panel != null and was_panel.is_visible_in_tree()
	if target == null and was_target == null:
		pass  # already clear (a closing may be playing: leave it be)
	elif opening:
		if _leaving and _link_panel == panel and target == _link_target:
			_reveal = minf(_reveal, total)  # reopened while closing: turns back from where it is
		else:
			if is_instance_valid(_link_panel) and _link_panel != panel:
				_show_panel(_link_panel, 1.0)
			_reveal = 0.0
			_show_panel(panel, 0.0)
		_leaving = false
		_link_target = target
		_link_panel = panel
		if panel is HudPanel:
			(panel as HudPanel).close_delay = panel_grow_time
	elif leaving:
		_leaving = true
		_reveal = minf(_reveal, total)
		_link_target = was_target
		_link_panel = was_panel
	else:
		if is_instance_valid(was_panel) and was_panel != panel:
			_show_panel(was_panel, 1.0)
		_leaving = false
		_reveal = INF
		_link_target = target
		_link_panel = panel
	_selected = target
	_selected_panel = panel
	_update_highlights()
	_update_outline()


func _unhandled_input(event: InputEvent) -> void:
	if _hovered == null or ItemSlot.holding:
		return
	# Mid-fight, a click swings the sword rather than looting what it is over (F still loots).
	if event.is_action_pressed(&"attack") and (_fighting() or _aiming()):
		return
	if event.is_action_pressed(&"attack") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		interacted.emit(_hovered)


func _process(delta: float) -> void:
	_update_reveal(delta)
	# Aiming a gun: clicks fire, so nothing under the cursor is picked out (or looted).
	var target: Node2D = null if _mouse_over_gui() or _aiming() else _find_target(get_global_mouse_position())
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
## Its children that sway with it (a bush's berries) inherit the modulate, so get the same.
func _set_highlight(item: CanvasItem, on: bool) -> void:
	item.modulate = highlight if on else Color.WHITE
	var swaying: Array[CanvasItem] = [item]
	for child: Node in item.get_children():
		if child is CanvasItem and child.get_meta(&"sway_phase_in_red", false):
			swaying.append(child)
	for part: CanvasItem in swaying:
		if not part.get_meta(&"sway_phase_in_red", false):
			continue
		if on:
			if not part.has_meta(&"phase_red"):
				part.set_meta(&"phase_red", part.self_modulate.r)
			part.self_modulate.r = float(part.get_meta(&"phase_red")) / maxf(highlight.r, 0.001)
		elif part.has_meta(&"phase_red"):
			part.self_modulate.r = float(part.get_meta(&"phase_red"))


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
	if texture != null and texture != _arrow_image:  # (rebuilt only when it changes)
		_arrow_image = texture
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hand_hotspot if hand else arrow_hotspot)


## Builds (or removes) the outline of the selected sprite: silhouettes of it nudged
## outline_width px in eight directions, drawn behind it. A sibling placed just before the
## sprite, not its child: a sprite with blood stains clips its children to itself
## (BloodEffects), which turned the outline into a white fill over the whole sprite.
func _update_outline() -> void:
	if _outline != null and is_instance_valid(_outline):
		_outline.queue_free()
	_outline = null
	_outline_sprite = null
	var sprite: Sprite2D = _selected as Sprite2D if is_instance_valid(_selected) else null
	if sprite == null or outline_shader == null or sprite.get_parent() == null:
		return
	var material := _outline_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"sway", sprite.get_meta(&"sway_phase_in_red", false))
	_outline = Node2D.new()
	_outline.name = "SelectionOutline"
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
	_outline_sprite = sprite
	var parent: Node = sprite.get_parent()
	parent.add_child(_outline)
	parent.move_child(_outline, sprite.get_index())
	_follow_outline()


## Keeps the outline matching its sprite: the same sway (wind, phase), and a constant
## thickness in world px whatever the sprite's scale.
func _follow_outline() -> void:
	if _outline == null or not is_instance_valid(_outline):
		return
	var sprite: Sprite2D = _outline_sprite
	if not is_instance_valid(sprite):
		_outline.queue_free()
		_outline = null
		return
	# Where the sprite is (its own transform and draw order), so the copies sit as before.
	_outline.transform = sprite.transform
	_outline.z_index = sprite.z_index
	_outline.z_as_relative = sprite.z_as_relative
	_outline.visible = sprite.visible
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
	if not is_instance_valid(_link_target) or not is_instance_valid(_link_panel):
		return
	if _link_panel.is_visible_in_tree():
		_link_panel_rect = _panel_rect(_link_panel)
	elif not _leaving:
		return
	var sprite: Sprite2D = _link_target as Sprite2D
	if sprite == null:
		return
	var to_screen: Transform2D = get_viewport().get_canvas_transform() * sprite.get_global_transform()
	var rect: Rect2 = sprite.get_rect()
	var corners: Array[Vector2] = [to_screen * rect.position, to_screen * Vector2(rect.end.x, rect.position.y),
		to_screen * rect.end, to_screen * Vector2(rect.position.x, rect.end.y)]
	var item_rect := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		item_rect = item_rect.expand(corner)
	var panel_rect: Rect2 = _link_panel_rect
	var from: Vector2 = _nearest_in(item_rect, panel_rect.get_center())
	var to: Vector2 = _nearest_in(panel_rect, item_rect.get_center())
	if _reveal != INF:
		# The panel grows from (and shrinks into) where the line meets it.
		_link_panel.pivot_offset = to - panel_rect.position
	if from.distance_to(to) > link_dash:
		_link.draw_dashed_line(from, from.lerp(to, _link_share()), link_color, link_width, link_dash)


## Advances the opening (the line, then the panel) or the closing (the reverse).
func _update_reveal(delta: float) -> void:
	if _reveal == INF:
		return
	if not is_instance_valid(_link_panel):
		_reveal = INF
		_leaving = false
		return
	if _leaving:
		_reveal -= delta
		if _reveal <= 0.0:
			_reveal = INF
			_leaving = false
			if not _link_panel.visible:
				_show_panel(_link_panel, 1.0)  # ready for next time (hidden by now)
			_link_target = null
			_link_panel = null
			return
	else:
		_reveal += delta
	var done: bool = not _leaving and _reveal >= link_grow_time + panel_grow_time
	var share: float = 1.0 if done else clampf((_reveal - link_grow_time) / maxf(panel_grow_time, 0.001), 0.0, 1.0)
	_show_panel(_link_panel, share)
	if done:
		_reveal = INF


## How much of the line is drawn (0-1), easing out as it reaches the panel (and, closing,
## easing in as it leaves it).
func _link_share() -> float:
	if _reveal == INF:
		return 1.0
	var t: float = clampf(_reveal / maxf(link_grow_time, 0.001), 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


## Shows [param panel] [param share] (0-1) of the way in: faded and shrunk toward its pivot.
func _show_panel(panel: Control, share: float) -> void:
	if not is_instance_valid(panel):
		return
	var eased: float = 1.0 - pow(1.0 - share, 3.0)
	panel.modulate.a = eased
	panel.scale = Vector2.ONE * lerpf(panel_start_scale, 1.0, eased)
	if share >= 1.0:
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0


## The panel's rect on screen at full size (its scale ignored, as it grows in).
static func _panel_rect(panel: Control) -> Rect2:
	var parent: CanvasItem = panel.get_parent() as CanvasItem
	var parent_xform: Transform2D = parent.get_global_transform() if parent != null else Transform2D.IDENTITY
	return parent_xform * Rect2(panel.position, panel.size)


static func _nearest_in(rect: Rect2, point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))


## Whether the player is aiming a gun (PlayerCombat.is_aiming).
func _aiming() -> bool:
	var combat: PlayerCombat = player.get_node_or_null(^"Combat") as PlayerCombat if player != null else null
	return combat != null and combat.is_aiming()


## Whether the player is in the middle of fighting (PlayerCombat.is_fighting).
func _fighting() -> bool:
	var combat: PlayerCombat = player.get_node_or_null(^"Combat") as PlayerCombat if player != null else null
	return combat != null and combat.is_fighting(fight_window)
