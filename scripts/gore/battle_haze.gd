class_name BattleHaze
extends Node2D
## A faint red haze that gathers over places where a lot of fighting happened and lingers
## there a while after.
##
## Each blow landed ([method add_blow]) adds heat to the cloud nearest it (within
## [member merge_distance]), or starts a new one. A cloud shows once its heat passes
## [member heat_threshold] and is full at [member heat_full], at a very low opacity
## ([member max_alpha]). Heat holds for [member linger] s after the cloud's last blow, then
## cools at [member cool_rate] per s, so the haze thins out and goes. Clouds drift and
## breathe slowly. [method clear] removes them (a new world).
##
## Each cloud's size varies (cloud_size_vary). While a cloud shows, faint wisps now and then
## (wisp_rate) gather around it: very low opacity, fading in slowly, lingering, fading out.

@export var texture: Texture2D
## Colour the texture is drawn in (white keeps its own; gun smoke uses a white texture
## tinted grey).
@export var tint: Color = Color.WHITE
@export_range(0.0, 1.0) var max_alpha: float = 0.14
## Heat a blow adds: this plus up to the same again by its strength (0..1).
@export var heat_per_blow: float = 0.6
@export var heat_threshold: float = 0.4  # (1 until 2026-12-23)
@export var heat_full: float = 4.5  # (6 until 2026-12-23)
@export var max_heat: float = 16.0
## A blow this close (px) to a cloud heats it (and pulls it a little toward itself).
@export var merge_distance: float = 520.0
@export var linger: float = 45.0
@export var cool_rate: float = 0.35
## Size (scale of the ~580 px sprite), and how far above the blows (px) it hangs.
@export var cloud_scale: Vector2 = Vector2(1.3, 1.8)
@export var height: float = 50.0
## Each cloud's size × a random factor in this range.
@export var cloud_size_vary: Vector2 = Vector2(0.7, 1.3)
@export_group("Wisps")
## Wisps per second around a cloud at full opacity (fewer while it is fainter; 0: none),
## at most max_wisps per cloud. Each sits up to wisp_reach px (x, y) from the cloud's middle,
## at wisp_scale × cloud_scale, at wisp_alpha × max_alpha, fades in over wisp_fade_in s,
## holds, and fades out over wisp_fade_out s, wisp_life s (min/max) in all.
@export var wisp_rate: float = 0.08
@export var max_wisps: int = 3
@export var wisp_reach: Vector2 = Vector2(420.0, 90.0)
@export var wisp_scale: Vector2 = Vector2(0.5, 1.0)
@export var wisp_alpha: Vector2 = Vector2(0.2, 0.45)
@export var wisp_fade_in: float = 6.0
@export var wisp_fade_out: float = 8.0
@export var wisp_life: Vector2 = Vector2(22.0, 40.0)
@export_group("")
## Slow sway: distance (px) and speed (rad/s); and how quickly the opacity follows the heat.
@export var drift: Vector2 = Vector2(60.0, 14.0)
@export var drift_speed: float = 0.07
@export var alpha_rate: float = 0.05
## Drawn over the characters at the ground's depth.
@export var z: int = 300

## {center, heat, quiet, alpha, phase, layers: [Sprite2D, Sprite2D]}
var _clouds: Array[Dictionary] = []
## {sprite, cloud, offset, age, life, peak, phase}
var _wisps: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _clock: float = 0.0


func _ready() -> void:
	_rng.randomize()


## A blow landed at [param at] (world) with [param strength] 0..1.
func add_blow(at: Vector2, strength: float) -> void:
	var heat: float = heat_per_blow * (1.0 + clampf(strength, 0.0, 1.0))
	var nearest: Dictionary = {}
	var best: float = merge_distance
	for cloud: Dictionary in _clouds:
		var distance: float = (cloud.center as Vector2).distance_to(at)
		if distance < best:
			best = distance
			nearest = cloud
	if nearest.is_empty():
		nearest = _new_cloud(at)
	else:
		# Pulled toward where the fighting is, less as it builds up.
		var pull: float = heat / (float(nearest.heat) + heat)
		nearest.center = (nearest.center as Vector2).lerp(at, pull * 0.5)
	nearest.heat = minf(float(nearest.heat) + heat, max_heat)
	nearest.quiet = 0.0


## Heat of the hottest cloud within merge_distance of [param at] (0 if none): how much
## fighting (blood) there has been around there.
func heat_near(at: Vector2) -> float:
	var heat: float = 0.0
	for cloud: Dictionary in _clouds:
		if (cloud.center as Vector2).distance_to(at) < merge_distance:
			heat = maxf(heat, float(cloud.heat))
	return heat


func clear() -> void:
	for cloud: Dictionary in _clouds:
		for sprite: Sprite2D in cloud.layers:
			sprite.queue_free()
	_clouds.clear()
	for wisp: Dictionary in _wisps:
		(wisp.sprite as Sprite2D).queue_free()
	_wisps.clear()


func _new_cloud(at: Vector2) -> Dictionary:
	var cloud: Dictionary = {"center": at, "heat": 0.0, "quiet": 0.0, "alpha": 0.0,
		"phase": _rng.randf() * TAU, "layers": []}
	var size: float = _rng.randf_range(cloud_size_vary.x, cloud_size_vary.y)
	for i: int in 2:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.self_modulate = tint
		sprite.z_index = z
		sprite.flip_h = i == 1
		sprite.scale = Vector2.ONE * _rng.randf_range(cloud_scale.x, cloud_scale.y) * size
		sprite.modulate.a = 0.0
		add_child(sprite)
		(cloud.layers as Array).append(sprite)
	_clouds.append(cloud)
	return cloud


func _process(delta: float) -> void:
	_clock += delta
	for i: int in range(_clouds.size() - 1, -1, -1):
		var cloud: Dictionary = _clouds[i]
		cloud.quiet = float(cloud.quiet) + delta
		if float(cloud.quiet) > linger:
			cloud.heat = maxf(float(cloud.heat) - cool_rate * delta, 0.0)
		var target: float = max_alpha * smoothstep(heat_threshold, heat_full, float(cloud.heat))
		cloud.alpha = move_toward(float(cloud.alpha), target, alpha_rate * max_alpha * delta * 10.0)
		var shown: float = float(cloud.alpha) / maxf(max_alpha, 0.001)
		if wisp_rate > 0.0 and shown > 0.2 and _rng.randf() < wisp_rate * shown * delta 				and _wisps_of(cloud) < max_wisps:
			_add_wisp(cloud)
		if float(cloud.heat) <= 0.0 and float(cloud.alpha) <= 0.0:
			for sprite: Sprite2D in cloud.layers:
				sprite.queue_free()
			_clouds.remove_at(i)
			continue
		var phase: float = cloud.phase
		var layers: Array = cloud.layers
		for j: int in layers.size():
			var sprite: Sprite2D = layers[j]
			var t: float = _clock * drift_speed * (1.0 + 0.35 * j) + phase + j * 2.1
			sprite.global_position = (cloud.center as Vector2) + Vector2(sin(t) * drift.x, -height + cos(t * 1.3) * drift.y)
			sprite.rotation = sin(t * 0.7) * 0.05
			sprite.modulate.a = float(cloud.alpha) * (0.6 if j == 1 else 1.0)
	_update_wisps(delta)


func _wisps_of(cloud: Dictionary) -> int:
	var count: int = 0
	for wisp: Dictionary in _wisps:
		if wisp.cloud == cloud:
			count += 1
	return count


func _add_wisp(cloud: Dictionary) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.self_modulate = tint
	sprite.z_index = z
	sprite.flip_h = _rng.randf() < 0.5
	sprite.flip_v = _rng.randf() < 0.3
	sprite.scale = Vector2.ONE * _rng.randf_range(cloud_scale.x, cloud_scale.y) * _rng.randf_range(wisp_scale.x, wisp_scale.y)
	sprite.modulate.a = 0.0
	add_child(sprite)
	_wisps.append({"sprite": sprite, "cloud": cloud, "center": cloud.center,
		"offset": Vector2(_rng.randf_range(-wisp_reach.x, wisp_reach.x), _rng.randf_range(-wisp_reach.y, wisp_reach.y)),
		"age": 0.0, "life": _rng.randf_range(wisp_life.x, wisp_life.y),
		"peak": max_alpha * _rng.randf_range(wisp_alpha.x, wisp_alpha.y), "phase": _rng.randf() * TAU})


## Wisps follow their cloud while it lasts (else stay where it was), drift on their own,
## and fade in, hold and fade out over their life.
func _update_wisps(delta: float) -> void:
	for i: int in range(_wisps.size() - 1, -1, -1):
		var wisp: Dictionary = _wisps[i]
		wisp.age = float(wisp.age) + delta
		var age: float = wisp.age
		var life: float = wisp.life
		var sprite: Sprite2D = wisp.sprite
		if age >= life:
			sprite.queue_free()
			_wisps.remove_at(i)
			continue
		if _clouds.has(wisp.cloud):
			wisp.center = (wisp.cloud as Dictionary).center
		var t: float = _clock * drift_speed * 0.8 + float(wisp.phase)
		sprite.global_position = (wisp.center as Vector2) + (wisp.offset as Vector2) 				+ Vector2(sin(t) * drift.x, -height + cos(t * 1.3) * drift.y)
		sprite.rotation = sin(t * 0.6) * 0.06
		var level: float = smoothstep(0.0, wisp_fade_in, age) * (1.0 - smoothstep(life - wisp_fade_out, life, age))
		sprite.modulate.a = float(wisp.peak) * level
