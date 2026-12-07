class_name NpcOutfit
extends Resource
## The colours of one outfit an NPC can wear on the shared rig: one colour for the whole
## shirt (torso and both arms' sleeves) and one for the whole trousers (pelvis, thighs,
## shins), so a garment is never patched from different colours. The body's own textures are
## recoloured to these: their shading is kept, their colour replaced. Warm parts of a
## texture (skin, a leather collar) keep their colour. See [method apply].

## Average colour of the shirt and of the trousers.
@export var shirt: Color = Color(0.48, 0.47, 0.45)
@export var trousers: Color = Color(0.24, 0.22, 0.2)

## Rig sprites each garment covers. The trousers are matched to the thigh: every trouser
## texture keeps its brightness relative to it (the pelvis is painted darker than the legs
## and stays so); each shirt texture is matched on its own.
const SHIRT_SPRITES: Array[StringName] = [&"TorsoSprite", &"UpperArmFrontSprite", &"UpperArmBackSprite",
	&"ForearmFrontSprite", &"ForearmBackSprite"]
const TROUSER_SPRITES: Array[StringName] = [&"PelvisSprite", &"ThighFrontSprite", &"ThighBackSprite",
	&"ShinFrontSprite", &"ShinBackSprite"]
const TROUSER_REFERENCE: StringName = &"ThighFrontSprite"
## A pixel this much redder than blue (0..1) counts as warm (skin, leather) and keeps its colour.
const WARM: float = 0.06

## Recoloured textures: "<source rid>|<colour>" -> ImageTexture, shared by every NPC.
static var _cache: Dictionary = {}


## Recolours [param rig]'s shirt and trousers, each made [param shade] times lighter or
## darker as a whole (a little variety within one outfit). Call before gear is equipped
## (Equipment keeps the body textures it found).
func apply(rig: Node, shade: float = 1.0) -> void:
	var shirt_color: Color = _shaded(shirt, shade)
	var trouser_color: Color = _shaded(trousers, shade)
	for sprite_name: StringName in SHIRT_SPRITES:
		_recolor_sprite(rig, sprite_name, shirt_color)
	var thigh: Sprite2D = rig.find_child(String(TROUSER_REFERENCE), true, false) as Sprite2D
	var reference: Texture2D = thigh.texture if thigh != null else null
	for sprite_name: StringName in TROUSER_SPRITES:
		_recolor_sprite(rig, sprite_name, trouser_color, reference)


static func _shaded(color: Color, shade: float) -> Color:
	# Quantized, so few textures are made.
	var step: float = snappedf(shade, 0.04)
	return Color(clampf(color.r * step, 0.0, 1.0), clampf(color.g * step, 0.0, 1.0), clampf(color.b * step, 0.0, 1.0))


static func _recolor_sprite(rig: Node, sprite_name: StringName, color: Color, reference: Texture2D = null) -> void:
	var sprite: Sprite2D = rig.find_child(String(sprite_name), true, false) as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	sprite.texture = recolored(sprite.texture, color, reference)


## [param source] with its cool (non-warm) pixels recoloured so they average [param color],
## their light and shade kept. With [param reference], it is [param reference]'s cloth that
## averages [param color], and [param source] keeps its brightness relative to it.
static func recolored(source: Texture2D, color: Color, reference: Texture2D = null) -> Texture2D:
	var key: String = "%d|%s|%d" % [source.get_rid().get_id(), color.to_html(false),
		reference.get_rid().get_id() if reference != null else 0]
	if _cache.has(key):
		return _cache[key]
	var image: Image = _rgba(source)
	if image == null:
		return source
	var mipmaps: bool = source.get_image().has_mipmaps()
	var width: int = image.get_width()
	var height: int = image.get_height()
	# Average brightness of the cloth (opaque, not warm), the reference for the shading.
	var mean: float = _cloth_mean(image)
	if reference != null and reference != source:
		var reference_image: Image = _rgba(reference)
		if reference_image != null:
			mean = _cloth_mean(reference_image)
	for y: int in height:
		for x: int in width:
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a <= 0.0 or pixel.r - pixel.b >= WARM:
				continue
			var light: float = pixel.get_luminance() / mean
			image.set_pixel(x, y, Color(clampf(color.r * light, 0.0, 1.0), clampf(color.g * light, 0.0, 1.0),
				clampf(color.b * light, 0.0, 1.0), pixel.a))
	if mipmaps:
		image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = texture
	return texture


## A decompressed RGBA8 copy of [param texture]'s image without mipmaps (null if none).
static func _rgba(texture: Texture2D) -> Image:
	var image: Image = texture.get_image()
	if image == null:
		return null
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Average brightness of [param image]'s cloth: opaque pixels that aren't warm.
static func _cloth_mean(image: Image) -> float:
	var total: float = 0.0
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.5 and pixel.r - pixel.b < WARM:
				total += pixel.get_luminance()
				count += 1
	return maxf(total / maxf(float(count), 1.0), 0.02)
