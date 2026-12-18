class_name MountainBackdrop
extends ColorRect
## Far mountains behind the world, on the sky's layer (in front of the sky, behind the
## clouds): a painted picture tiled sideways (mountains.gdshader) that shifts a little
## against the camera (parallax), so it reads as very far away. Coloured like the world:
## the time of day and weather through the world tint, hazed into the sky behind it; the
## region's grade comes from the colour filter over everything. The level makes it and
## registers its material with Atmosphere (add_sky_users), which keeps the sky uniforms set.

const SHADER: Shader = preload("res://assets/shaders/mountains.gdshader")

@export var texture: Texture2D = preload("res://assets/sky/mountains.png")
@export var camera: Camera2D
## Share of the camera's movement (screen px) the mountains move with it: sideways and up
## and down. Small: they are far.
@export var parallax: Vector2 = Vector2(0.05, 0.04)
## The picture's height as a share of the screen's, and where its top sits (share of the
## screen height from the top) with the camera where it started.
@export var height_share: float = 1.0
@export var top_share: float = 0.04
## Most the mountains move up or down (share of the screen height) from top_share.
@export var max_rise: float = 0.15
## How far they fade into the sky (0: none), and how strongly they take the world's tint.
@export_range(0.0, 1.0) var haze: float = 0.25
@export var tint_power: float = 1.0
## Extra darkening at night: the picture's colours × this at full night (eased by the
## sky's star_amount, which Atmosphere sets).
@export_range(0.0, 1.0) var night_dim: float = 0.45

var _last: Vector2 = Vector2.INF  # the camera's screen centre last frame
## Camera movement in screen px since the start, summed frame by frame at that frame's
## zoom, so a zoom change never rescales the whole distance (no jump on zoom).
var _moved: Vector2 = Vector2.ZERO
var _material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"backdrop", texture)
	_material.set_shader_parameter(&"haze_amount", haze)
	_material.set_shader_parameter(&"tint_power", tint_power)
	_material.set_shader_parameter(&"night_dim", night_dim)
	material = _material
	# After the camera has moved this frame, so the mountains never lag it by a frame.
	process_priority = 100


## Its material, for Atmosphere.add_sky_users.
func get_sky_material() -> ShaderMaterial:
	return _material


## Starts the parallax over from where the camera is now (a new world, a respawn).
func reset_parallax() -> void:
	_last = Vector2.INF
	_moved = Vector2.ZERO


func _process(_delta: float) -> void:
	var screen: Vector2 = get_viewport_rect().size
	var scale_factor: float = screen.y * height_share / float(texture.get_height())
	var picture := Vector2(texture.get_width(), texture.get_height()) * scale_factor
	if camera != null:
		var at: Vector2 = camera.get_screen_center_position()
		if _last != Vector2.INF:
			_moved += (at - _last) * camera.zoom
		_last = at
	var moved: Vector2 = _moved
	var rise: float = clampf(-moved.y * parallax.y, -max_rise * screen.y, max_rise * screen.y)
	var offset := Vector2(fposmod(-moved.x * parallax.x, picture.x), top_share * screen.y + rise)
	_material.set_shader_parameter(&"offset", offset)
	_material.set_shader_parameter(&"picture_size", picture)
