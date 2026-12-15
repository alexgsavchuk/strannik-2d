class_name SkyClouds
extends Node2D
## Faint painted clouds drifting across the sky, behind the world.
## Lives on the sky's CanvasLayer (screen space), drawn after the sky. Clouds come in from
## the upwind edge at random intervals, cross the screen and are reused (a small pool).
## They shift a little against the camera (they are nearer than the sky and stars), are
## softly blurred (cloud_blur.gdshader) and take the world tint, so they darken at night,
## where they are also fainter. With a Weather, cloud cover sets how many there are, how
## much they show and how grey they are. The same script draws the faint foreground clouds
## (a second instance on a layer over the world).

const BLUR_SHADER: Shader = preload("res://assets/shaders/cloud_blur.gdshader")

@export var textures: Array[Texture2D] = []
@export var camera: Camera2D
## Optional: clouds drift the way the wind blows, faster in a strong wind.
@export var wind: Wind
## Its color tints the clouds (raised to tint_power, so night clouds are darker still).
@export var world_tint: CanvasModulate
@export var tint_power: float = 2.0
## Optional: cover sets the number of clouds (count_by_cover), their opacity and greyness.
@export var weather: Weather

@export_group("Count")
## Most clouds in the sky at once (also the pool size).
@export_range(1, 24) var max_clouds: int = 9
## With a Weather: how many clouds to keep out at cover 0 and at cover 1 (at most
## max_clouds); a cloud is let in only while there are fewer.
@export var count_by_cover: Vector2 = Vector2(1.0, 16.0)
## Seconds between new clouds.
@export var interval: Vector2 = Vector2(4.0, 11.0)
## Clouds already on screen when the level starts.
@export var start_clouds: Vector2i = Vector2i(3, 5)

@export_group("Look")
## Scale of the painted cloud (about 1250–2300 px wide at 1); bigger ones count as nearer.
@export var scale_range: Vector2 = Vector2(0.3, 0.85)
## Opacity, far (small) to near (big), ± opacity_jitter, before day_opacity /
## night_opacity. The paintings are opaque white, so this is how much they show.
@export var opacity_range: Vector2 = Vector2(0.1, 0.26)
@export var opacity_jitter: float = 0.05
## Opacity multiplier in full daylight and at night (by the world tint's brightness), so
## clouds show more by day.
@export var day_opacity: float = 1.7
@export var night_opacity: float = 0.8
## Opacity multiplier at cover 0 and at cover 1.
@export var opacity_by_cover: Vector2 = Vector2(0.9, 1.6)
## How much darker (greyer) clouds get at full cover and in a downpour.
@export_range(0.0, 1.0) var cover_darken: float = 0.3
@export_range(0.0, 1.0) var rain_darken: float = 0.25
## Softening (screen px) of the clouds' edges and detail.
@export_range(0.0, 12.0) var blur: float = 3.0:
	set(value):
		blur = value
		if _material:
			_material.set_shader_parameter(&"blur", blur)
## Height of the cloud's centre, as a share of the screen height from the top.
@export var height_range: Vector2 = Vector2(0.06, 0.42)
## Seconds to fade in after entering and out before leaving the screen.
@export var fade_time: float = 5.0

@export_group("Motion")
## Drift speed (px/s) in a wind of force 1 (a gale), far to near: a cloud moves at this ×
## the wind's force (Wind.get_force), so it speeds up and slows down with the wind, and
## nearer clouds always move faster. Times a small per-cloud factor in speed_spread.
@export var speed_range: Vector2 = Vector2(24.0, 110.0)
@export var speed_spread: Vector2 = Vector2(0.9, 1.1)
## Force used when the wind is weaker than this (or there is no Wind), so clouds never
## stop dead in still air.
@export var calm_force: float = 0.06
## Way clouds drift in still air or without a Wind: 1 right, -1 left.
@export var calm_direction: float = 1.0
## Share of the camera's movement (both ways) the clouds shift against it, far to near.
## The sky and stars don't move at all, so this sets them apart from it.
@export var parallax_range: Vector2 = Vector2(0.03, 0.08)
## Each cloud's speed swells and eases off by this share over 12–40 s, so they don't
## look locked together (small enough that nearer clouds still outpace farther ones).
@export var speed_wobble: float = 0.12
## Bring new clouds in from the side they are flowing in from on screen, counting the
## camera's movement (their drift minus their parallax shift), not just upwind. For a
## camera that can outrun the clouds (Nav), so clouds keep coming whichever way it goes.
@export var follow_flow: bool = false


class _Cloud:
	var sprite: Sprite2D
	var active: bool = false
	var nearness: float = 0.0
	var speed: float = 0.0
	var parallax: float = 0.0
	var opacity: float = 0.0
	var fade: float = 0.0
	var wobble_rate: float = 0.0
	var wobble_phase: float = 0.0


var _clouds: Array[_Cloud] = []
var _material: ShaderMaterial
var _timer: float = 0.0
var _last_camera: Vector2 = Vector2.ZERO
var _has_camera_position: bool = false
var _last_texture: int = -1
var _flow: float = 0.0  # how the clouds move across the screen (px/s, + right), smoothed


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = BLUR_SHADER
	_material.set_shader_parameter(&"blur", blur)
	for i: int in max_clouds:
		var cloud: _Cloud = _Cloud.new()
		cloud.sprite = Sprite2D.new()
		cloud.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cloud.sprite.material = _material
		cloud.sprite.visible = false
		add_child(cloud.sprite)
		_clouds.append(cloud)
	var count: int = randi_range(start_clouds.x, start_clouds.y)
	if weather:
		count = mini(count, _target_count())
	for i: int in mini(count, max_clouds):
		_spawn(true)
	_timer = randf_range(interval.x, interval.y)


func _process(delta: float) -> void:
	if textures.is_empty():
		return
	var screen: Vector2 = get_viewport_rect().size
	var direction: float = _direction()
	var strength: float = maxf(absf(wind.get_force()) if wind else 0.0, calm_force)
	var camera_shift: Vector2 = _camera_shift()
	if delta > 0.0:
		var drift: float = direction * lerpf(speed_range.x, speed_range.y, 0.5) * strength
		var flow: float = drift - camera_shift.x / delta * lerpf(parallax_range.x, parallax_range.y, 0.5)
		_flow = lerpf(_flow, flow, 1.0 - exp(-3.0 * delta))
	var way: float = (signf(_flow) if _flow != 0.0 else direction) if follow_flow else direction
	var color: Color = _tint()
	var daylight: float = _daylight()
	var cover: float = weather.get_cover() if weather else 0.5
	var rain: float = weather.get_rain() if weather else 0.0
	var cover_opacity: float = lerpf(opacity_by_cover.x, opacity_by_cover.y, cover) if weather else 1.0
	var darken: float = (1.0 - cover_darken * cover) * (1.0 - rain_darken * rain) if weather else 1.0
	color = Color(color.r * darken, color.g * darken, color.b * darken)

	_timer -= delta
	if _timer <= 0.0:
		var target: int = _target_count()
		var active: int = 0
		for cloud: _Cloud in _clouds:
			active += int(cloud.active)
		# Fill in faster the further short of the target it is.
		_timer = randf_range(interval.x, interval.y) / (1.0 + maxf(target - active - 1, 0) * 0.5)
		if active < target:
			_spawn(false)

	for cloud: _Cloud in _clouds:
		if not cloud.active:
			continue
		var sprite: Sprite2D = cloud.sprite
		cloud.wobble_phase += cloud.wobble_rate * delta
		var speed: float = cloud.speed * strength * (1.0 + speed_wobble * sin(cloud.wobble_phase))
		sprite.position.x += direction * speed * delta
		sprite.position -= camera_shift * cloud.parallax
		var half: float = _half_width(sprite)
		# Gone past either edge (the wind turned, or the camera moved): reuse it.
		if sprite.position.x - half > screen.x + 2.0 or sprite.position.x + half < -2.0:
			cloud.active = false
			sprite.visible = false
			continue
		cloud.fade = minf(cloud.fade + delta / fade_time, 1.0)
		# Fade out on the way off screen: by how far its centre is past the downwind edge.
		var past: float = (sprite.position.x - screen.x) if way > 0.0 else -sprite.position.x
		var leaving: float = 1.0 - clampf(past / half, 0.0, 1.0)
		var alpha: float = clampf(cloud.opacity * lerpf(night_opacity, day_opacity, daylight) * cover_opacity, 0.0, 1.0) \
				* smoothstep(0.0, 1.0, cloud.fade) * leaving
		sprite.modulate = Color(color.r, color.g, color.b, alpha)


## Clears the sky and lays start_clouds across it at once (e.g. a scene shown suddenly:
## Nav).
func fill() -> void:
	for cloud: _Cloud in _clouds:
		cloud.active = false
		cloud.sprite.visible = false
	for i: int in mini(randi_range(start_clouds.x, start_clouds.y), max_clouds):
		_spawn(true)
	_timer = randf_range(interval.x, interval.y)
	_has_camera_position = false


## Starts a free cloud: off screen upwind, or (on_screen) anywhere across the sky.
func _spawn(on_screen: bool) -> void:
	var cloud: _Cloud = null
	for candidate: _Cloud in _clouds:
		if not candidate.active:
			cloud = candidate
			break
	if cloud == null or textures.is_empty():
		return
	var screen: Vector2 = get_viewport_rect().size
	var sprite: Sprite2D = cloud.sprite
	sprite.texture = textures[_pick_texture()]
	cloud.nearness = randf()
	var size: float = lerpf(scale_range.x, scale_range.y, cloud.nearness) * randf_range(0.9, 1.1)
	sprite.scale = Vector2(size * randf_range(0.9, 1.15), size)
	sprite.flip_h = randf() < 0.5
	cloud.speed = lerpf(speed_range.x, speed_range.y, cloud.nearness) \
			* randf_range(speed_spread.x, speed_spread.y)
	cloud.parallax = lerpf(parallax_range.x, parallax_range.y, cloud.nearness)
	cloud.opacity = clampf(lerpf(opacity_range.x, opacity_range.y, cloud.nearness)
			+ randf_range(-opacity_jitter, opacity_jitter), 0.02, 1.0)
	cloud.wobble_rate = TAU / randf_range(12.0, 40.0)
	cloud.wobble_phase = randf() * TAU
	# Nearer (bigger) clouds draw over farther ones.
	sprite.z_index = int(cloud.nearness * 10.0)
	var half: float = _half_width(sprite)
	var y: float = randf_range(height_range.x, height_range.y) * screen.y
	if on_screen:
		sprite.position = Vector2(randf_range(0.0, screen.x), y)
		cloud.fade = randf_range(0.3, 1.0)
	else:
		var from_left: bool = _direction() > 0.0
		if follow_flow and _flow != 0.0:
			from_left = _flow > 0.0
		var x: float = -half if from_left else screen.x + half
		sprite.position = Vector2(x, y)
		cloud.fade = 0.0
	sprite.modulate.a = 0.0
	sprite.visible = true
	cloud.active = true


## How many clouds to keep out: by cover with a Weather, else max_clouds.
func _target_count() -> int:
	if weather == null:
		return max_clouds
	var count: float = lerpf(count_by_cover.x, count_by_cover.y, weather.get_cover())
	# A fraction is a chance of one more.
	return mini(int(count) + int(randf() < fmod(count, 1.0)), max_clouds)


## A random texture, never the one picked last.
func _pick_texture() -> int:
	var index: int = randi() % textures.size()
	if textures.size() > 1 and index == _last_texture:
		index = (index + 1 + randi() % (textures.size() - 1)) % textures.size()
	_last_texture = index
	return index


func _direction() -> float:
	if wind and absf(wind.get_force()) > 0.01:
		return signf(wind.get_force())
	return signf(calm_direction) if calm_direction != 0.0 else 1.0


## How far (screen px) the camera moved since last frame.
func _camera_shift() -> Vector2:
	if camera == null:
		return Vector2.ZERO
	var at: Vector2 = camera.get_screen_center_position()
	var shift: Vector2 = Vector2.ZERO
	if _has_camera_position:
		shift = (at - _last_camera) * camera.zoom
	_last_camera = at
	_has_camera_position = true
	# A teleport (new world, respawn) shouldn't fling the clouds.
	return shift if shift.length() < 400.0 else Vector2.ZERO


func _tint() -> Color:
	if world_tint == null:
		return Color.WHITE
	var tint: Color = world_tint.color
	return Color(pow(tint.r, tint_power), pow(tint.g, tint_power), pow(tint.b, tint_power))


## 1 in full daylight, 0 at night, by the world tint's brightness (about 0.96 by day,
## 0.62 at night).
func _daylight() -> float:
	if world_tint == null:
		return 1.0
	return smoothstep(0.64, 0.92, world_tint.color.get_luminance())


func _half_width(sprite: Sprite2D) -> float:
	return sprite.texture.get_width() * absf(sprite.scale.x) * 0.5
