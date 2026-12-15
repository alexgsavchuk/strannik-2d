class_name MinimapPanel
extends HudPanel
## The always-shown minimap in the top-right: a round, zoomed-out map of the known world
## (the stretch the player has been near) centered on him, under the painted ring
## (the panel's texture, drawn on top), with how far east or west of the spawn point he is
## under it ("789m East") and a sun or moon icon floating on the ring's upper left for day
## or night (hovered, the HUD's tooltip shows the time of day: see [method is_clock_hovered]).
##
## The map is drawn from the world's layouts, not rendered: ground as a dark silhouette
## with a lighter top line, mesas behind it (paler further back), unexplored parts dark.
## The sky is the world's sky color right now and everything is shaded by the world's
## tint ([Atmosphere]). NPCs show as dots: red while fighting the player, white otherwise.

@export_group("Map")
## The round opening the map shows through (white where it shows), same size as the ring.
@export var mask: Texture2D = preload("res://assets/ui/hud/minimap_mask.png")
## World px per screen px of the map (bigger shows more of the world).
@export var world_per_pixel: float = 24.0
@export var sky_color: Color = Color(0.46, 0.4, 0.33)
@export var ground_color: Color = Color(0.22, 0.16, 0.12)
@export var grass_color: Color = Color(0.47, 0.48, 0.34)
## Mesas behind the ground: the near tier, then the far one.
@export var mesa_colors: Array[Color] = [Color(0.31, 0.25, 0.2), Color(0.37, 0.31, 0.26)]
@export var player_color: Color = Color(0.98, 0.9, 0.7)
@export var player_outline: Color = Color(0.1, 0.06, 0.04)
## NPC dots: fighting the player, and not.
@export var hostile_color: Color = Color(0.92, 0.16, 0.1)
@export var neutral_color: Color = Color(0.95, 0.95, 0.92)
## Dot radius (screen px at ui_scale 1): the player's, and NPCs'.
@export var player_radius: float = 3.2
@export var npc_radius: float = 2.4
## World px per meter (coordinates).
@export var pixels_per_meter: float = 100.0

@export_group("Day and night")
@export var day_icon: Texture2D = preload("res://assets/ui/hud/day_icon.png")
@export var night_icon: Texture2D = preload("res://assets/ui/hud/night_icon.png")
## Center and size (texture px) of the icon.
@export var icon_center: Vector2 = Vector2(30.0, 30.0)
@export var icon_size: float = 34.0
## Seconds the icons take to cross-fade at sunrise and sunset.
@export var icon_fade: float = 1.5

@export_group("Coordinates")
## Center (texture px) of the coordinates line, and its font size (texture px).
@export var coords_center: Vector2 = Vector2(98.0, 212.0)
@export var coords_font_size: int = 13

## The clock (sun by day, moon by night). Without one, the sun shows.
var day_night: DayNight
## The world's sky and tint (optional: without it, the colors above as they are).
var atmosphere: Atmosphere
## The weather, named under the time in the day/night icon's tooltip (optional).
var weather: Weather
## Whose children are the NPCs (optional; an [NpcSpawner]).
var npcs: Node

var _map: Control
var _sun: TextureRect
var _moon: TextureRect
var _coords: Label
var _day: float = 1.0
## Segments by index: index -> WorldLayout; every segment is segment_width px wide.
var _segments: Dictionary = {}
var _segment_width: float = 1.0
var _tile: Vector2 = Vector2(64.0, 64.0)
var _player: Vector2 = Vector2.ZERO
var _origin: Vector2 = Vector2.ZERO
var _last_meters: int = 1 << 30


func _build() -> void:
	# The painted ring is the panel's texture but must draw over the map: the panel itself
	# draws nothing (self_modulate), and a copy of the ring is added last.
	self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	var clip := TextureRect.new()
	clip.name = "Mask"
	clip.texture = mask
	clip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clip.stretch_mode = TextureRect.STRETCH_SCALE
	clip.size = size
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	_map = Control.new()
	_map.name = "Map"
	_map.size = size
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.draw.connect(_draw_map)
	clip.add_child(_map)
	var ring := TextureRect.new()
	ring.name = "Ring"
	ring.texture = texture
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.stretch_mode = TextureRect.STRETCH_SCALE
	ring.size = size
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	_sun = _make_icon(day_icon, "Day")
	_moon = _make_icon(night_icon, "Night")
	_coords = make_label("", coords_font_size)
	_coords.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords.size = px(Vector2(120.0, coords_font_size * 1.6))
	_coords.position = px(coords_center) - _coords.size * 0.5
	add_child(_coords)
	# Clicks on the map (inside the ring's hole) stay on the panel too.
	if _alpha != null:
		if _alpha.is_compressed():
			_alpha.decompress()
		_alpha.convert(Image.FORMAT_RGBA8)
		var hole: Image = mask.get_image()
		if hole.is_compressed():
			hole.decompress()
		hole.convert(Image.FORMAT_RGBA8)
		_alpha.blend_rect(hole, Rect2i(Vector2i.ZERO, hole.get_size()), Vector2i.ZERO)


func _make_icon(icon: Texture2D, tip: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = tip + "Icon"
	rect.texture = icon
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = px(Vector2.ONE * icon_size)
	rect.position = px(icon_center) - rect.size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## Forgets the known world (a new world): [param origin] (world px) is coordinate 0, 0.
func reset(origin: Vector2, tile: Vector2, segment_width: float) -> void:
	_segments.clear()
	_origin = origin
	_tile = tile
	_segment_width = maxf(segment_width, 1.0)
	_map.queue_redraw()


## Segment [param index] (it starts at index × segment width) has [param layout].
func add_segment(index: int, layout: WorldLayout) -> void:
	_segments[index] = layout
	_map.queue_redraw()


## The player is at [param at] (world px): the map follows, and around him becomes known.
func track(at: Vector2) -> void:
	_player = at
	_map.queue_redraw()
	var meters: int = roundi((at.x - _origin.x) / pixels_per_meter)
	if meters != _last_meters:
		_last_meters = meters
		_coords.text = "0m" if meters == 0 else "%dm %s" % [absi(meters), "East" if meters > 0 else "West"]


## Whether the mouse (screen px) is over the day/night icon.
func is_clock_hovered(mouse: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var icon: Rect2 = Rect2(global_position + px(icon_center) - px(Vector2.ONE * icon_size) * 0.5, px(Vector2.ONE * icon_size))
	return icon.has_point(mouse)


func _process(delta: float) -> void:
	var day: bool = day_night == null or day_night.get_progress() < 1.0
	_day = move_toward(_day, 1.0 if day else 0.0, delta / maxf(icon_fade, 0.01))
	_sun.modulate.a = _day
	_moon.modulate.a = 1.0 - _day
	_sun.visible = _day > 0.0
	_moon.visible = _day < 1.0


func _draw_map() -> void:
	var view: Vector2 = _map.size
	var center: Vector2 = view * 0.5
	var k: float = 1.0 / world_per_pixel  # screen px per world px
	var tint: Color = atmosphere.get_world_tint() if atmosphere != null else Color.WHITE
	var sky: Color = atmosphere.get_sky_color() if atmosphere != null else sky_color
	var ground: Color = ground_color * tint
	var grass: Color = grass_color * tint
	# The whole width around him (no unexplored parts): sky, then the terrain wherever the
	# world has been generated (segments stream in well ahead of him).
	var left: float = _player.x - center.x * world_per_pixel
	var right: float = _player.x + center.x * world_per_pixel
	_map.draw_rect(Rect2(Vector2.ZERO, view), sky)
	var first: int = floori(left / _tile.x)
	var last: int = floori(right / _tile.x)
	var column_px: float = _tile.x * k
	# Mesas (far tier first), then the ground over them.
	for tier: int in [1, 0]:
		for index: int in _segments:
			var layout: WorldLayout = _segments[index]
			var base: float = index * _segment_width
			for mesa: WorldLayout.Mesa in layout.mesas:
				if mesa.tier != tier:
					continue
				var x0: float = maxf(base + mesa.first_column * _tile.x, left)
				var x1: float = minf(base + (mesa.last_column() + 1) * _tile.x, right)
				if x1 <= x0:
					continue
				var top: float = center.y + (mesa.top_row * _tile.y - _player.y) * k
				_map.draw_rect(Rect2(center.x + (x0 - _player.x) * k, top,
					(x1 - x0) * k, view.y - top), mesa_colors[mini(tier, mesa_colors.size() - 1)] * tint)
	for column: int in range(first, last + 1):
		var index: int = floori(column * _tile.x / _segment_width)
		var layout: WorldLayout = _segments.get(index)
		if layout == null:
			continue
		var local: int = column - roundi(index * _segment_width / _tile.x)
		if local < 0 or local >= layout.width() or not layout.has_ground(local):
			continue
		var x0: float = maxf(column * _tile.x, left)
		var x1: float = minf((column + 1) * _tile.x, right)
		var sx: float = center.x + (x0 - _player.x) * k
		var top: float = center.y + (layout.surface[local] * _tile.y - _player.y) * k
		var w: float = (x1 - x0) * k + 0.6  # overlap a hair so columns don't seam
		_map.draw_rect(Rect2(sx, top, w, view.y - top), ground)
		_map.draw_rect(Rect2(sx, top, w, maxf(column_px * 0.35, 1.5)), grass)
	_draw_npcs(center, k, left, right)
	_draw_player(center)


## NPCs in the known stretch: red if fighting the player, white otherwise.
func _draw_npcs(center: Vector2, k: float, left: float, right: float) -> void:
	if npcs == null:
		return
	var r: float = npc_radius * ui_scale
	for child: Node in npcs.get_children():
		var npc := child as NpcController
		if npc == null or npc.is_dead() or not npc.is_visible_in_tree() or npc.global_position.x < left or npc.global_position.x > right:
			continue
		var at: Vector2 = center + (npc.global_position - _player) * k + Vector2(0.0, -r)
		if absf(at.y - center.y) > center.y:
			continue
		_map.draw_circle(at, r + ui_scale, player_outline)
		_map.draw_circle(at, r, hostile_color if npc.get_target() != null else neutral_color)


func _draw_player(center: Vector2) -> void:
	# A small marker standing on the ground line: the player's position is at his feet.
	var r: float = player_radius * ui_scale
	var at: Vector2 = center + Vector2(0.0, -r)
	_map.draw_circle(at, r + 1.5 * ui_scale, player_outline)
	_map.draw_circle(at, r, player_color)
