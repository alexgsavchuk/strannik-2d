class_name LootCheck
extends Node2D
## "Looted": a green check pops up over a bush or crate the player has just emptied, a soft
## green glow swelling behind it, then both rise a little and fade. "Empty": the same pop
## with a grey X ([method play_empty]) when the player tries to loot one with nothing in it. A UI element: drawn on
## its own screen-space canvas layer (over the night's tint and the weather, a fixed size on
## screen), placed each frame over the world spot it marks. A small pool of reusable pops
## (several can show at once); [method play] starts one.

@export var check_texture: Texture2D = preload("res://assets/ui/loot_check.png")
## The "empty" X and its glow's colour.
@export var empty_texture: Texture2D = preload("res://assets/ui/loot_empty.png")
@export var empty_glow_color: Color = Color(0.75, 0.75, 0.8)
## The check's size on screen (scale of the texture).
@export var check_scale: float = 1.1
## The pop: seconds growing in (overshooting to pop_overshoot), lingering, vanishing.
@export var times: Vector3 = Vector3(0.07, 0.28, 0.1)
@export var pop_overshoot: float = 1.15
## How far (screen px) it drifts up while it shows (barely).
@export var rise: float = 4.0
## The glow behind it: colour, diameter (screen px) and peak strength.
@export var glow_color: Color = Color(0.35, 1.0, 0.35)
@export var glow_size: float = 105.0
@export_range(0.0, 1.0) var glow_alpha: float = 0.6
## Its canvas layer: over the world, the night and the weather (WeatherFront 1, impacts'
## overlay 1, level-up 4), with the damage numbers (6), under the HUD.
@export var ui_layer: int = 6

const POOL_SIZE: int = 4

static var _centers: Dictionary = {}  # Texture2D -> its optical centre (0..1 of its size)

var _pops: Array[Dictionary] = []  # {root, check, glow, age, from}
var _next: int = 0


func _ready() -> void:
	var glow_texture := GradientTexture2D.new()
	glow_texture.width = 128
	glow_texture.height = 128
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.45, Color(1, 1, 1, 0.35))
	glow_texture.gradient = gradient
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var layer := CanvasLayer.new()
	layer.name = "LootCheckLayer"
	layer.layer = ui_layer
	add_child(layer)
	for i: int in POOL_SIZE:
		var root := Node2D.new()
		root.visible = false
		var glow := Sprite2D.new()
		glow.texture = glow_texture
		glow.material = additive
		glow.modulate = glow_color
		root.add_child(glow)
		var check := Sprite2D.new()
		check.texture = check_texture
		root.add_child(check)
		layer.add_child(root)
		_pops.append({"root": root, "check": check, "glow": glow, "age": INF, "from": Vector2.ZERO})
	set_process(false)


## Where a picture's opaque pixels weigh (alpha-weighted mean, 0..1 of its size): its
## optical middle, not its padded box's. Worked out once per texture (sampled coarsely).
static func optical_center(texture: Texture2D) -> Vector2:
	if _centers.has(texture):
		return _centers[texture]
	var middle := Vector2(0.5, 0.5)
	var image: Image = texture.get_image()
	if image != null:
		if image.is_compressed():
			image.decompress()
		var step: int = maxi(1, mini(image.get_width(), image.get_height()) / 48)
		var sum := Vector2.ZERO
		var weight: float = 0.0
		for y: int in range(0, image.get_height(), step):
			for x: int in range(0, image.get_width(), step):
				var a: float = image.get_pixel(x, y).a
				sum += Vector2(x, y) * a
				weight += a
		if weight > 0.0:
			middle = (sum / weight + Vector2.ONE * 0.5) / Vector2(image.get_size())
	_centers[texture] = middle
	return middle


## Pops a check at [param at] (global world px): the middle of the check.
func play(at: Vector2) -> void:
	_start(at, check_texture, glow_color)


## Pops the "empty" X at [param at] (global world px).
func play_empty(at: Vector2) -> void:
	_start(at, empty_texture, empty_glow_color)


func _start(at: Vector2, texture: Texture2D, color: Color) -> void:
	var pop: Dictionary = _pops[_next]
	_next = (_next + 1) % POOL_SIZE
	(pop.check as Sprite2D).texture = texture
	(pop.glow as Sprite2D).modulate = color
	pop.age = 0.0
	pop.from = at
	(pop.root as Node2D).visible = true
	_pose(pop)
	set_process(true)


func _process(delta: float) -> void:
	var busy: bool = false
	for pop: Dictionary in _pops:
		if pop.age == INF:
			continue
		pop.age = float(pop.age) + delta
		if pop.age >= times.x + times.y + times.z:
			pop.age = INF
			(pop.root as Node2D).visible = false
			continue
		busy = true
		_pose(pop)
	if not busy:
		set_process(false)


func _pose(pop: Dictionary) -> void:
	var age: float = pop.age
	var length: float = times.x + times.y + times.z
	var size: float  # the check's scale: pops past full size, settles back
	var alpha: float = 1.0
	if age < times.x:
		var u: float = age / times.x
		size = lerpf(0.4, pop_overshoot, ease(u, 0.4))
		alpha = minf(1.0, u * 2.0)
	elif age < times.x + 0.08:
		size = lerpf(pop_overshoot, 1.0, smoothstep(times.x, times.x + 0.08, age))
	else:
		size = 1.0
	if age > times.x + times.y:  # vanishing: fades and shrinks a touch
		var u: float = smoothstep(times.x + times.y, length, age)
		alpha = 1.0 - u
		size *= 1.0 - 0.15 * u
	var root: Node2D = pop.root
	var screen: Vector2 = get_viewport().get_canvas_transform() * (pop.from as Vector2)
	root.position = screen + Vector2(0.0, -rise * ease(age / length, 0.6))
	var check: Sprite2D = pop.check
	check.scale = Vector2.ONE * check_scale * size
	check.modulate.a = alpha
	# The glow swells in with the pop and fades a little sooner than the check.
	var glow: Sprite2D = pop.glow
	var glow_in: float = smoothstep(0.0, times.x * 1.5, age)
	var glow_out: float = 1.0 - smoothstep(times.x + times.y * 0.3, length, age)
	glow.scale = Vector2.ONE * glow_size / 128.0 * lerpf(0.6, 1.1, glow_in)
	glow.modulate.a = glow_alpha * glow_in * glow_out
