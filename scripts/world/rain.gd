class_name Rain
extends Node2D
## Rain, as faint falling lines, slanted by the wind. Two kinds:
## - drops in the world (drawn by this node, tinted like the world) that fall to the
##   landscape and stop there with a tiny splash. Each is raycast once when it starts, so
##   it knows where it will land;
## - streaks on screen_layer (screen space, over everything but the HUD) that cross the
##   whole screen without hitting anything, like rain nearer the camera.
## How much falls follows Weather.get_rain(). Everything is pooled in packed arrays and
## drawn as one batch of lines per layer.

@export var weather: Weather
@export var wind: Wind
@export var camera: Camera2D
## Tints the screen streaks like the world (the world drops get it from the CanvasModulate).
@export var world_tint: CanvasModulate
## A CanvasLayer over the world for the streaks.
@export var screen_layer: CanvasLayer

@export_group("Amount")
## Drops started per second at full rain: in the world and on screen.
@export var world_rate: float = 1100.0
@export var screen_rate: float = 460.0
## Most of each alive at once.
@export var max_world_drops: int = 2000
@export var max_screen_drops: int = 900

@export_group("Look")
@export var color: Color = Color(0.8, 0.84, 0.92)
## World drops: speed (px/s), length (px), opacity, line width (px).
@export var fall_speed: Vector2 = Vector2(2300.0, 3000.0)
@export var drop_length: Vector2 = Vector2(40.0, 95.0)
@export var drop_alpha: Vector2 = Vector2(0.26, 0.55)
@export var drop_width: float = 1.8
## Screen streaks (screen px): faster and longer, as if nearer, and fainter.
@export var screen_speed: Vector2 = Vector2(3000.0, 3900.0)
@export var screen_length: Vector2 = Vector2(80.0, 180.0)
@export var screen_alpha: Vector2 = Vector2(0.1, 0.26)
@export var screen_width: float = 2.0
## Sideways speed per unit of fall speed at a wind force of 1 (0.6: about 31° from upright).
@export var slant: float = 0.6
## Opacity multiplier from light rain (rain 0) to a downpour (rain 1).
@export var alpha_by_rain: Vector2 = Vector2(0.8, 1.0)
## Splash where a drop lands: lifetime (s), size (px), opacity share of the drop's.
@export var splash_time: float = 0.12
@export var splash_size: float = 7.0
@export var splash_alpha: float = 0.8

const MARGIN: float = 120.0

# World drops.
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _len := PackedFloat32Array()
var _alpha := PackedFloat32Array()
var _left := PackedFloat32Array()  # seconds until it lands (or leaves the view)
var _lands := PackedByteArray()
# Splashes.
var _splash_pos := PackedVector2Array()
var _splash_age := PackedFloat32Array()
var _splash_alpha := PackedFloat32Array()
# Screen streaks.
var _s_pos := PackedVector2Array()
var _s_vel := PackedVector2Array()
var _s_len := PackedFloat32Array()
var _s_alpha := PackedFloat32Array()

var _world_due: float = 0.0
var _screen_due: float = 0.0
var _screen_item: RID
var _query := PhysicsRayQueryParameters2D.new()
var _point_query := PhysicsPointQueryParameters2D.new()


func _ready() -> void:
	_query.collision_mask = GroundProbe.GROUND_MASK
	_point_query.collision_mask = GroundProbe.GROUND_MASK
	if screen_layer:
		_screen_item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_screen_item, screen_layer.get_canvas())


## Hidden (e.g. in Nav), the streaks on the screen go too: they are drawn on the screen
## layer's canvas directly, which the layer's own visibility doesn't reach.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _screen_item.is_valid():
		RenderingServer.canvas_item_set_visible(_screen_item, is_visible_in_tree())
		if not is_visible_in_tree():
			RenderingServer.canvas_item_clear(_screen_item)


func _exit_tree() -> void:
	if _screen_item.is_valid():
		RenderingServer.free_rid(_screen_item)
		_screen_item = RID()


func _process(delta: float) -> void:
	var rain: float = weather.get_rain() if weather else 0.0
	var force: float = wind.get_force() if wind else 0.0
	if rain > 0.0:
		_world_due += world_rate * rain * delta
		_screen_due += screen_rate * rain * delta
	else:
		_world_due = 0.0
		_screen_due = 0.0
	var view: Rect2 = _world_view()
	while _world_due >= 1.0:
		_world_due -= 1.0
		_start_drop(view, force, rain)
	var screen: Vector2 = get_viewport_rect().size
	while _screen_due >= 1.0:
		_screen_due -= 1.0
		_start_streak(screen, force, rain)
	_update_drops(delta)
	_update_streaks(delta, screen)
	queue_redraw()
	_draw_streaks()


## The part of the world on screen.
func _world_view() -> Rect2:
	var to_world: Transform2D = get_canvas_transform().affine_inverse()
	return to_world * get_viewport_rect()


func _start_drop(view: Rect2, force: float, rain: float) -> void:
	if _pos.size() >= max_world_drops:
		return
	var speed: float = randf_range(fall_speed.x, fall_speed.y)
	var velocity := Vector2(force * slant * speed, speed)
	var fall: float = view.size.y + MARGIN * 2.0
	var time: float = fall / speed
	# Start upwind of the view, so the slanted rain covers it evenly.
	var drift: float = velocity.x * time
	var x0: float = view.position.x - maxf(drift, 0.0)
	var x1: float = view.end.x - minf(drift, 0.0)
	var start := Vector2(randf_range(x0, x1), view.position.y - MARGIN)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	# None starting inside the landscape (a cliff above the view).
	_point_query.position = start
	if not space.intersect_point(_point_query, 1).is_empty():
		return
	_query.from = start
	_query.to = start + velocity * time
	var hit: Dictionary = space.intersect_ray(_query)
	var lands: bool = not hit.is_empty()
	if lands:
		time = (hit.position as Vector2).distance_to(start) / velocity.length()
	_pos.append(start)
	_vel.append(velocity)
	_len.append(randf_range(drop_length.x, drop_length.y))
	_alpha.append(randf_range(drop_alpha.x, drop_alpha.y) * lerpf(alpha_by_rain.x, alpha_by_rain.y, rain))
	_left.append(time)
	_lands.append(int(lands))


func _update_drops(delta: float) -> void:
	var i: int = 0
	while i < _pos.size():
		var step: float = minf(delta, _left[i])
		_pos[i] += _vel[i] * step
		_left[i] -= delta
		if _left[i] <= 0.0:
			if _lands[i] == 1:
				_splash_pos.append(_pos[i])
				_splash_age.append(0.0)
				_splash_alpha.append(_alpha[i] * splash_alpha)
			_remove_drop(i)
			continue
		i += 1
	i = 0
	while i < _splash_pos.size():
		_splash_age[i] += delta
		if _splash_age[i] >= splash_time:
			_splash_pos.remove_at(i)
			_splash_age.remove_at(i)
			_splash_alpha.remove_at(i)
			continue
		i += 1


func _remove_drop(i: int) -> void:
	# Swap with the last one: order doesn't matter.
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]
	_vel[i] = _vel[last]
	_len[i] = _len[last]
	_alpha[i] = _alpha[last]
	_left[i] = _left[last]
	_lands[i] = _lands[last]
	_pos.resize(last)
	_vel.resize(last)
	_len.resize(last)
	_alpha.resize(last)
	_left.resize(last)
	_lands.resize(last)


func _start_streak(screen: Vector2, force: float, rain: float) -> void:
	if _s_pos.size() >= max_screen_drops:
		return
	var speed: float = randf_range(screen_speed.x, screen_speed.y)
	var velocity := Vector2(force * slant * speed, speed)
	var length: float = randf_range(screen_length.x, screen_length.y)
	var drift: float = velocity.x * (screen.y + length) / speed
	var x0: float = -maxf(drift, 0.0)
	var x1: float = screen.x - minf(drift, 0.0)
	_s_pos.append(Vector2(randf_range(x0, x1), -randf_range(0.0, screen.y * 0.3)))
	_s_vel.append(velocity)
	_s_len.append(length)
	_s_alpha.append(randf_range(screen_alpha.x, screen_alpha.y) * lerpf(alpha_by_rain.x, alpha_by_rain.y, rain))


func _update_streaks(delta: float, screen: Vector2) -> void:
	var i: int = 0
	while i < _s_pos.size():
		_s_pos[i] += _s_vel[i] * delta
		if _s_pos[i].y - _s_len[i] > screen.y:
			var last: int = _s_pos.size() - 1
			_s_pos[i] = _s_pos[last]
			_s_vel[i] = _s_vel[last]
			_s_len[i] = _s_len[last]
			_s_alpha[i] = _s_alpha[last]
			_s_pos.resize(last)
			_s_vel.resize(last)
			_s_len.resize(last)
			_s_alpha.resize(last)
			continue
		i += 1


func _draw() -> void:
	var count: int = _pos.size()
	var splashes: int = _splash_pos.size()
	if count == 0 and splashes == 0:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize((count + splashes * 2) * 2)
	colors.resize(count + splashes * 2)
	var to_local: Transform2D = global_transform.affine_inverse()
	for i: int in count:
		var head: Vector2 = to_local * _pos[i]
		points[i * 2] = head
		points[i * 2 + 1] = head - _vel[i].normalized() * _len[i]
		colors[i] = Color(color, _alpha[i])
	# A splash: two short lines kicked up either side, growing and fading.
	for j: int in splashes:
		var at: Vector2 = to_local * _splash_pos[j]
		var t: float = _splash_age[j] / splash_time
		var reach: float = splash_size * (0.4 + 0.6 * t)
		var c := Color(color, _splash_alpha[j] * (1.0 - t))
		var k: int = count + j * 2
		points[k * 2] = at
		points[k * 2 + 1] = at + Vector2(-0.6, -1.0) * reach
		points[k * 2 + 2] = at
		points[k * 2 + 3] = at + Vector2(0.6, -1.0) * reach
		colors[k] = c
		colors[k + 1] = c
	draw_multiline_colors(points, colors, drop_width)


func _draw_streaks() -> void:
	if not _screen_item.is_valid():
		return
	RenderingServer.canvas_item_clear(_screen_item)
	var count: int = _s_pos.size()
	if count == 0:
		return
	var tint: Color = world_tint.color if world_tint else Color.WHITE
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize(count * 2)
	colors.resize(count)
	for i: int in count:
		points[i * 2] = _s_pos[i]
		points[i * 2 + 1] = _s_pos[i] - _s_vel[i].normalized() * _s_len[i]
		colors[i] = Color(color.r * tint.r, color.g * tint.g, color.b * tint.b, _s_alpha[i])
	RenderingServer.canvas_item_add_multiline(_screen_item, points, colors, screen_width)
