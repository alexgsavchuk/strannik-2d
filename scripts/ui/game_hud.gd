class_name GameHud
extends CanvasLayer
## The game's HUD windows: the character frame (always shown, with the health and XP bars),
## the quick bar and the minimap (always shown), equipment (toggle_equipment),
## backpack (toggle_backpack) and loot (opened by looting something). Every child
## [HudPanel] is managed here:
## - Its toggle action opens and closes it. toggle_panels (Esc) closes every open closable
##   one, or, with none open, brings back the optional ones (those with a toggle action:
##   equipment, backpack) that it last closed (both, the first time).
## - It can be dragged, but never off screen and never over another open panel: it goes
##   to the free spot nearest to where it's dragged (or, on opening, to where it was).
## It shows a [PlayerInventory] (see [method bind]), lets items be moved between slots
## with the mouse (an [ItemHand]), and shows an item's tooltip while its slot is hovered.
## Taking loot into the backpack (or straight onto the body) and equipping an item play
## [member item_move_sound]; moves within the backpack and unequipping don't.

## Screen px per texture px for all panels.
@export var ui_scale: float = 1.2
## Gap (screen px) kept between the panels and the screen's edges.
@export var screen_margin: float = 24.0
@export var item_move_sound: AudioStream
@export var item_move_volume_db: float = -8.0
@export var item_move_pitch: Vector2 = Vector2(0.96, 1.04)

## [param count] of [param item] were taken from [param source]'s loot (by hand or Loot All).
signal loot_taken(item: ItemDefinition, count: int, source: Node2D)

@onready var character_frame: CharacterFrame = $CharacterFrame
@onready var equipment: EquipmentPanel = $Equipment
@onready var backpack: BackpackPanel = $Backpack
@onready var loot: LootPanel = $Loot
@onready var quick_bar: QuickBar = $QuickBar
@onready var minimap: MinimapPanel = $Minimap
@onready var tooltip: ItemTooltip = $Tooltip

var _panels: Array[HudPanel] = []
var _hidden_panels: Array[HudPanel] = []  # the optional panels Esc last closed
## The screen area panels were last laid out in (see _on_screen_resized).
var _last_screen: Rect2 = Rect2()
var _inventory: PlayerInventory
var _hovered_slot: ItemSlot
var _hand: ItemHand
var _slots: Array[ItemSlot] = []
var _item_player: AudioStreamPlayer
## The region's name and area, top middle.
var region_title: RegionTitle
var _hidden_parts: Dictionary = {}  # CanvasItem -> was it visible (set_only_title)
var _effects: Array = []  # the over-time effects shown (set_effects)


func _ready() -> void:
	for child: Node in get_children():
		var panel := child as HudPanel
		if panel == null:
			continue
		_panels.append(panel)
		if panel.has_signal(&"slot_added"):
			panel.connect(&"slot_added", _on_slot_added)
		panel.setup(ui_scale)
		panel.visible = false
		panel.drag_requested.connect(_on_drag_requested)
		panel.close_requested.connect(close_panel)
		panel.background_pressed.connect(func() -> void: _hand.cancel())
	tooltip.setup(ui_scale)
	region_title = RegionTitle.new()
	region_title.name = "RegionTitle"
	add_child(region_title)
	move_child(region_title, 0)
	_hand = ItemHand.new()
	_hand.name = "ItemHand"
	add_child(_hand)
	_hand.setup(backpack)
	_hand.loot_panel = loot
	_hand.slot_at = _slot_at
	_hand.holding_changed.connect(_on_holding_changed)
	_hand.item_moved.connect(_on_item_moved)
	_hand.loot_taken.connect(func(item: ItemDefinition, count: int) -> void:
		loot_taken.emit(item, count, loot.get_source()))
	_item_player = AudioStreamPlayer.new()
	_item_player.name = "ItemSound"
	add_child(_item_player)
	loot.take_all_requested.connect(_take_all_loot)
	get_viewport().size_changed.connect(_on_screen_resized)
	_last_screen = _screen()
	for panel: HudPanel in _panels:
		if panel.start_open:
			open_panel(panel)


func _unhandled_input(event: InputEvent) -> void:
	if _hand.is_holding():
		# Clicking the world or Esc puts the held item back (and doesn't swing or close).
		var button := event as InputEventMouseButton
		if (button != null and button.pressed) or event.is_action_pressed(&"toggle_panels"):
			_hand.cancel()
			get_viewport().set_input_as_handled()
			return
	for panel: HudPanel in _panels:
		if panel.toggle_action != &"" and InputMap.has_action(panel.toggle_action) \
				and event.is_action_pressed(panel.toggle_action):
			toggle_panel(panel)
			get_viewport().set_input_as_handled()
			return
	# Esc closes the open windows, or, with none open, brings the optional ones back.
	if event.is_action_pressed(&"toggle_panels"):
		toggle_optional_panels()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if loot.is_open() and loot.had_items and not _hand.is_holding() and loot.get_contents() != null 			and loot.get_contents().is_empty():
		close_panel(loot)
	# The day/night icon: the time of day, in the item tooltip's style.
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if not _hand.is_holding() and minimap.day_night != null and minimap.is_clock_hovered(mouse):
		var lines: String = minimap.day_night.get_hour_text()
		if minimap.weather != null and minimap.weather.get_stage() != null:
			lines += "
" + minimap.weather.get_stage().display_name
		tooltip.show_text(minimap.day_night.get_period_name(), lines)
		tooltip.place(mouse, get_viewport().get_visible_rect())
		return
	# An effect icon under the level bar: the item, its heal over time and the time left.
	var effect_index: int = character_frame.effect_at(mouse) if not _hand.is_holding() else -1
	if effect_index >= 0 and effect_index < _effects.size():
		var effect: OverTimeEffects.Effect = _effects[effect_index]
		tooltip.show_effect(effect.item, "%s remaining" % ItemDefinition.time_left_text(effect.left))
		tooltip.place(mouse, get_viewport().get_visible_rect())
		return
	var slot: ItemSlot = _hovered_slot if is_instance_valid(_hovered_slot) else null
	if slot == null or slot.stack == null or not slot.is_visible_in_tree() or _hand.is_holding():
		tooltip.hide_item()
		return
	tooltip.show_item(slot.stack.item, slot.stack.count)
	tooltip.place(slot.get_global_mouse_position(), get_viewport().get_visible_rect())


## Hides every part of the HUD but the region title (and its banner), e.g. in Nav, and
## ignores the window keys meanwhile; shown again, each part is as it was.
func set_only_title(on: bool) -> void:
	if on == not _hidden_parts.is_empty():
		return
	if on:
		_hand.cancel()
		for child: Node in get_children():
			var item := child as CanvasItem
			if item != null and item != region_title:
				_hidden_parts[item] = item.visible
				item.visible = false
	else:
		for item: CanvasItem in _hidden_parts:
			if is_instance_valid(item):
				item.visible = _hidden_parts[item]
		_hidden_parts.clear()
	set_process_unhandled_input(not on)


## Shows [param inventory]'s worn items and backpack, and keeps them up to date.
func bind(inventory: PlayerInventory) -> void:
	_inventory = inventory
	_hand.inventory = inventory
	ItemSlot.cooldown_of = inventory.get_cooldown  # the cooldown cover on slots
	inventory.equipment_changed.connect(_refresh_inventory)
	inventory.backpack_changed.connect(_refresh_inventory)
	_refresh_inventory()
	quick_bar.bind(inventory, inventory.combat)


## Shows [param text] large in the middle of the screen, [param subtext] under it.
## [param subtext_color]: its colour, if not the usual (alpha 0: the usual).
func announce(text: String, subtext: String = "", subtext_color: Color = Color(0, 0, 0, 0)) -> void:
	region_title.announce(text, subtext, subtext_color)


## Health bar: [param current] of [param maximum].
func set_health(current: float, maximum: float, instant: bool = false) -> void:
	character_frame.set_health(current, maximum, instant)


## The over-time effects ([OverTimeEffects.Effect]) to show under the level bar.
func set_effects(effects: Array) -> void:
	_effects = effects
	character_frame.set_effects(effects)


## XP bar: [param current] of [param needed] for the next level ([param instant]: no easing).
func set_xp(current: float, needed: float, instant: bool = false) -> void:
	character_frame.set_xp(current, needed, instant)


func _refresh_inventory() -> void:
	equipment.show_worn(_inventory)
	backpack.show_backpack(_inventory)


func _on_slot_added(slot: ItemSlot) -> void:
	# Drop slots that were freed (rows of an emptied loot panel). Checked as untyped
	# values: a freed object can't be passed as an ItemSlot, even to is_instance_valid.
	var kept: Array[ItemSlot] = []
	for s: Variant in _slots:
		if is_instance_valid(s) and not (s as ItemSlot).is_queued_for_deletion():
			kept.append(s)
	_slots = kept
	_slots.append(slot)
	slot.hover_changed.connect(_on_slot_hover_changed)
	slot.pressed.connect(func(s: ItemSlot, event: InputEventMouseButton) -> void:
		if _inventory != null:
			_hand.on_pressed(s, event))


## The visible slot under [param point] (screen px), or null.
func _slot_at(point: Vector2) -> ItemSlot:
	for s: Variant in _slots:  # untyped: some may be freed (see _on_slot_added)
		if not is_instance_valid(s):
			continue
		var slot: ItemSlot = s
		if not slot.is_queued_for_deletion() and slot.is_visible_in_tree() \
				and slot.get_global_rect().has_point(point):
			return slot
	return null


func _on_item_moved(from: int, to: int) -> void:
	# Taking loot, and anything into or out of the equipment or the quick belt.
	var worn: Array[int] = [ItemSlot.Kind.EQUIPMENT, ItemSlot.Kind.QUICK]
	if from == ItemSlot.Kind.LOOT or from in worn or to in worn:
		play_item_sound()


## The item sound (taking loot, equipping; also drawing and stowing hand items).
func play_item_sound() -> void:
	if item_move_sound == null:
		return
	_item_player.stream = item_move_sound
	_item_player.volume_db = item_move_volume_db
	_item_player.pitch_scale = randf_range(item_move_pitch.x, item_move_pitch.y)
	_item_player.play()


## Grabbing hand everywhere while an item is held; pointing hand over items otherwise.
func _on_holding_changed(holding: bool) -> void:
	ItemSlot.holding = holding
	for s: Variant in _slots:  # untyped: some may be freed (see _on_slot_added)
		if is_instance_valid(s):
			(s as ItemSlot).update_cursor()
			(s as ItemSlot).queue_redraw()
	for panel: HudPanel in _panels:
		panel.mouse_default_cursor_shape = Control.CURSOR_DRAG if holding else Control.CURSOR_ARROW
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if holding else Input.CURSOR_ARROW)


func _on_slot_hover_changed(slot: ItemSlot, inside: bool) -> void:
	if inside:
		_hovered_slot = slot
	elif _hovered_slot == slot:
		_hovered_slot = null


func toggle_panel(panel: HudPanel) -> void:
	if panel.is_open():
		close_panel(panel)
	else:
		open_panel(panel)


func open_panel(panel: HudPanel) -> void:
	panel.open()
	_place(panel, panel.position if panel.placed and not panel.fixed else _home(panel))
	panel.placed = true


func close_panel(panel: HudPanel) -> void:
	if panel.closable:
		_hand.cancel()
		panel.close()


## Closes every open closable panel; returns how many.
func close_all() -> int:
	var closed: int = 0
	for panel: HudPanel in _panels:
		if panel.is_open() and panel.closable:
			close_panel(panel)
			closed += 1
	return closed


## Esc: with any closable panel open, closes them all, remembering the optional ones (those
## with a toggle action) that were open; with none open, reopens those (every optional
## panel if none were remembered).
func toggle_optional_panels() -> void:
	var open_now: Array[HudPanel] = []
	for panel: HudPanel in _panels:
		if panel.is_open() and panel.closable and panel.toggle_action != &"":
			open_now.append(panel)
	if close_all() > 0:
		if not open_now.is_empty():
			_hidden_panels = open_now
		return
	var reopen: Array[HudPanel] = _hidden_panels.duplicate()
	if reopen.is_empty():
		for panel: HudPanel in _panels:
			if panel.closable and panel.toggle_action != &"":
				reopen.append(panel)
	for panel: HudPanel in reopen:
		open_panel(panel)


## Opens the loot panel on [param contents] of [param source] (or closes it, if it's
## already showing it).
func toggle_loot(source_name: String, source: Node2D, looter: Node2D, contents: Inventory) -> void:
	if loot.is_open() and loot.get_source() == source:
		close_panel(loot)
		return
	loot.show_source(source_name, source, looter, contents)
	open_panel(loot)


## Loot All (the button, or clicking the open thing again).
func take_all_loot() -> void:
	_take_all_loot()


## Loot All: every stack into the backpack (what doesn't fit stays), then closes.
func _take_all_loot() -> void:
	_hand.cancel()
	var contents: Inventory = loot.get_contents()
	if contents == null or _inventory == null:
		return
	var taken: bool = false
	for i: int in contents.capacity():
		var stack: ItemStack = contents.take(i)
		if stack == null:
			continue
		var left: int = _inventory.pick_up(stack)
		taken = taken or left < stack.count
		if left < stack.count:
			loot_taken.emit(stack.item, stack.count - left, loot.get_source())
		if left > 0:
			contents.set_stack(i, ItemStack.new(stack.item, left))
	if taken:
		play_item_sound()
	close_panel(loot)


func set_gold(amount: int) -> void:
	backpack.set_gold(amount)



func set_level(level: int) -> void:
	character_frame.set_level(level)


func _on_drag_requested(panel: HudPanel, wanted: Vector2) -> void:
	_place(panel, wanted)


## The screen changed size or shape: fixed panels go back to their home spots; every other
## panel (open or not) keeps its distance from the screen edges it is nearest (one moved to
## the right half stays that far from the right edge, one in the bottom half from the
## bottom), then the open ones are kept on screen and apart.
func _on_screen_resized() -> void:
	var before: Rect2 = _last_screen if _last_screen.size != Vector2.ZERO else _screen()
	var now: Rect2 = _screen()
	_last_screen = now
	for panel: HudPanel in _panels:
		if panel.fixed and panel.placed:
			panel.position = _home(panel)
	for panel: HudPanel in _panels:
		if panel.fixed:
			continue
		if panel.placed:
			panel.position = _follow_edges(panel.position, panel.size, before, now)
		if panel.visible:
			_place(panel, panel.position)


## [param at] (a panel's position, [param size] big) moved from screen area [param before]
## to [param now], keeping its distance from the nearer edge on each axis.
static func _follow_edges(at: Vector2, size: Vector2, before: Rect2, now: Rect2) -> Vector2:
	var center: Vector2 = at + size * 0.5
	var moved: Vector2 = at
	moved.x = now.end.x - (before.end.x - at.x) if center.x > before.get_center().x else now.position.x + (at.x - before.position.x)
	moved.y = now.end.y - (before.end.y - at.y) if center.y > before.get_center().y else now.position.y + (at.y - before.position.y)
	return moved


func _home(panel: HudPanel) -> Vector2:
	var screen: Rect2 = _screen()
	var corner: Vector2 = panel.home_corner
	var free: Vector2 = screen.size - panel.size
	return screen.position + Vector2(
		corner.x * free.x + (1.0 - 2.0 * corner.x) * panel.home_margin.x,
		corner.y * free.y + (1.0 - 2.0 * corner.y) * panel.home_margin.y)


## Moves [param panel] to the spot nearest [param wanted] that is on screen and clear of
## the other open panels. Candidates: the wanted spot, and spots flush against each other
## panel's sides; each is clamped to the screen. With no free spot it stays put.
func _place(panel: HudPanel, wanted: Vector2) -> void:
	var screen: Rect2 = _screen()
	var size: Vector2 = panel.size
	var others: Array[Rect2] = []
	var xs: Array[float] = [wanted.x]
	var ys: Array[float] = [wanted.y]
	for other: HudPanel in _panels:
		if other == panel or not other.visible:
			continue
		var rect: Rect2 = other.screen_rect()
		others.append(rect)
		xs.append_array([rect.position.x - size.x, rect.end.x])
		ys.append_array([rect.position.y - size.y, rect.end.y])
	var best: Vector2 = panel.position
	var best_distance: float = INF
	for x: float in xs:
		for y: float in ys:
			var spot := Vector2(
				clampf(x, screen.position.x, maxf(screen.end.x - size.x, screen.position.x)),
				clampf(y, screen.position.y, maxf(screen.end.y - size.y, screen.position.y)))
			var distance: float = spot.distance_squared_to(wanted)
			if distance >= best_distance or _overlaps(Rect2(spot, size).grow(-0.01), others):
				continue
			best = spot
			best_distance = distance
	panel.position = best


## Where panels may go: the screen, less the margin.
func _screen() -> Rect2:
	return get_viewport().get_visible_rect().grow(-screen_margin)


static func _overlaps(rect: Rect2, others: Array[Rect2]) -> bool:
	for other: Rect2 in others:
		if rect.intersects(other):
			return true
	return false
