class_name LevelUpEffect
extends Node2D
## A level-up on a character: it flashes white (a softer, longer hit flash), a warm golden
## light swells around it and fades (lighting the body and what's near, not tinting it), the
## whole screen takes on a gold hue meanwhile, a shimmering gold aura hangs around it a little
## longer (drawn just behind the body), and little white dots fade in, drift up off it and
## fade out. Follows the character. One reusable node; [method play] restarts it.

## Length (s) and strength (0..1) of the white flash.
@export var flash_length: float = 0.32
@export_range(0.0, 1.0) var flash_amount: float = 0.5
## The golden light (gaussian, like a coin's, much bigger) at the body's middle.
@export var light_color: Color = Color(1.0, 0.7, 0.28)
@export var light_energy: float = 1.4
@export var light_radius: float = 400.0
## The screen's gold hue at its peak (a full-screen wash, under the HUD), following the light.
@export var screen_tint: Color = Color(1.0, 0.78, 0.3, 0.13)
## Seconds: the light swelling in, holding, fading out.
@export var light_times: Vector3 = Vector3(0.15, 0.6, 1.3)
## Middle of the body (px above the feet).
@export var body_middle: float = 90.0

@export_group("Aura")
## The shimmering aura behind the body: its size (px, centred on the body's middle), peak
## strength, colour, and seconds fading in, holding, fading out.
@export var aura_size: Vector2 = Vector2(260.0, 360.0)
@export var aura_strength: float = 0.6
@export var aura_color: Color = Color(1.0, 0.78, 0.32)
@export var aura_times: Vector3 = Vector3(0.25, 1.6, 1.0)

@export_group("Rays")
## Gold sun rays turning behind him (Nav's release rays' texture, NavRealm.rays_texture):
## two layers turning opposite ways, out to rays_radius px, swelling and fading over
## rays_times (in, hold, out s), turning at rays_turn rad/s, slowing as they fade.
@export var rays_color: Color = Color(1.0, 0.8, 0.35)
@export var rays_radius: float = 380.0
@export_range(0.0, 1.0) var rays_alpha: float = 0.32
@export var rays_times: Vector3 = Vector3(0.15, 0.5, 1.1)
@export var rays_turn: float = 0.9

@export_group("Dots")
## Diameter (px) of the dots at scale 1, their size range and colour.
@export var dot_size: int = 8
@export var dot_scale: Vector2 = Vector2(0.3, 0.55)
@export var dot_color: Color = Color(1.0, 0.97, 0.88)
## The dots drifting up off the body: how many, for how long (s) they keep coming, and the
## area (px, around the body's middle) they start in.
@export var rise_count: int = 26
@export var rise_time: float = 1.3
@export var rise_area: Vector2 = Vector2(60.0, 150.0)

var _follow: Node2D
var _light: PointLight2D
var _tint: ColorRect
var _aura: ColorRect
var _aura_material: ShaderMaterial
var _rise: CPUParticles2D
var _rays: Array[Sprite2D] = []
var _age: float = INF
var _length: float = 0.0


func _ready() -> void:
	_light = PointLight2D.new()
	_light.texture = Pickup.gaussian_texture()
	_light.texture_scale = light_radius * 2.0 / _light.texture.get_width()
	_light.color = light_color
	_light.energy = 0.0
	_light.enabled = false
	_light.position = Vector2(0.0, -body_middle)
	add_child(_light)
	_aura_material = ShaderMaterial.new()
	_aura_material.shader = preload("res://assets/shaders/level_up_aura.gdshader")
	_aura_material.set_shader_parameter(&"tint", aura_color)
	_aura_material.set_shader_parameter(&"strength", 0.0)
	_aura = ColorRect.new()
	_aura.material = _aura_material
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura.size = aura_size
	_aura.position = Vector2(-aura_size.x * 0.5, -body_middle - aura_size.y * 0.5)
	_aura.z_index = -2  # just behind the body (this node draws just in front of it)
	_aura.visible = false
	add_child(_aura)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for wide: bool in ([false, true] if rays_alpha > 0.0 else []):
		var rays := Sprite2D.new()
		rays.texture = NavRealm.rays_texture(wide)
		rays.material = add
		rays.position = Vector2(0.0, -body_middle)
		rays.z_index = -3  # behind the aura and the body
		rays.visible = false
		add_child(rays)
		_rays.append(rays)
	_rise = CPUParticles2D.new()
	_rise.emitting = false
	_rise.amount = rise_count
	_rise.texture = _dot_texture()
	_rise.local_coords = false
	_rise.color = dot_color
	_rise.scale_amount_min = dot_scale.x
	_rise.scale_amount_max = dot_scale.y
	var fade := Gradient.new()  # fading in, then out
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1),
		Color(1, 1, 1, 0)])
	_rise.color_ramp = fade
	_rise.lifetime = 1.4
	_rise.position = Vector2(0.0, -body_middle)
	_rise.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rise.emission_rect_extents = rise_area * 0.5
	_rise.direction = Vector2.UP
	_rise.spread = 15.0
	_rise.gravity = Vector2(0.0, -40.0)
	_rise.initial_velocity_min = 20.0
	_rise.initial_velocity_max = 60.0
	add_child(_rise)
	var layer := CanvasLayer.new()
	layer.name = "GoldHue"
	layer.layer = 4  # over the world, under the HUD
	add_child(layer)
	_tint = ColorRect.new()
	_tint.color = Color(screen_tint, 0.0)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.visible = false
	layer.add_child(_tint)
	_length = maxf(maxf(maxf(light_times.x + light_times.y + light_times.z, rise_time + _rise.lifetime),
		aura_times.x + aura_times.y + aura_times.z), rays_times.x + rays_times.y + rays_times.z)
	set_process(false)


## A small, nearly hard-edged white disc.
func _dot_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.75, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = dot_size
	texture.height = dot_size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Plays on [param character] (a [PlayerController]): drawn just in front of its body.
func play(character: Node2D) -> void:
	_follow = character
	var rig: HumanoidRig = character.get(&"rig") as HumanoidRig
	if rig != null:
		rig.flash(flash_length, flash_amount)
	z_index = character.z_index + (rig.z_index if rig != null else 0) + RigPainter.RIG_Z + 1
	global_position = character.global_position
	_rise.restart()
	_rise.emitting = true
	_light.enabled = true
	_aura.visible = true
	for rays: Sprite2D in _rays:
		rays.rotation = randf() * TAU
		rays.visible = true
	_age = 0.0
	set_process(true)


func _process(delta: float) -> void:
	if is_instance_valid(_follow):
		global_position = _follow.global_position
	_age += delta
	var swell: float = _envelope(light_times)
	_aura_material.set_shader_parameter(&"strength", aura_strength * _envelope(aura_times))
	_light.energy = light_energy * swell
	_tint.color.a = screen_tint.a * swell
	_tint.visible = swell > 0.0 and screen_tint.a > 0.0
	var shine: float = _envelope(rays_times)
	var ray_size: float = rays_radius * 2.0 / float(NavRealm.RAYS_SIZE)
	for i: int in _rays.size():
		var rays: Sprite2D = _rays[i]
		var way: float = 1.0 if i == 0 else -0.6
		rays.rotation += rays_turn * way * lerpf(0.3, 1.0, shine) * delta
		rays.scale = Vector2.ONE * ray_size * (1.0 if i == 0 else 1.2) * lerpf(0.6, 1.0, minf(_age / maxf(rays_times.x + rays_times.y, 0.01), 1.0))
		rays.modulate = Color(rays_color, rays_alpha * shine * (1.0 if i == 0 else 0.7))
	if _age > rise_time:
		_rise.emitting = false
	if _age > _length:
		_light.enabled = false
		_tint.visible = false
		_aura.visible = false
		for rays: Sprite2D in _rays:
			rays.visible = false
		set_process(false)


## 0..1: swelling in over [param times].x s, holding for .y, fading out over .z.
func _envelope(times: Vector3) -> float:
	if _age < times.x:
		return smoothstep(0.0, times.x, _age)
	if _age < times.x + times.y:
		return 1.0
	return 1.0 - smoothstep(0.0, times.z, _age - times.x - times.y)
