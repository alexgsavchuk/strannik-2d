class_name GhostBody
extends Node2D
## A character's ghost body: see-through and wispy (ghost.gdshader), drawn from a copy of
## its body sprites ([method capture]) on a small copy of its bone tree that this poses
## itself: standing straight, arms at its sides (or reaching for [member reach_point]),
## facing [member facing], head turned toward [member look_point]. One faint wisp trails
## from where its frayed body ends. Its origin is the hip.
##
## Used by DeathGhosts (a killed enemy's ghost rising) and by Nav (the player's soul and
## the souls of those he killed). The owner moves, turns and scales this node and calls
## [method update] every frame.

const SHADER: Shader = preload("res://assets/shaders/ghost.gdshader")

## Facing: 1 right, -1 left.
var facing: int = 1
## How it moves (px/s), set by its owner: for a camera following it (FollowCamera).
var velocity: Vector2 = Vector2.ZERO
## Where it looks (global), while [member looking].
var look_point: Vector2 = Vector2.ZERO
var looking: bool = false
## Arms (rig space, rad: 0 straight down, + forward): the front and back shoulders, the
## elbows (+ bends forward), and an extra swing on both shoulders (e.g. trailing motion).
var front_shoulder: float = 0.12
var back_shoulder: float = -0.06
var elbow: float = 0.15
var arm_swing: float = 0.0
## Reaching: 0 arms at its sides .. 1 both arms straight out toward [member reach_point],
## each off it by [member reach_offsets] (rad: x front, y back; 0 = right at it).
var reach: float = 0.0
var reach_point: Vector2 = Vector2.ZERO
var reach_offsets: Vector2 = Vector2.ZERO
## How far (px) its shoulders sit lower down its torso than the rig's (set before
## [method setup]).
var shoulder_drop: float = 0.0
## Looking: how quickly its head follows (1/s), how much of the look the chest takes, the
## most the head turns from the chest (rad).
var look_sharpness: float = 4.0
var chest_share: float = 0.3
var head_max: float = 0.9
## Extra bends (rig space, rad, + turns the bone forward/clockwise as it faces right),
## for a body that bends as it moves (Nav's swimming soul): the chest, the head, both
## thighs, both shins (knees), and a kick (front thigh +, back thigh -).
var torso_bend: float = 0.0
var head_bend: float = 0.0
var thigh_bend: float = 0.0
var knee_bend: float = 0.0
var kick: float = 0.0
## Front and back limbs apart (rig space, rad): the front thigh, shin and arm turn by
## these, the back ones the other way (e.g. Nav's souls, so their limbs don't move as one).
var leg_split: float = 0.0
var knee_split: float = 0.0
var arm_split: float = 0.0
## The wisp: where it starts (share of the way from head to feet), how long a stretch of
## its path it covers (s), its widest (px), its strength (at full ghost strength), how far
## it curls (px). wisp_alpha 0: none.
var wisp_start: float = 0.82
var wisp_length: float = 0.6
var wisp_width: float = 9.0
var wisp_alpha: float = 0.12
var wisp_curl: float = 10.0

## Taking another body's shape: 0 its own pose .. 1 each sprite exactly at
## [member merge_targets] (global transforms, one per sprite in draw order, as
## [method body_parts] lists them; ignored if the count differs).
var merge: float = 0.0
var merge_targets: Array[Transform2D] = []
## Taking another pose by its joints: 0 its own .. 1 each bone at [member pose_angles]
## (local rotations, one per bone, as [HumanoidRig]'s bones; ignored if the count
## differs). The joints stay where they are, only the angles blend.
var pose_blend: float = 0.0
var pose_angles: PackedFloat32Array = []

## Its height (local, hip at 0): the top of its head and the bottom of its feet.
var top: float = 0.0
var bottom: float = 0.0

var _group: CanvasGroup
var _material: ShaderMaterial
var _sprites: Array[Sprite2D] = []
var _body: Node2D
var _skeleton: Node2D
var _bones: Array[Node2D] = []
var _follow: Array[Dictionary] = []  # {sprite, bone, local}
var _rest: PackedFloat32Array
var _size: float = 1.0
var _look: float = 0.0
var _wisp: Line2D
var _wisp_points: Array = []  # {at, time}, newest first
var _wisp_seed: float = 0.0
var _time: float = 0.0
var _tint: Color = Color.WHITE
var _strength: float = 0.0
var _alpha_scale: float = 1.0  # this ghost's own faintness (see setup's vary)
static var _noise: Texture2D
static var _wisp_texture: Texture2D


## The sprites [param rig]'s [RigPainter] draws as its body (under its hidden Skeleton),
## in draw order: each {sprite, color (the modulates multiplied), bone (its nearest
## Bone2D, or null), z, order}. Leaves out overlays (blood), held items and hidden parts.
static func body_parts(rig: HumanoidRig) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var skeleton: Node2D = rig.get_node_or_null(^"Skeleton") as Node2D if rig != null else null
	if skeleton == null:
		return found
	var order: int = 0
	for node: Node in skeleton.find_children("*", "Sprite2D", true, false):
		var sprite: Sprite2D = node as Sprite2D
		if sprite.texture == null or sprite.has_meta(RigPainter.OVERLAY_META) or sprite.is_queued_for_deletion() 				or sprite.name.begins_with("Held_") or sprite.has_meta(&"held_item"):
			continue
		var color: Color = sprite.self_modulate
		var shown: bool = true
		var z: int = 0
		var counting: bool = true
		var bone: Bone2D = null
		var up: Node = sprite
		while up != null and up != rig and up is CanvasItem:
			var item: CanvasItem = up
			if up != skeleton and not item.visible:
				shown = false
				break
			color *= item.modulate
			if counting:
				z += item.z_index
				counting = item.z_as_relative
			if bone == null and up != sprite and up is Bone2D:
				bone = up
			up = up.get_parent()
		if not shown or color.a <= 0.01:
			continue
		found.append({"sprite": sprite, "color": color, "bone": bone, "z": z, "order": order})
		order += 1
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.z) < int(b.z) or (int(a.z) == int(b.z) and int(a.order) < int(b.order)))
	return found


## A copy of [param rig]'s body to build ghosts from (no node references, so it can be
## kept after the character is gone): its body sprites as its [RigPainter] draws them (the
## sprites under its hidden Skeleton), in draw order, leaving out overlays (blood), held
## items and hidden parts; its bone tree and rest pose. Empty if there is nothing to copy.
static func capture(rig: HumanoidRig) -> Dictionary:
	if rig == null or rig._bones.is_empty():
		return {}
	var skeleton: Node2D = rig.get_node_or_null(^"Skeleton") as Node2D
	if skeleton == null:
		return {}
	var parts: Array[Dictionary] = []
	for entry: Dictionary in body_parts(rig):
		var sprite: Sprite2D = entry.sprite
		var bone: Bone2D = entry.bone
		var index: int = rig._bones.find(bone) if bone != null else -1
		var frame: Transform2D = bone.global_transform if index >= 0 else skeleton.global_transform
		parts.append({"texture": sprite.texture, "centered": sprite.centered, "offset": sprite.offset,
			"flip_h": sprite.flip_h, "flip_v": sprite.flip_v, "region_enabled": sprite.region_enabled,
			"region_rect": sprite.region_rect, "color": entry.color, "bone": index,
			"local": frame.affine_inverse() * sprite.global_transform, "z": entry.z, "order": entry.order})
	if parts.is_empty():
		return {}
	var parents: PackedInt32Array = []
	var positions: PackedVector2Array = []
	var scales: PackedVector2Array = []
	var names: Array[StringName] = []
	for i: int in rig._bones.size():
		var bone: Bone2D = rig._bones[i]
		var parent: Bone2D = bone.get_parent() as Bone2D
		parents.append(rig._bones.find(parent) if parent != null else -1)
		# As set up, not as now: a ragdoll (a dead body) has pulled its joints about.
		positions.append(rig._rest_positions[i] if i < rig._rest_positions.size() else bone.position)
		scales.append(bone.scale)
		names.append(bone.name)
	return {"parts": parts, "parents": parents, "positions": positions, "scales": scales, "names": names,
		"rest": rig._rest.duplicate(), "size": rig.size, "skeleton": skeleton.transform, "facing": rig.facing}


func _init() -> void:
	_wisp = Line2D.new()
	_wisp.name = "Wisp"
	_wisp.top_level = true  # its points are global
	_wisp.texture = _soft_texture()
	_wisp.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_wisp.joint_mode = Line2D.LINE_JOINT_ROUND
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.0))
	_wisp.width_curve = taper
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_wisp.gradient = fade
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_wisp.material = unshaded
	add_child(_wisp)  # first: behind the body
	_body = Node2D.new()
	_body.name = "Bones"
	add_child(_body)
	_skeleton = Node2D.new()
	_skeleton.name = "Skeleton"
	_body.add_child(_skeleton)
	_group = CanvasGroup.new()
	_group.fit_margin = 24.0
	_group.clear_margin = 24.0
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"noise", noise_texture())
	_group.material = _material
	add_child(_group)


## Builds the body from [param snapshot] (see [method capture]), tinted [param tint], at
## strength 0. Reuses its nodes when built again (pooling). [param vary]: this ghost gets
## a slightly different hue (see [method varied_tint]) and is a little fainter or not
## (its strength times [param faintest]..1); [param vary_hue] false: only its faintness
## varies (Nav's souls, which take Nav's own hue).
func setup(snapshot: Dictionary, tint: Color, rng: RandomNumberGenerator, vary: bool = false,
		faintest: float = 0.72, vary_hue: bool = true) -> void:
	if vary:
		if vary_hue:
			tint = varied_tint(tint, rng)
		_alpha_scale = rng.randf_range(faintest, 1.0)
	else:
		_alpha_scale = 1.0
	_tint = tint
	# Its bone tree: the rig's bone lengths and rest pose (built once, the rig is shared).
	var names: Array = snapshot.names
	var parents: PackedInt32Array = snapshot.parents
	if _bones.size() != names.size():
		for bone: Node2D in _bones:
			bone.free()
		_bones.clear()
		for i: int in names.size():
			var bone := Node2D.new()
			bone.name = names[i]
			(_bones[parents[i]] if parents[i] >= 0 else _skeleton).add_child(bone)
			_bones.append(bone)
	_skeleton.transform = snapshot.skeleton
	var positions: PackedVector2Array = snapshot.positions
	var scales: PackedVector2Array = snapshot.scales
	for i: int in _bones.size():
		_bones[i].position = positions[i]
		_bones[i].scale = scales[i]
		if shoulder_drop != 0.0 and String(names[i]).begins_with("UpperArm"):
			_bones[i].position.x -= shoulder_drop  # (the torso bone points up its spine)
	_rest = snapshot.rest
	_size = snapshot.size
	facing = snapshot.facing
	# Its sprites, each following its bone.
	var parts: Array = snapshot.parts
	while _sprites.size() < parts.size():
		var sprite := Sprite2D.new()
		_group.add_child(sprite)
		_sprites.append(sprite)
	_follow.clear()
	for i: int in _sprites.size():
		var sprite: Sprite2D = _sprites[i]
		sprite.visible = i < parts.size()
		if not sprite.visible:
			continue
		var part: Dictionary = parts[i]
		sprite.texture = part.texture
		sprite.centered = part.centered
		sprite.offset = part.offset
		sprite.flip_h = part.flip_h
		sprite.flip_v = part.flip_v
		sprite.region_enabled = part.region_enabled
		sprite.region_rect = part.region_rect
		sprite.self_modulate = part.color
		var holder: Node2D = _bones[int(part.bone)] if int(part.bone) >= 0 else _skeleton
		_follow.append({"sprite": sprite, "bone": holder, "local": part.local})
	_look = 0.0
	reach = 0.0
	arm_swing = 0.0
	_time = 0.0
	_pose(1.0)
	top = 0.0
	bottom = 0.0
	for entry: Dictionary in _follow:
		var sprite: Sprite2D = entry.sprite
		var rect: Rect2 = sprite.transform * sprite.get_rect()
		top = minf(top, rect.position.y)
		bottom = maxf(bottom, rect.end.y)
	_material.set_shader_parameter(&"seed", rng.randf() * 10.0)
	_material.set_shader_parameter(&"tint", tint)
	_wisp_seed = rng.randf() * TAU
	clear_wisp()
	set_strength(0.0)


## How much its outline wavers (px at the top and at the bottom of the body) and where
## (0 head .. 1 feet) and how raggedly it frays (see ghost.gdshader; its defaults 2, 10,
## 0.4, 0.8).
func set_waver(top_px: float, bottom_px: float, fray_start: float, raggedness: float) -> void:
	_material.set_shader_parameter(&"waver_top", top_px)
	_material.set_shader_parameter(&"waver_bottom", bottom_px)
	_material.set_shader_parameter(&"fray_start", fray_start)
	_material.set_shader_parameter(&"raggedness", raggedness)


## How much of it shows: 0..1 times its shader's alpha (the owner's choice).
func set_strength(alpha: float) -> void:
	_strength = alpha
	_material.set_shader_parameter(&"alpha", alpha * _alpha_scale)


## [param base] nudged ever so slightly one of three ways: a little bluer, a little greyer
## (more neutral), or a little more purple, each by a random amount.
static func varied_tint(base: Color, rng: RandomNumberGenerator) -> Color:
	var amount: float = rng.randf_range(0.3, 1.0)
	var light: float = base.get_luminance()
	match rng.randi_range(0, 2):
		0:  # bluish
			return base.lerp(Color(base.r * 0.86, base.g * 0.97, minf(base.b * 1.08 + 0.04, 1.0)), amount * 0.6)
		1:  # neutral, greyish
			return base.lerp(Color(light, light, light) * 1.04, amount * 0.4)
		_:  # purplish
			return base.lerp(Color(minf(base.r * 1.12 + 0.05, 1.0), base.g * 0.88, minf(base.b * 1.06 + 0.03, 1.0)), amount * 0.6)


func get_strength() -> float:
	return _strength


## Its colour (the shader's tint, and its wisp's), e.g. following Nav's drifting hue.
func set_tint(tint: Color) -> void:
	_tint = tint
	_material.set_shader_parameter(&"tint", tint)


## How bright its body is (the shader's brightness; ghosts 1.25).
func set_brightness(value: float) -> void:
	_material.set_shader_parameter(&"brightness", value)


## A white flash over its body: 0 none .. 1 solid white (see ghost.gdshader).
func set_flash(value: float) -> void:
	_material.set_shader_parameter(&"flash", clampf(value, 0.0, 1.0))


## Its joints' rest angles (one per bone, in [constant HumanoidRig.BONES] order), e.g. to
## build a pose for [member pose_angles] from.
func rest_angles() -> PackedFloat32Array:
	return _rest.slice(0, _bones.size())


## A soft glow around its body: [param strength] 0 (none) .. 1, reaching [param radius] px.
func set_aura(strength: float, radius: float = 12.0, color: Color = Color(0.8, 1.0, 0.95)) -> void:
	_material.set_shader_parameter(&"aura", strength)
	_material.set_shader_parameter(&"aura_radius", radius)
	_material.set_shader_parameter(&"aura_color", color)
	_group.fit_margin = maxf(24.0, radius * 1.6)
	_group.clear_margin = _group.fit_margin


## Forgets the wisp's path (e.g. after a jump to another place).
func clear_wisp() -> void:
	_wisp_points.clear()
	_wisp.clear_points()


## Poses it and moves its wisp: call every frame after moving it. [param wisp_share] 0..1:
## how strong the wisp is relative to wisp_alpha (e.g. while it fades in).
func update(delta: float, wisp_share: float = 1.0) -> void:
	_time += delta
	_pose(delta)
	var to_screen: Transform2D = get_canvas_transform()
	var head: Vector2 = to_screen * to_global(Vector2(0.0, top))
	var feet: Vector2 = to_screen * to_global(Vector2(0.0, bottom))
	_material.set_shader_parameter(&"axis", Vector4(head.x, head.y, feet.x, feet.y))
	_material.set_shader_parameter(&"scale", to_screen.get_scale().x)
	if wisp_alpha > 0.0:
		_update_wisp(to_global(Vector2(0.0, lerpf(top, bottom, wisp_start))), wisp_share)
	elif _wisp.get_point_count() > 0:
		_wisp.clear_points()


## A bone's place (global; [param bone] one of [constant HumanoidRig.BONES]), as last posed.
func get_bone_position(bone: StringName) -> Vector2:
	var i: int = HumanoidRig.BONES.find(bone)
	return _bones[i].global_position if i >= 0 and i < _bones.size() else global_position


## Its head's place (global).
func get_head_position() -> Vector2:
	return to_global(Vector2(0.0, top * 0.85))


func _pose(delta: float) -> void:
	if _bones.size() < 3:
		return
	for i: int in _bones.size():
		_bones[i].rotation = _rest[i]
	var hip: Node2D = _bones[0]
	var torso: Node2D = _bones[1]
	var head: Node2D = _bones[2]
	hip.position = Vector2(_rest[HumanoidRig.HIP_X], _rest[HumanoidRig.HIP_X + 1])
	# Facing: the rig's own flip, with the hip kept at the origin.
	_body.scale = Vector2(float(facing) * _size, _size)
	_body.position = Vector2.ZERO
	_body.position = -(_body.transform * (_skeleton.transform * hip.position))
	# Looking (as HumanoidRig._apply_look): the chest takes a share, the head the rest.
	if looking:
		var to_target: Vector2 = _body.global_transform.affine_inverse().basis_xform(look_point - head.global_position)
		var angle: float = atan2(to_target.y, maxf(absf(to_target.x), 1.0))
		_look = lerp_angle(_look, angle, 1.0 - exp(-look_sharpness * delta))
	torso.rotation += clampf(_look * chest_share, -0.2, 0.25) + torso_bend
	var chest_tilt: float = hip.rotation + torso.rotation - _rest[1]
	head.rotation = _rest[2] + clampf(_look - chest_tilt, -head_max, head_max) + head_bend
	# Legs: bent as a whole (trailing), kicking, knees flexing.
	if thigh_bend != 0.0 or kick != 0.0 or knee_bend != 0.0 or leg_split != 0.0 or knee_split != 0.0:
		for side: StringName in [&"Front", &"Back"]:
			var sign: float = 1.0 if side == &"Front" else -1.0
			_bones[HumanoidRig.BONES.find(StringName("Thigh" + side))].rotation += thigh_bend + kick * sign + leg_split * sign
			_bones[HumanoidRig.BONES.find(StringName("Shin" + side))].rotation += knee_bend * (1.0 - 0.5 * sign * kick) 				+ knee_split * sign
	# Arms: at its sides, or reaching (rig space: 0 down, + forward).
	var torso_world: float = hip.rotation + torso.rotation
	var arms: Dictionary = {&"Front": front_shoulder, &"Back": back_shoulder}
	var to_body: Transform2D = _body.global_transform.affine_inverse()
	for side: StringName in arms:
		var upper: Node2D = _bones[HumanoidRig.BONES.find(StringName("UpperArm" + side))]
		var forearm: Node2D = _bones[HumanoidRig.BONES.find(StringName("Forearm" + side))]
		var shoulder: float = float(arms[side]) + arm_swing + arm_split * (1.0 if side == &"Front" else -1.0)
		var bend: float = elbow
		if reach > 0.0:
			var to_point: Vector2 = to_body.basis_xform(reach_point - upper.global_position)
			var toward: float = atan2(to_point.x, to_point.y) 				+ (reach_offsets.x if side == &"Front" else reach_offsets.y)  # 0 down, + forward
			shoulder = lerp_angle(shoulder, toward, reach)
			bend = lerpf(bend, 0.0, reach)
		upper.rotation = PI * 0.5 - shoulder - torso_world
		forearm.rotation = -bend
	if pose_blend > 0.0 and pose_angles.size() == _bones.size():
		for i: int in _bones.size():
			_bones[i].rotation = lerp_angle(_bones[i].rotation, pose_angles[i], pose_blend)
	# The sprites follow their bones (relative to this node).
	var to_local: Transform2D = global_transform.affine_inverse()
	var merging: bool = merge > 0.0 and merge_targets.size() == _follow.size()
	for i: int in _follow.size():
		var entry: Dictionary = _follow[i]
		var own: Transform2D = (entry.bone as Node2D).global_transform * (entry.local as Transform2D)
		if merging:
			own = own.interpolate_with(merge_targets[i], merge)
		(entry.sprite as Sprite2D).transform = to_local * own


## The wisp: where [param from] has been (newest first), each point drifting sideways in
## a wave as it ages.
func _update_wisp(from: Vector2, share: float) -> void:
	# The newest point follows; once it is 6 px from the one before, it stays and a new
	# one follows.
	if _wisp_points.size() < 2 or (_wisp_points[1].at as Vector2).distance_squared_to(from) > 36.0:
		_wisp_points.push_front({"at": from, "time": _time})
	else:
		_wisp_points[0].at = from
		_wisp_points[0].time = _time
	while _wisp_points.size() > 2 and _time - float(_wisp_points[_wisp_points.size() - 1].time) > wisp_length:
		_wisp_points.pop_back()
	_wisp.clear_points()
	for point: Dictionary in _wisp_points:
		var old: float = clampf((_time - float(point.time)) / maxf(wisp_length, 0.01), 0.0, 1.0)
		var t: float = float(point.time)
		var curl: float = (sin(t * 3.1 + _wisp_seed) + 0.4 * sin(t * 7.3 + _wisp_seed * 2.0)) * wisp_curl * old
		_wisp.add_point((point.at as Vector2) + Vector2(curl, old * 6.0))
	_wisp.width = wisp_width * absf(global_scale.y)
	_wisp.modulate = Color(_tint, wisp_alpha * share * _alpha_scale)


## Across the wisp: soft at both edges, so it reads as a thread of mist, not a band.
static func _soft_texture() -> Texture2D:
	if _wisp_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 4
		texture.height = 32
		texture.fill_from = Vector2(0.0, 0.0)
		texture.fill_to = Vector2(0.0, 1.0)
		_wisp_texture = texture
	return _wisp_texture


## A shared soft, seamless noise (256 px; also used by Nav's look).
static func noise_texture() -> Texture2D:
	if _noise == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.012
		noise.fractal_octaves = 3
		var texture := NoiseTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.seamless = true
		texture.noise = noise
		_noise = texture
	return _noise
