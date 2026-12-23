class_name ForegroundTrees
extends Node2D
## Big, blurred trees in front of the play plane: the world's tree pictures, blurred once
## at start, scaled up and darkened, moving faster than the world (parallax above 1), so
## they read as close to the camera. Their tops sit a little below the ground around the
## camera (anchor: the surface near the camera, smoothed), so on ordinary ground they stay
## just under the screen and only rise into view at the bottom when the player is low
## (down in a dip below the ground around him). In the world's canvas, over everything in
## it (z_index), so the night's tint and the lighting reach them like the rest.
##
## Trees stand in slots along x (foreground space): each slot may hold one, its picture,
## size, shade and height rolled from the slot's index, so they come back the same. A
## small pool of sprites is moved to the slots in view each frame.

@export var textures: Array[Texture2D] = []
@export var camera: Camera2D
## How much faster than the world they move (1: with it), sideways and up and down.
@export var parallax: Vector2 = Vector2(1.6, 1.6)
## A slot every slot_width px (foreground space), holding a tree at slot_chance, up to
## slot_jitter px from its middle.
@export var slot_width: float = 220.0
@export_range(0.0, 1.0) var slot_chance: float = 0.8
@export var slot_jitter: float = 70.0
## Each tree's scale, and how far (px, before parallax) its top sits below the anchor.
@export var tree_scale: Vector2 = Vector2(1.3, 1.75)
@export var top_depth: Vector2 = Vector2(20.0, 130.0)
## Brightness (self_modulate grey): dark, being close and in shadow.
@export var shade: Vector2 = Vector2(0.42, 0.55)
## How blurred: the pictures are shrunk to 1/blur and scaled back up.
@export var blur: int = 14
## The anchor: the surface averaged over anchor_reach px either side of the camera, eased
## toward at anchor_rate (1/s).
@export var anchor_reach: float = 640.0
@export var anchor_rate: float = 1.5
@export var z: int = 2000

const POOL_SIZE: int = 16
## Blurred copies are kept at half size (scaled back up when drawn).
const STORE_SCALE: float = 0.5

## func(x: float, fallback: float) -> float: the ground's surface y at a global x.
var surface_at: Callable

var _blurred: Array[Texture2D] = []
var _pool: Array[Sprite2D] = []
var _anchor: float = NAN


func _ready() -> void:
	z_index = z
	z_as_relative = false
	for texture: Texture2D in textures:
		_blurred.append(_blur(texture))
	for i: int in POOL_SIZE:
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.visible = false
		add_child(sprite)
		_pool.append(sprite)


## Starts the anchor over where the camera is now (a respawn, a new world).
func snap() -> void:
	_anchor = NAN


func _blur(texture: Texture2D) -> Texture2D:
	var image: Image = texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()  # transparent pixels take their neighbours' colour: no dark fringe
	# A clear margin round it first, so the blur can spread past the picture's own edges
	# (canopies touch them) instead of being cut off square.
	var pad: int = blur * 3
	var padded := Image.create_empty(image.get_width() + pad * 2, image.get_height() + pad * 2, false, Image.FORMAT_RGBA8)
	padded.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(pad, pad))
	padded.fix_alpha_edges()
	image = padded
	var size := Vector2i(image.get_size())
	image.resize(maxi(1, size.x / blur), maxi(1, size.y / blur), Image.INTERPOLATE_BILINEAR)
	image.resize(maxi(1, roundi(size.x * STORE_SCALE)), maxi(1, roundi(size.y * STORE_SCALE)), Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	if camera == null or _blurred.is_empty():
		return
	var center: Vector2 = camera.get_screen_center_position()
	var target: float = _surface_near(center.x)
	if is_nan(target):
		return
	if is_nan(_anchor):
		_anchor = target
	_anchor = lerpf(_anchor, target, 1.0 - exp(-anchor_rate * delta))
	var half: Vector2 = get_viewport_rect().size * 0.5 / camera.zoom
	var margin: float = 400.0  # the widest tree's half width on screen, about
	# Slots whose trees can show: |x - centre| × parallax within the half screen + margin.
	var reach: float = (half.x + margin) / parallax.x + slot_width
	var first: int = floori((center.x - reach) / slot_width)
	var last: int = ceili((center.x + reach) / slot_width)
	var used: int = 0
	for slot: int in range(first, last + 1):
		if used >= POOL_SIZE:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([slot, "foreground_tree"])
		if rng.randf() >= slot_chance:
			continue
		var texture: Texture2D = _blurred[rng.randi_range(0, _blurred.size() - 1)]
		var size: float = rng.randf_range(tree_scale.x, tree_scale.y)
		var x: float = (slot + 0.5) * slot_width + rng.randf_range(-slot_jitter, slot_jitter)
		var top: float = _anchor + rng.randf_range(top_depth.x, top_depth.y)
		var light: float = rng.randf_range(shade.x, shade.y)
		var sprite: Sprite2D = _pool[used]
		used += 1
		sprite.texture = texture
		sprite.scale = Vector2.ONE * size / STORE_SCALE
		sprite.offset = Vector2(-texture.get_width() * 0.5, 0.0)
		sprite.self_modulate = Color(light, light, light)
		# Faster than the world: its offset from the camera's centre grows by the parallax.
		sprite.global_position = center + (Vector2(x, top) - center) * parallax
		sprite.visible = sprite.global_position.y < center.y + half.y
	for i: int in range(used, POOL_SIZE):
		_pool[i].visible = false


func _surface_near(x: float) -> float:
	if not surface_at.is_valid():
		return NAN
	var sum: float = 0.0
	var count: int = 0
	for k: int in range(-4, 5):
		var y: float = surface_at.call(x + anchor_reach * k / 4.0, NAN)
		if not is_nan(y):
			sum += y
			count += 1
	return sum / count if count > 0 else NAN
