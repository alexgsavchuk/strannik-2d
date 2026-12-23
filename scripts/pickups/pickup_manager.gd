class_name PickupManager
extends Node2D
## Spawns, animates and collects pickups (gold coins, later gems). Everything it shows is
## pooled: pickups, the sparks they burst into, and the optional popups.
##
## A pickup is collected instantly when it overlaps the [member collector] (the player):
## it bursts into sparks, shows its popup if it has one, and emits [signal collected].
##
## Each time a pickup comes to rest it checks the ground under its center
## ([GroundProbe], the rule for everything dropped); if the ground is lower (it was placed
## or hopped past an edge), it falls there.

## [param at]: where it was (global), for effects over it.
signal collected(definition: PickupDefinition, amount: int, at: Vector2)

## The node that collects pickups (its origin at its feet).
@export var collector: Node2D
## Collection box around the collector: center offset from its feet, and half size (px).
@export var collect_offset: Vector2 = Vector2(0.0, -75.0)
@export var collect_extents: Vector2 = Vector2(34.0, 92.0)
## Draw order of sparks and popups above the pickup they came from.
@export var effect_z_above: int = 200
## See [method wake_near].
@export var awake_distance: float = 5000.0
## Optional: (definition: PickupDefinition) -> bool. A pickup the collector touches is
## left lying when this returns false (e.g. a heart while his health is full).
var can_collect: Callable
@export_group("Ground")
## Physics layers pickups rest on.
@export_flags_2d_physics var ground_mask: int = 1
## How far (px) below its rest point the ground may be before it falls, and the
## longest drop searched.
@export var ground_tolerance: float = 3.0
@export var max_drop: float = 4000.0
## Draw order above the surface it falls onto (that surface's "stand_z" metadata).
@export var surface_z_offset: int = 5
## Seconds after spawning before the first check, so a freshly built world's
## collision is in place.
@export var ground_check_delay: float = 0.2
## A rest point found inside solid ground (not one-way tops such as crates and mesas) is
## raised to the surface above it, searched up to max_raise px.
@export var max_raise: float = 320.0
## A falling pickup lands on a one-way top (a crate) at its own depth found between up to
## this far (px) above where it is drawn and its rest point (it moves at most this far a
## tick), rather than dropping through it.
@export var top_catch_reach: float = 24.0
@export_group("Popup")
@export var popup_rise: float = 46.0
@export var popup_time: float = 0.85
@export var popup_font_size: int = 18

var _pickups: Array[Pickup] = []
## Released pickups, ready for reuse.
var _free: Array[Pickup] = []
var _sparks: Array[Dictionary] = []  # {sprite, kind, velocity, age, life, size, spin, gravity, alpha}
var _lights: Array[Dictionary] = []  # {light, age, life, energy}
var _popups: Array[Dictionary] = []  # {label, origin, age}
var _rng := RandomNumberGenerator.new()
var _sounds: SoundPool


func _ready() -> void:
	_rng.randomize()
	_sounds = SoundPool.new()
	_sounds.name = "Sounds"
	add_child(_sounds)


## Puts a pickup at rest on [param rest_point] (a point on the ground), drawn at [param draw_z].
func spawn(definition: PickupDefinition, rest_point: Vector2, draw_z: int = 0) -> Pickup:
	var pickup: Pickup = null
	while pickup == null and not _free.is_empty():
		var candidate: Pickup = _free.pop_back()
		if not candidate.active:
			pickup = candidate
	if pickup == null:
		pickup = Pickup.new()
		add_child(pickup)
		_pickups.append(pickup)
	pickup.setup(definition, rest_point, draw_z, _rng.randi())
	return pickup


## Removes every pickup lying in the world (e.g. before a new world is built).
func clear() -> void:
	for pickup: Pickup in _pickups:
		if pickup.active:
			pickup.release()
			_free.append(pickup)


## Takes away every pickup resting between global x [param left] and [param right] (a
## segment unloading) and returns the lasting ones (no lifetime: coins, not hearts), each
## {definition, point (its rest point), z}, to [method spawn] again later.
func take_between(left: float, right: float) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	for pickup: Pickup in _pickups:
		if not pickup.active:
			continue
		var point: Vector2 = pickup.get_rest_point()
		if point.x < left or point.x >= right:
			continue
		if pickup.definition.lifetime <= 0.0:
			kept.append({"definition": pickup.definition, "point": point, "z": pickup.z_index})
		pickup.release()
		_free.append(pickup)
	return kept


func get_active_count() -> int:
	var count: int = 0
	for pickup: Pickup in _pickups:
		count += 1 if pickup.active else 0
	return count


## A jolt through the ground at [param at] (a stomp): pickups within [param radius] px
## sideways and [param height] px up or down jump up at up to [param speed] px/s (less the
## farther they are).
func bump(at: Vector2, radius: float, height: float, speed: float) -> void:
	for pickup: Pickup in _pickups:
		if not (pickup.active and pickup.visible):
			continue
		var offset: Vector2 = pickup.get_rest_point() - at
		if absf(offset.x) > radius or absf(offset.y) > height:
			continue
		var near: float = 1.0 - absf(offset.x) / maxf(radius, 1.0)
		pickup.kick(speed * lerpf(0.35, 1.0, near) * _rng.randf_range(0.85, 1.15))


## Pickups farther than awake_distance (px along x) from [param x] (global) are hidden and
## not animated (their light off), so an endless world's far segments cost nothing.
func wake_near(x: float) -> void:
	for pickup: Pickup in _pickups:
		if pickup.active:
			pickup.visible = absf(pickup.global_position.x - x) < awake_distance


func _process(delta: float) -> void:
	for pickup: Pickup in _pickups:
		if pickup.active and pickup.visible:
			pickup.tick(delta)
			if pickup.is_expired():
				pickup.release()
				_free.append(pickup)
				continue
			if pickup.landed_speed > 0.0:
				_play_land_sound(pickup)
				pickup.landed_speed = 0.0
	_update_sparks(delta)
	_update_lights(delta)
	_update_popups(delta)


func _physics_process(_delta: float) -> void:
	_check_ground()
	if collector == null:
		return
	var box := Rect2(collector.global_position + collect_offset - collect_extents, collect_extents * 2.0)
	for pickup: Pickup in _pickups:
		if pickup.active and pickup.collectable and box.has_point(pickup.get_visual_position()) \
				and (not can_collect.is_valid() or bool(can_collect.call(pickup.definition))):
			_collect(pickup)


## Lets resting pickups with nothing under their center fall to the ground below; popped
## ones are checked every tick while they come down, so they never land in the air first.
func _check_ground() -> void:
	var space: PhysicsDirectSpaceState2D = null
	var exclude: Array[RID] = []
	for pickup: Pickup in _pickups:
		var falling: bool = pickup.active and pickup.is_falling_from_pop()
		if not falling and not (pickup.active and pickup.needs_ground_check and pickup.is_resting()) \
				or pickup.get_age() < ground_check_delay:
			continue
		pickup.needs_ground_check = false
		if space == null:
			space = get_world_2d().direct_space_state
			if collector is CollisionObject2D:
				exclude.append((collector as CollisionObject2D).get_rid())
		var rest: Vector2 = pickup.get_rest_point()
		if _unbury(space, pickup, rest, exclude):
			continue
		if falling and _catch_on_top(space, pickup, rest, exclude):
			continue
		var hit: Dictionary = GroundProbe.below(space, rest - Vector2(0.0, 6.0), max_drop + 6.0, ground_mask, exclude)
		if hit.is_empty() or (hit.position as Vector2).y <= rest.y + ground_tolerance:
			continue
		pickup.drop_to((hit.position as Vector2).y)
		pickup.z_index = int(hit.stand_z) + surface_z_offset


## If [param rest] (the pickup's rest point) is inside solid ground, raises the pickup to
## the surface above it and returns true (see max_raise).
func _unbury(space: PhysicsDirectSpaceState2D, pickup: Pickup, rest: Vector2, exclude: Array[RID]) -> bool:
	var probe: Vector2 = rest - Vector2(0.0, ground_tolerance + 1.0)
	if not _in_solid(space, probe, exclude):
		return false
	# Up out of the ground, then down on to its surface.
	var top: Vector2 = probe
	var clear: bool = false
	while rest.y - top.y < max_raise:
		top.y -= 16.0
		if not _in_solid(space, top, exclude):
			clear = true
			break
	if not clear:
		return false  # (deep in rock: leave it)
	var hit: Dictionary = GroundProbe.below(space, top, rest.y - top.y, ground_mask, exclude)
	if hit.is_empty():
		return false
	pickup.raise_to((hit.position as Vector2).y)
	pickup.z_index = int(hit.stand_z) + surface_z_offset
	pickup.needs_ground_check = true
	return true


## A popped pickup coming down from above a one-way top (a crate) at its own depth, between
## it and its rest point, lands on that top instead of dropping through it. Returns true if
## it did.
func _catch_on_top(space: PhysicsDirectSpaceState2D, pickup: Pickup, rest: Vector2, exclude: Array[RID]) -> bool:
	var bottom: float = pickup.get_visual_position().y + pickup.definition.rest_height  # (where it is drawn)
	if bottom >= rest.y - ground_tolerance:
		return false
	var from := Vector2(rest.x, bottom - top_catch_reach)
	var query := PhysicsRayQueryParameters2D.create(from, Vector2(rest.x, rest.y - ground_tolerance), ground_mask, exclude)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var other: CollisionObject2D = hit.collider as CollisionObject2D
	if other == null or not GroundProbe.is_one_way(other, int(hit.shape)):
		return false
	var depth: int = int(other.get_meta(&"stand_z", 0))
	if depth + surface_z_offset != pickup.z_index:
		return false  # (a top at another depth: it passes in front of or behind it)
	pickup.raise_to((hit.position as Vector2).y)
	pickup.needs_ground_check = true
	return true


## Whether [param point] is inside solid ground (one-way tops don't count).
func _in_solid(space: PhysicsDirectSpaceState2D, point: Vector2, exclude: Array[RID]) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = ground_mask
	query.exclude = exclude
	for hit: Dictionary in space.intersect_point(query, 8):
		var other: CollisionObject2D = hit.collider as CollisionObject2D
		if other != null and not GroundProbe.is_one_way(other, int(hit.shape)):
			return true
	return false


func _collect(pickup: Pickup) -> void:
	var definition: PickupDefinition = pickup.definition
	var at: Vector2 = pickup.get_visual_position()
	var draw_z: int = pickup.z_index + effect_z_above
	pickup.release()
	_free.append(pickup)
	_burst(definition, at, draw_z)
	_show_popup(definition, at, draw_z)
	_sounds.play(definition.collect_sound, at, definition.collect_volume_db,
		_rng.randf_range(definition.sound_pitch.x, definition.sound_pitch.y))
	collected.emit(definition, definition.amount, at)


## A soft sound when a pickup on screen lands from a hop: full land_volume_db for a hard
## landing (the biggest hops, 300 px/s), quieter for smaller ones.
func _play_land_sound(pickup: Pickup) -> void:
	var definition: PickupDefinition = pickup.definition
	if definition.land_sound == null or pickup.landed_speed < definition.land_min_speed:
		return
	var screen_point: Vector2 = get_canvas_transform() * pickup.get_visual_position()
	if not get_viewport_rect().grow(-8.0).has_point(screen_point):
		return
	var loudness: float = clampf(pickup.landed_speed / 300.0, 0.15, 1.0)
	_sounds.play(definition.land_sound, pickup.get_visual_position(),
		definition.land_volume_db + linear_to_db(loudness),
		_rng.randf_range(definition.sound_pitch.x, definition.sound_pitch.y))


# --- Sparks --------------------------------------------------------------------

enum Kind { SPARK, FLASH, GLOW }


func _burst(definition: PickupDefinition, at: Vector2, draw_z: int) -> void:
	# A soft gold bloom and a brief light, then the flash, then the little sparks.
	if definition.collect_glow_color.a > 0.0:
		var glow: Dictionary = _spawn_spark(Pickup.gaussian_texture(), at, Vector2.ZERO, definition.collect_glow_time,
			definition.collect_glow_radius * 2.0 / 128.0, draw_z - 1, Kind.GLOW)
		var color: Color = definition.collect_glow_color
		(glow.sprite as Sprite2D).self_modulate = Color(color.r, color.g, color.b, 1.0)
		glow.alpha = color.a
	if definition.collect_light_energy > 0.0:
		_flash_light(at, definition.light_color, definition.collect_light_energy, definition.collect_light_radius,
			definition.collect_glow_time)
	if definition.collect_flash != null:
		var flash: Dictionary = _spawn_spark(definition.collect_flash, at, Vector2.ZERO, definition.collect_flash_time,
			definition.collect_flash_scale, draw_z, Kind.FLASH)
		(flash.sprite as Sprite2D).rotation = _rng.randf() * TAU
		(flash.sprite as Sprite2D).self_modulate = definition.collect_flash_color
		flash.spin = _rng.randf_range(definition.collect_flash_spin.x, definition.collect_flash_spin.y) \
			* (1.0 if _rng.randf() < 0.5 else -1.0)
	if definition.collect_spark == null:
		return
	for i: int in definition.collect_sparks:
		# Mostly upward, so they arc out and fall.
		var angle: float = -PI * 0.5 + _rng.randf_range(-1.2, 1.2)
		var speed: float = _rng.randf_range(definition.collect_spark_speed.x, definition.collect_spark_speed.y)
		var spark: Dictionary = _spawn_spark(definition.collect_spark, at, Vector2.from_angle(angle) * speed,
			_rng.randf_range(definition.collect_spark_time.x, definition.collect_spark_time.y),
			_rng.randf_range(definition.collect_spark_scale.x, definition.collect_spark_scale.y), draw_z, Kind.SPARK)
		spark.gravity = definition.collect_spark_gravity
		(spark.sprite as Sprite2D).self_modulate = definition.collect_spark_color


func _spawn_spark(texture: Texture2D, at: Vector2, velocity: Vector2, life: float, size: float,
		draw_z: int, kind: Kind) -> Dictionary:
	var spark: Dictionary = {}
	for candidate: Dictionary in _sparks:
		if not (candidate.sprite as Sprite2D).visible:
			spark = candidate
			break
	if spark.is_empty():
		var sprite := Sprite2D.new()
		sprite.material = NightGlow.material()  # (the burst is as bright at night)
		add_child(sprite)
		spark = {"sprite": sprite}
		_sparks.append(spark)
	var sprite: Sprite2D = spark.sprite
	sprite.texture = texture
	sprite.global_position = at
	sprite.rotation = 0.0
	sprite.self_modulate = Color.WHITE
	sprite.z_index = draw_z
	sprite.visible = true
	spark.kind = kind
	spark.velocity = velocity
	spark.age = 0.0
	spark.life = life
	spark.size = size
	spark.spin = 0.0
	spark.gravity = 0.0
	spark.alpha = 1.0
	_pose_spark(spark, 0.0)
	return spark


func _update_sparks(delta: float) -> void:
	for spark: Dictionary in _sparks:
		var sprite: Sprite2D = spark.sprite
		if not sprite.visible:
			continue
		spark.age += delta
		var t: float = spark.age / spark.life
		if t >= 1.0:
			sprite.visible = false
			continue
		if spark.kind == Kind.SPARK:
			var velocity: Vector2 = (spark.velocity as Vector2) * exp(-1.5 * delta) + Vector2(0.0, float(spark.gravity) * delta)
			spark.velocity = velocity
			sprite.position += velocity * delta
		else:
			sprite.rotation += float(spark.spin) * delta
		_pose_spark(spark, t)


func _pose_spark(spark: Dictionary, t: float) -> void:
	var sprite: Sprite2D = spark.sprite
	var size: float = spark.size
	match spark.kind:
		Kind.FLASH:
			# Pops open and fades fast, spinning.
			sprite.scale = Vector2.ONE * size * lerpf(0.55, 1.0, minf(t * 3.0, 1.0))
			sprite.modulate.a = 1.0 - smoothstep(0.25, 1.0, t)
		Kind.GLOW:
			# Blooms out quickly and fades.
			sprite.scale = Vector2.ONE * size * lerpf(0.5, 1.2, 1.0 - pow(1.0 - t, 3.0))
			sprite.modulate.a = float(spark.alpha) * minf(t / 0.12, 1.0) * (1.0 - smoothstep(0.2, 1.0, t))
		Kind.SPARK:
			# Stretched a little along the flight, shrinking and fading at the end.
			var velocity: Vector2 = spark.velocity
			sprite.rotation = velocity.angle()
			var stretch: float = 1.0 + clampf(velocity.length() / 250.0, 0.0, 0.8)
			sprite.scale = Vector2(stretch, 1.0) * size * lerpf(1.0, 0.6, t)
			sprite.modulate.a = 1.0 - smoothstep(0.55, 1.0, t)


func _flash_light(at: Vector2, color: Color, energy: float, radius: float, life: float) -> void:
	var entry: Dictionary = {}
	for candidate: Dictionary in _lights:
		if not (candidate.light as PointLight2D).enabled:
			entry = candidate
			break
	if entry.is_empty():
		var light := PointLight2D.new()
		light.texture = Pickup.gaussian_texture()
		add_child(light)
		entry = {"light": light}
		_lights.append(entry)
	var light: PointLight2D = entry.light
	light.global_position = at
	light.color = color
	light.texture_scale = radius * 2.0 / light.texture.get_width()
	light.energy = energy
	light.enabled = true
	entry.age = 0.0
	entry.life = life
	entry.energy = energy


func _update_lights(delta: float) -> void:
	for entry: Dictionary in _lights:
		var light: PointLight2D = entry.light
		if not light.enabled:
			continue
		entry.age += delta
		var t: float = entry.age / entry.life
		if t >= 1.0:
			light.enabled = false
			continue
		light.energy = float(entry.energy) * minf(t / 0.1, 1.0) * (1.0 - smoothstep(0.15, 1.0, t))


# --- Popups --------------------------------------------------------------------

func _show_popup(definition: PickupDefinition, at: Vector2, draw_z: int) -> void:
	if definition.popup_text.is_empty():
		return
	var popup: Dictionary = {}
	for candidate: Dictionary in _popups:
		if not (candidate.label as Label).visible:
			popup = candidate
			break
	if popup.is_empty():
		var label := Label.new()
		label.add_theme_font_size_override(&"font_size", popup_font_size)
		label.add_theme_constant_override(&"outline_size", 5)
		label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.05, 0.02))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		popup = {"label": label}
		_popups.append(popup)
	var label: Label = popup.label
	label.text = definition.popup_text % definition.amount if definition.popup_text.contains("%d") else definition.popup_text
	label.add_theme_color_override(&"font_color", definition.popup_color)
	label.reset_size()
	label.z_index = draw_z + 1
	label.visible = true
	popup.origin = at - Vector2(label.size.x * 0.5, label.size.y + 34.0)
	popup.age = 0.0
	label.position = popup.origin


func _update_popups(delta: float) -> void:
	for popup: Dictionary in _popups:
		var label: Label = popup.label
		if not label.visible:
			continue
		popup.age += delta
		var t: float = popup.age / popup_time
		if t >= 1.0:
			label.visible = false
			continue
		label.position = (popup.origin as Vector2) + Vector2(0.0, -popup_rise * (1.0 - pow(1.0 - t, 2.0)))
		label.modulate.a = 1.0 - smoothstep(0.55, 1.0, t)
