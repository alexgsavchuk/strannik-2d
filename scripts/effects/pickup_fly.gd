class_name PickupFly
extends Node2D
## A thing picked up from the ground ([method fly]): a copy of its sprite zooms to the
## taker, speeding up and shrinking as it goes, and is gone when it arrives, so it reads
## as picked up. Pooled; the copies draw above the world.

## Seconds to arrive, the size it shrinks to (share of its own), and where on the taker
## it flies to (offset from its origin, its feet).
@export var time: float = 0.22
@export_range(0.0, 1.0) var end_scale: float = 0.15
@export var target_offset: Vector2 = Vector2(0.0, -95.0)
## A small hop up at the start (px), before it zips in.
@export var lift: float = 26.0
@export var max_count: int = 8

var _flights: Array[Dictionary] = []  # {sprite, from, target, age, scale}


func _ready() -> void:
	for i: int in max_count:
		var sprite := Sprite2D.new()
		sprite.visible = false
		add_child(sprite)
		_flights.append({"sprite": sprite, "age": INF})


## Flies a copy of [param source] (a sprite, as it is now) to [param taker].
func fly(source: Sprite2D, taker: Node2D) -> void:
	var flight: Dictionary = _flights[0]
	for candidate: Dictionary in _flights:
		if float(candidate.age) > time:
			flight = candidate
			break
	var sprite: Sprite2D = flight.sprite
	sprite.texture = source.texture
	sprite.centered = source.centered
	sprite.offset = source.offset
	sprite.flip_h = source.flip_h
	sprite.region_enabled = source.region_enabled
	sprite.region_rect = source.region_rect
	sprite.global_position = source.global_position
	sprite.z_index = 0
	sprite.visible = true
	flight.from = source.global_position
	flight.taker = taker
	flight.age = 0.0
	flight.scale = source.global_scale


func _process(delta: float) -> void:
	for flight: Dictionary in _flights:
		var sprite: Sprite2D = flight.sprite
		if not sprite.visible:
			continue
		flight.age = float(flight.age) + delta
		var t: float = minf(float(flight.age) / time, 1.0)
		var taker: Variant = flight.taker
		if t >= 1.0 or not is_instance_valid(taker):
			sprite.visible = false
			continue
		var target: Vector2 = (taker as Node2D).global_position + target_offset
		# Eases in (accelerating toward the taker), with a little hop at the start.
		var k: float = t * t
		var hop: float = sin(t * PI) * lift * (1.0 - t)
		sprite.global_position = (flight.from as Vector2).lerp(target, k) - Vector2(0.0, hop)
		sprite.scale = (flight.scale as Vector2) * lerpf(1.0, end_scale, smoothstep(0.0, 1.0, t))
		sprite.modulate.a = 1.0 - smoothstep(0.8, 1.0, t)
