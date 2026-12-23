class_name Droppings
extends Node2D
## Poops dropped by squatting NPCs ([signal NpcController.pooped]): each falls from under
## the hips onto the ground under its own center ([GroundProbe], like coins: past an edge
## it falls to the ground below), lands with a small squash, lies on the ground for [member lifetime] seconds,
## then fades. Pooled: [member max_count] sprites made up front; when all are in use, the
## oldest is reused. Fresh ones steam faintly ([member steam]) for [member steam_time]
## seconds, dying down, while on screen.

@export var texture: Texture2D
@export var max_count: int = 30
## Seconds on the ground before fading, and the fade's length.
@export var lifetime: float = 120.0
@export var fade_time: float = 3.0
@export var gravity: float = 1800.0
## Size range (random per poop; the sprite is drawn at its own size at 1).
@export var scale_range: Vector2 = Vector2(0.8, 1.05)
## Sunk this far (px) into the ground, so it sits on it rather than floating.
@export var sink: float = 3.0
## Drawn this far above the dropper's depth: behind characters (their painter is at
## RigPainter.RIG_Z), like coins.
@export var z_offset: int = 5
## Landing squash (share of the height) and how long (s) it takes to settle.
@export var land_squash: float = 0.3
@export var settle_time: float = 0.18
## The item a poop is when picked up (none: they can't be taken). Lying poops can be
## hovered ("Poop", "Click to take") and clicked to take ([method take]).
@export var pickup_item: ItemDefinition
## Takeable ones (pickup_item set) give off this many small rising sparkles at a time while
## they lie on the ground (LootSparkles, as hearts do), a hint that they can be taken.
## 0: none.
@export var sparkles: int = 3

@export_group("Sound")
## Plays where one drops (positional), only if that is on screen.
@export var drop_sound: AudioStream
@export var drop_volume_db: float = -4.0
@export var drop_pitch: Vector2 = Vector2(0.9, 1.1)

@export_group("Steam")
## Makes the steam puffs (the footstep dust, as steam). None = no steam.
@export var steam: DustPuffs
## Seconds a poop steams after landing (weaker toward the end), and the gap (s, min and
## max) between puffs.
@export var steam_time: float = 25.0
@export var steam_interval: Vector2 = Vector2(0.35, 0.8)

var _items: Array[Dictionary] = []  # {sprite, active, landed, ground_y, speed, age, size, next_steam}
var _next: int = 0
var _rng := RandomNumberGenerator.new()
var _sounds: SoundPool


func _ready() -> void:
	_sounds = SoundPool.new()
	_sounds.name = "Sounds"
	_sounds.voices = 2
	add_child(_sounds)
	_rng.randomize()
	for i: int in max_count:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.visible = false
		if texture != null:
			sprite.offset = Vector2(0.0, -texture.get_height() * 0.5 + sink)  # base at the origin
		sprite.add_to_group(&"interactable")
		sprite.set_meta(&"interact_name", "Poop")
		if pickup_item != null:
			sprite.set_meta(&"interact_action", "Click to take")
			sprite.set_meta(&"pickup_item", pickup_item)
			sprite.set_meta(&"pickup_owner", self)
		else:
			sprite.set_meta(&"interact_action", "")
		add_child(sprite)
		var glints: LootSparkles = null
		if pickup_item != null and sparkles > 0 and texture != null:
			glints = LootSparkles.new()
			glints.name = "Sparkles"
			var size: Vector2 = texture.get_size()
			glints.position = Vector2(0.0, -(size.y * 0.5 - sink))  # its middle
			glints.setup(sparkles, size * 0.45)  # (from all over it)
			sprite.add_child(glints)
		_items.append({"sprite": sprite, "active": false, "landed": false, "ground_y": 0.0,
			"speed": 0.0, "age": 0.0, "size": 1.0, "next_steam": 0.0, "sparkles": glints})


## Drops one from [param from], falling to the surface under it near [param ground] (the
## dropper's feet height), drawn at that surface's depth + z_offset ([param draw_z], the
## dropper's, if no surface is found).
func drop(from: Vector2, ground: Vector2, draw_z: int) -> void:
	if _items.is_empty():
		return
	# Probe from just above the feet (not from the hips, which could catch a background
	# mesa top); if that is inside a step up, from the hips.
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var hit: Dictionary = GroundProbe.below(space, Vector2(ground.x, ground.y - 6.0), 4000.0,
		GroundProbe.GROUND_MASK, [], true)
	if not hit.is_empty() and hit.inside:
		hit = GroundProbe.below(space, Vector2(ground.x, from.y), 4000.0, GroundProbe.GROUND_MASK, [], true)
	if not hit.is_empty() and not hit.inside:
		ground = Vector2(ground.x, (hit.position as Vector2).y)
		draw_z = int(hit.stand_z)  # the depth of what it lands on (a mesa's, or the ground's)
	var item: Dictionary = _take()
	var sprite: Sprite2D = item.sprite
	_sparkle(item, false)  # (until it lands)
	item.active = true
	item.landed = false
	item.ground_y = ground.y
	item.speed = 0.0
	item.age = 0.0
	item.size = _rng.randf_range(scale_range.x, scale_range.y)
	sprite.global_position = Vector2(ground.x, minf(from.y, ground.y))
	sprite.scale = Vector2.ONE * item.size
	sprite.flip_h = _rng.randf() < 0.5
	sprite.z_index = draw_z + z_offset
	sprite.modulate = Color.WHITE
	sprite.visible = true
	if drop_sound != null and _on_screen(from):
		_sounds.play(drop_sound, from, drop_volume_db + _rng.randf_range(-1.0, 1.0),
				_rng.randf_range(drop_pitch.x, drop_pitch.y))


## Takes the lying poop [param sprite] away (picked up). Returns whether it was there.
func take(sprite: Sprite2D) -> bool:
	for item: Dictionary in _items:
		if item.sprite == sprite and item.active:
			item.active = false
			sprite.visible = false
			_sparkle(item, false)
			return true
	return false


## Removes them all (a new world).
func clear() -> void:
	for item: Dictionary in _items:
		item.active = false
		(item.sprite as Sprite2D).visible = false
		_sparkle(item, false)


## A free one, or else the oldest.
func _take() -> Dictionary:
	for item: Dictionary in _items:
		if not item.active:
			return item
	var item: Dictionary = _items[_next]
	_next = (_next + 1) % _items.size()
	return item


func _process(delta: float) -> void:
	for item: Dictionary in _items:
		if not item.active:
			continue
		var sprite: Sprite2D = item.sprite
		var size: float = item.size
		if not item.landed:
			item.speed = float(item.speed) + gravity * delta
			sprite.global_position.y += float(item.speed) * delta
			if sprite.global_position.y >= float(item.ground_y):
				sprite.global_position.y = item.ground_y
				item.landed = true
				item.age = 0.0
				_sparkle(item, true)
				item.next_steam = _rng.randf_range(0.0, steam_interval.x)
			continue
		item.age = float(item.age) + delta
		var age: float = item.age
		# Squash on landing, springing back.
		if steam != null and texture != null and age < steam_time and age >= float(item.next_steam):
			item.next_steam = age + _rng.randf_range(steam_interval.x, steam_interval.y)
			if _on_screen(sprite.global_position):
				var top: Vector2 = sprite.global_position - Vector2(0.0, (texture.get_height() - sink) * size * 0.8)
				steam.puff_steam(top, sprite.z_index + 1, 1.0 - smoothstep(0.5, 1.0, age / steam_time))
		var squash: float = land_squash * (1.0 - smoothstep(0.0, settle_time, age)) * cos(age / settle_time * PI * 0.5)
		sprite.scale = Vector2(size * (1.0 + squash * 0.6), size * (1.0 - squash))
		if age > lifetime:
			var fade: float = (age - lifetime) / maxf(fade_time, 0.01)
			sprite.modulate.a = 1.0 - fade
			_sparkle(item, false)  # (fading away: no longer worth a hint)
			if fade >= 1.0:
				item.active = false
				sprite.visible = false


## Starts or stops [param item]'s sparkles (if it has them).
func _sparkle(item: Dictionary, on: bool) -> void:
	var glints: LootSparkles = item.get("sparkles")
	if glints != null:
		glints.set_on(on)


func _on_screen(point: Vector2) -> bool:
	var screen_point: Vector2 = get_canvas_transform() * point
	return get_viewport_rect().grow(64.0).has_point(screen_point)
