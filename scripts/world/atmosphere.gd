class_name Atmosphere
extends Node
## Draws the time of day: blends the sky, tints the world, moves and colors the sun, and
## by night moves the moon along the sun's path.

@export var day_night: DayNight
@export var cycle: SkyCycle
@export var sky: ColorRect
@export var world_tint: CanvasModulate
@export var sun_light: PointLight2D
## Width of the sun's light, in screen widths.
@export_range(0.5, 6.0) var sun_light_width: float = 2.0

## Full-screen lens flare, drawn over the world.
@export var flare: ColorRect
## Strength of the flare, the bokeh and the sun's rays.
@export_range(0.0, 2.0) var flare_strength: float = 0.1
## The moon's picture and colour (sky.gdshader draws it; its size, brightness and glow are
## on the sky material).
@export var moon_texture: Texture2D = preload("res://assets/sky/moon.png")
@export var moon_color: Color = Color(0.88, 0.91, 1.0)
## Chance a night has a halo round the moon (rolled at each sunset), and its strength then.
@export_range(0.0, 1.0) var moon_halo_chance: float = 0.6
@export var moon_halo_strength: Vector2 = Vector2(0.5, 1.0)
## The moon's diffused glow (sky.gdshader moon_diffuse) in a clear sky and under full
## cover (where it still shows through, the disk hidden); halved in a downpour.
@export var moon_diffuse_clear: float = 0.2
@export var moon_diffuse_cloudy: float = 1.0
## How far (degrees) the moon turns its bottom toward the middle of the screen at the edges
## of its path (none at the middle), as it would tracking across the sky.
@export var moon_lean: float = 22.0

@export_group("Weather")
## Optional: clouds hide the sun, and grey and darken the sky and the world.
@export var weather: Weather
## The camera's colour filter (color_filter.gdshader): overcast weather lowers its
## weather_saturation.
@export var color_filter: CanvasItem
## How much of the sun shows at full cover (0 = none).
@export_range(0.0, 1.0) var overcast_sun: float = 0.04
## At full overcast: saturation multiplier of the whole picture, and how much the world tint
## is darkened and greyed.
@export_range(0.0, 1.0) var overcast_saturation: float = 0.75
@export_range(0.0, 1.0) var overcast_darken: float = 0.1
@export_range(0.0, 1.0) var overcast_grey: float = 0.3
## Extra darkening in a downpour.
@export_range(0.0, 1.0) var rain_darken: float = 0.06
@export_group("")

## Everything drawn with sky_common.gdshaderinc.
var _sky_users: Array[ShaderMaterial] = []
## Average color of each sky background (texture -> Color), worked out once.
var _averages: Dictionary = {}
var _sky_color: Color = Color(0.5, 0.5, 0.55)
var _halo: float = 0.0  # tonight's moon halo (0: none)
var _was_night: bool = false


func _ready() -> void:
	# After the camera, so the light uses this frame's view.
	process_priority = 100
	add_sky_users([sky.material as ShaderMaterial, flare.material as ShaderMaterial])
	_roll_halo()


## Registers materials that need the sky's colors, such as hazed background layers.
func add_sky_users(materials: Array[ShaderMaterial]) -> void:
	_sky_users.append_array(materials)


func _process(_delta: float) -> void:
	var progress: float = day_night.get_progress()
	var index: int = cycle.find_index(progress)
	var from: SkyKeyframe = cycle.keyframes[index]
	var to: SkyKeyframe = cycle.keyframes[(index + 1) % cycle.keyframes.size()]
	var span: float = fposmod(to.progress - from.progress, 2.0)
	var weight: float = 0.0
	if span > 0.0:
		weight = smoothstep(0.0, 1.0, fposmod(progress - from.progress, 2.0) / span)

	var sun_color: Color = from.sun_color.lerp(to.sun_color, weight)
	# The night half continues the path below the horizon; just before sunrise it is slightly negative.
	var day_progress: float = progress - 2.0 if progress > 1.5 else progress
	var cover: float = weather.get_cover() if weather else 0.0
	var rain: float = weather.get_rain() if weather else 0.0
	# Sky overcast: from partly cloudy (0.3) up.
	var overcast: float = smoothstep(0.3, 1.0, cover)
	# The sun fades from a little cover and is all but gone when mostly cloudy.
	var sun_shown: float = lerpf(1.0, overcast_sun, smoothstep(0.15, 0.8, cover))
	var visibility: float = _sun_visibility(day_progress) * sun_shown
	var sun_position: Vector2 = cycle.get_sun_position(day_progress)
	# The moon: the sun's path over the night (0 at sunset, 1 at sunrise), fading like it
	# below the horizon, and hidden by clouds as much.
	var night_progress: float = progress - 1.0 if progress > 0.5 else progress + 1.0
	var moon_visibility: float = _sun_visibility(night_progress) * sun_shown
	var moon_up: float = _sun_visibility(night_progress)
	var moon_position: Vector2 = cycle.get_sun_position(night_progress)
	var moon_diffuse: float = moon_up * lerpf(moon_diffuse_clear, moon_diffuse_cloudy, smoothstep(0.2, 0.9, cover)) \
		* (1.0 - 0.5 * rain)
	var night: bool = progress >= 1.0
	if night and not _was_night:
		_roll_halo()  # each night has one or not
	_was_night = night
	# Stars: gone under clouds (from a little cover, none when mostly cloudy) and in rain.
	var star_visibility: float = (1.0 - smoothstep(0.15, 0.7, cover)) * (1.0 - smoothstep(0.0, 0.4, rain))

	var tint: Color = from.world_tint.lerp(to.world_tint, weight)
	tint = _overcast_tint(tint, overcast, rain)
	if color_filter and color_filter.material is ShaderMaterial:
		(color_filter.material as ShaderMaterial).set_shader_parameter(&"weather_saturation",
				lerpf(1.0, overcast_saturation, overcast))
	world_tint.color = tint
	# The sky's overall color now (for the minimap): the two backgrounds' averages, greyed
	# under clouds like the world.
	var sky_now: Color = _average_color(from.background).lerp(_average_color(to.background), weight)
	_sky_color = sky_now.lerp(Color(sky_now.get_luminance(), sky_now.get_luminance(), sky_now.get_luminance()), overcast * overcast_grey * 2.0).darkened(overcast * overcast_darken + rain * rain_darken)
	_update_sun_light(sun_position, sun_color, lerpf(from.sun_energy, to.sun_energy, weight) * visibility)
	var parameters: Dictionary[StringName, Variant] = {
		&"sky_a": from.background,
		&"sky_b": to.background,
		&"blend": weight,
		&"screen_size": sky.size,
		&"sun_position": sun_position,
		&"sun_color": sun_color,
		&"sun_visibility": visibility,
		&"world_tint": tint,
		&"star_amount": lerpf(from.star_amount, to.star_amount, weight),
		# How far below the horizon the sun is (0 day, 1 once it has fully set; clouds aside).
		&"night_amount": 1.0 - _sun_visibility(day_progress),
		&"moon_position": moon_position,
		&"moon_angle": deg_to_rad(moon_lean) * clampf((0.5 - moon_position.x) * 2.0, -1.0, 1.0),
		&"moon_visibility": moon_visibility,
		&"star_visibility": star_visibility,
		&"moon_color": moon_color,
		&"moon_texture": moon_texture,
		&"moon_halo": _halo,
		&"moon_diffuse": moon_diffuse,
		&"flare_strength": flare_strength,
		&"overcast": overcast,
	}
	# Materials ignore the parameters their shader doesn't have.
	for material: ShaderMaterial in _sky_users:
		for parameter: StringName in parameters:
			material.set_shader_parameter(parameter, parameters[parameter])
	flare.visible = visibility > 0.0 and flare_strength > 0.0


## Whether tonight has a moon halo, and how strong (moon_halo_chance, moon_halo_strength).
func _roll_halo() -> void:
	_halo = randf_range(moon_halo_strength.x, moon_halo_strength.y) if randf() < moon_halo_chance else 0.0


## The sky's overall color right now (its painted background, averaged, under the clouds).
func get_sky_color() -> Color:
	return _sky_color


## The tint the world is drawn with right now (time of day and clouds).
func get_world_tint() -> Color:
	return world_tint.color


func _average_color(texture: Texture2D) -> Color:
	if texture == null:
		return _sky_color
	if _averages.has(texture):
		return _averages[texture]
	var image: Image = texture.get_image()
	var average := Color(0.0, 0.0, 0.0)
	if image != null:
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(16, 16, Image.INTERPOLATE_BILINEAR)
		for y: int in 16:
			for x: int in 16:
				average += image.get_pixel(x, y) / 256.0
		average.a = 1.0
	_averages[texture] = average
	return average


## The world tint under clouds: greyer and darker.
func _overcast_tint(tint: Color, overcast: float, rain: float) -> Color:
	var grey: float = tint.get_luminance()
	var greyed: Color = tint.lerp(Color(grey, grey, grey * 1.04), overcast_grey * overcast)
	var darken: float = (1.0 - overcast_darken * overcast) * (1.0 - rain_darken * rain)
	return Color(greyed.r * darken, greyed.g * darken, greyed.b * darken, tint.a)


func _sun_visibility(day_progress: float) -> float:
	var outside: float = maxf(-day_progress, day_progress - 1.0)
	return 1.0 - smoothstep(0.0, cycle.sun_fade, outside)


## Keeps the light behind the sun on screen, whatever the camera position and zoom.
func _update_sun_light(screen_fraction: Vector2, color: Color, energy: float) -> void:
	sun_light.enabled = energy > 0.001
	if not sun_light.enabled:
		return
	var to_world: Transform2D = sun_light.get_canvas_transform().affine_inverse()
	sun_light.global_position = to_world * (screen_fraction * sky.size)
	var world_width: float = sky.size.x * to_world.get_scale().x * sun_light_width
	sun_light.texture_scale = world_width / sun_light.texture.get_width()
	sun_light.color = color
	sun_light.energy = energy
