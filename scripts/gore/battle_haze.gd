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

@export var texture: Texture2D
## Colour the texture is drawn in (white keeps its own; gun smoke uses a white texture
## tinted grey).
@export var tint: Color = Color.WHITE
@export_range(0.0, 1.0) var max_alpha: float = 0.14
## Heat a blow adds: this plus up to the same again by its strength (0..1).
@export var heat_per_blow: float = 0.6
@export var heat_threshold: float = 3.0
@export var heat_full: float = 12.0
@export var max_heat: float = 16.0
## A blow this close (px) to a cloud heats it (and pulls it a little toward itself).
@export var merge_distance: float = 520.0
@export var linger: float = 45.0
@export var cool_rate: float = 0.35
## Size (scale of the ~580 px sprite), and how far above the blows (px) it hangs.
@export var cloud_scale: Vector2 = Vector2(1.3, 1.8)
@export var height: float = 50.0
## Slow sway: distance (px) and speed (rad/s); and how quickly the opacity follows the heat.
@export var drift: Vector2 = Vector2(60.0, 14.0)
@export var drift_speed: float = 0.07
@export var alpha_rate: float = 0.05
## Drawn over the characters at the ground's depth.
@export var z: int = 300

## {center, heat, quiet, alpha, phase, layers: [Sprite2D, Sprite2D]}
var _clouds: Array[Dictionary] = []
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


func _new_cloud(at: Vector2) -> Dictionary:
	var cloud: Dictionary = {"center": at, "heat": 0.0, "quiet": 0.0, "alpha": 0.0,
		"phase": _rng.randf() * TAU, "layers": []}
	for i: int in 2:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.self_modulate = tint
		sprite.z_index = z
		sprite.flip_h = i == 1
		sprite.scale = Vector2.ONE * _rng.randf_range(cloud_scale.x, cloud_scale.y)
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
