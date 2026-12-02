class_name Atmosphere
extends Node
## Draws the time of day: blends the sky, tints the world, moves and colors the sun.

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

## Everything drawn with sky_common.gdshaderinc.
var _sky_users: Array[ShaderMaterial] = []


func _ready() -> void:
	# After the camera, so the light uses this frame's view.
	process_priority = 100
	add_sky_users([sky.material as ShaderMaterial, flare.material as ShaderMaterial])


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
	var visibility: float = _sun_visibility(day_progress)
	var sun_position: Vector2 = cycle.get_sun_position(day_progress)

	var tint: Color = from.world_tint.lerp(to.world_tint, weight)
	world_tint.color = tint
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
		&"flare_strength": flare_strength,
	}
	# Materials ignore the parameters their shader doesn't have.
	for material: ShaderMaterial in _sky_users:
		for parameter: StringName in parameters:
			material.set_shader_parameter(parameter, parameters[parameter])
	flare.visible = visibility > 0.0 and flare_strength > 0.0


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
