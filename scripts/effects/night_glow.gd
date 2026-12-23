class_name NightGlow
## Effects that give off light of their own (sparkles, sparks, flashes, tracers) draw with
## [method material]: unshaded, so neither the night's darkening (the world's
## CanvasModulate, Atmosphere.world_tint) nor 2D lights dim or tint them. They keep their
## place in the world's draw order (unlike moving them onto a CanvasLayer).

static var _material: CanvasItemMaterial


## The shared unshaded material (normal blending).
static func material() -> CanvasItemMaterial:
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _material
