class_name NpcSpawner
extends Node2D
## Puts groups of NPCs into a generated world: one group per [member columns_per_group]
## columns, at random resting spots (ground or mesa tops, never on crates), each group
## [member NpcDefinition.min_group_size] to max_group_size members of one definition.
## Members are children of this node; [method clear] removes them. Kinds of NPC are data
## ([NpcDefinition]); this knows none by name.
## Each group's spot is kept: once its group is all dead or gone and the player has kept
## away from it ([member respawn_distance]) for [member respawn_time] s, a fresh group of a
## random kind appears there ([method update_respawns]), out of his sight.
## Spots belong to the segment they were made for: [method unload] frees a segment's NPCs
## (alive or dead) but keeps its spots, and [method populate] on the same segment later
## brings back each spot's group as it was made (same kind, same seed), its survivors only,
## at home with full health. Emptied spots stay empty until the respawn rule refills them,
## which keeps counting while the segment is unloaded.

## The NPC body (an [NpcController] with the shared rig).
## One of its NPCs died (for loot drops and the like).
signal npc_died(npc: NpcController)
## One of its NPCs lost its head (see NpcController.decapitated).
signal npc_decapitated(npc: NpcController)
## One of its NPCs started fighting (see NpcController.aggroed).
signal npc_aggroed(npc: NpcController, target: Node2D)
## An NPC's swing started, or hit [param target] (told already; see PlayerCombat).
signal npc_swing_started(npc: NpcController, heavy: bool)
signal npc_hit_landed(npc: NpcController, target: Node2D, hit: MeleeHit)
## A gunner fired (see PlayerCombat.shot_fired), or its gun clicked (aiming, reloading).
signal npc_shot_fired(npc: NpcController, gun: Gun, muzzle: Vector2, end: Vector2, normal: Vector2, struck: Node2D)
signal npc_gun_clicked(npc: NpcController, at: Vector2)

@export var npc_scene: PackedScene
## Kinds of NPC; each group picks one at random.
@export var definitions: Array[NpcDefinition] = []
## The enemies ([EnemyRoster]): its kinds join the definitions above.
@export var enemies: EnemyRoster
## One group per this many columns of world.
@export var columns_per_group: int = 30
## Columns either side of the player's start kept free of NPCs.
@export var keep_clear: int = 8
## Footstep dust and sounds for NPCs (optional; their landings and impacts too). NPC footsteps play only on screen, a
## little quieter than the player's.
@export var dust: DustPuffs
@export var footsteps: FootstepAudio
@export var footstep_volume_db: float = -3.0
## Where squatting NPCs' poops go (optional; cleared with the NPCs).
@export var droppings: Droppings
## NPCs farther than this (px, along x) from [method wake_near]'s point are paused (no AI,
## physics or animation), so an endless world's far segments cost nothing.
@export var awake_distance: float = 5000.0
## Respawning: an emptied spot refills once the player has stayed farther than this (px,
## along x: well off screen) from it for respawn_time s.
@export var respawn_distance: float = 2400.0
@export var respawn_time: float = 90.0
## Unloading a segment frees this many of its NPCs a frame (hidden and paused till then),
## so it doesn't hitch.
@export var unload_per_frame: int = 3

var _count: int = 0
## One per group spot: {segment: int, home: Vector2, kill_y: float, members: Array,
## away: float (s the player has been out of respawn_distance), seed: int (its group's
## choices), alive: int (members to bring back when the segment loads again; -1 all),
## loaded: bool}.
var _spots: Array[Dictionary] = []
var _respawn_rng := RandomNumberGenerator.new()
var _clears: int = 0  # bumped by clear(), so a spread populate stops
## The player, handed to every NPC (who they watch for and fight). Set by the level.
var player: Node2D


## Adds groups to [param world] (segment [param segment], just built from [param layout]),
## leaving the columns around [param clear_column] free (-1: none). Others' NPCs stay: see
## [method clear]. A segment populated before (then unloaded) gets its own spots' groups
## back instead (see the class notes). [param spread]: one group a frame (await it), so a
## segment streaming in doesn't hitch.
func populate(world: GeneratedWorld, layout: WorldLayout, clear_column: int = -1, segment: int = 0,
		spread: bool = false) -> void:
	var kinds: Array[NpcDefinition] = _kinds()
	if npc_scene == null or kinds.is_empty():
		return
	var to_fill: Array[Dictionary] = []
	var known: bool = false
	for record: Dictionary in _spots:
		if int(record.segment) != segment:
			continue
		known = true
		if not bool(record.loaded):
			record.loaded = true
			if int(record.alive) != 0:
				record.away = 0.0  # (so update_respawns can't refill it while it fills)
				to_fill.append(record)
	if not known:
		to_fill = _make_spots(world, layout, clear_column, segment)
	var clears: int = _clears
	for record: Dictionary in to_fill:
		if clears != _clears:
			return  # cleared meanwhile (a new world)
		record.members = _spawn_group(record.home, float(record.kill_y), kinds, _seeded(int(record.seed)),
			int(record.alive))
		if spread and is_inside_tree():
			await get_tree().process_frame


## New spots for segment [param segment] (see [method populate]), their groups not spawned yet.
func _make_spots(world: GeneratedWorld, layout: WorldLayout, clear_column: int, segment: int) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.world_seed * 7919 + 17  # its own sequence, the same for a seed
	_respawn_rng.seed = rng.seed + 1
	var skip: Array[int] = []
	if clear_column >= 0:
		for column: int in range(clear_column - keep_clear, clear_column + keep_clear + 1):
			skip.append(column)
	var kill_y: float = world.get_bounds().end.y
	var groups: int = maxi(layout.width() / maxi(columns_per_group, 1), 1)
	for spot: Dictionary in world.get_pickup_spots(groups, rng, skip):
		var record: Dictionary = {"segment": segment, "home": spot.position, "kill_y": kill_y, "members": [],
			"away": 0.0, "seed": rng.randi(), "alive": -1, "loaded": true}
		_spots.append(record)
		made.append(record)
	return made


## Frees segment [param segment]'s NPCs, alive or dead (its bodies too), and remembers how
## many of each group were still alive (see the class notes).
func unload(segment: int) -> void:
	var leaving: Array = []
	for record: Dictionary in _spots:
		if int(record.segment) != segment or not bool(record.loaded):
			continue
		record.loaded = false
		var alive: int = 0
		for member: Variant in record.members:
			if is_instance_valid(member):
				var npc := member as NpcController
				if not npc.is_dead():
					alive += 1
				npc.visible = false
				npc.process_mode = Node.PROCESS_MODE_DISABLED
				npc.set_meta(&"unloading", true)
				leaving.append(npc)
		record.alive = alive
		record.members = []
	_free_over_frames(leaving)


func _free_over_frames(nodes: Array) -> void:
	for i: int in nodes.size():
		if is_instance_valid(nodes[i]):
			(nodes[i] as Node).queue_free()
		if i % maxi(unload_per_frame, 1) == maxi(unload_per_frame, 1) - 1 and is_inside_tree():
			await get_tree().process_frame


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


## The kinds of NPC there are (the definitions and the roster's enemies).
func _kinds() -> Array[NpcDefinition]:
	var kinds: Array[NpcDefinition] = definitions.duplicate()
	if enemies != null:
		kinds.append_array(enemies.enemies)
	return kinds


## One group of a random kind at [param home] (global, a resting spot), its choices from
## [param rng]; at most [param limit] members (-1: no limit). Returns its members.
func _spawn_group(home: Vector2, kill_y: float, kinds: Array[NpcDefinition], rng: RandomNumberGenerator,
		limit: int = -1) -> Array:
	var group: Array = []
	if npc_scene == null or kinds.is_empty():
		return group
	var definition: NpcDefinition = kinds[rng.randi_range(0, kinds.size() - 1)]
	if definition == null:
		return group
	var size: int = rng.randi_range(maxi(definition.min_group_size, 1),
		maxi(definition.max_group_size, definition.min_group_size))
	# The whole group is hostile or not (NpcDefinition.hostile_chance).
	var hostile: bool = rng.randf() < definition.hostile_chance
	if limit >= 0:
		size = mini(size, limit)
	for i: int in size:
		var npc: NpcController = npc_scene.instantiate()
		_count += 1
		npc.name = "%s%d" % [definition.display_name.to_pascal_case(), _count]  # unique: no rename search
		add_child(npc)
		# Bunched up (they spread out as they wander), so all start on the same surface.
		npc.spawn_at(home + Vector2((float(i) - float(size - 1) * 0.5) * 12.0, 0.0))
		npc.kill_y = kill_y
		npc.fell_out_of_world.connect(npc.queue_free)
		npc.setup(definition, home.x, rng.randi())
		npc.player = player
		npc.hostile = hostile
		if player != null and absf(npc.global_position.x - player.global_position.x) >= awake_distance:
			npc.process_mode = Node.PROCESS_MODE_DISABLED  # far: asleep from the start (wake_near)
		_watch(npc)
		group.append(npc)
	for npc: NpcController in group:
		npc.mates = group.filter(func(other: Variant) -> bool: return other != npc)
	return group


## Refills emptied spots the player has kept away from (see respawn_time): call now and
## then with the player's x (global) and the seconds since the last call.
func update_respawns(player_x: float, elapsed: float) -> void:
	var kinds: Array[NpcDefinition] = _kinds()
	for record: Dictionary in _spots:
		var home: Vector2 = record.home
		if absf(home.x - player_x) < respawn_distance:
			record.away = 0.0
			continue
		record.away = float(record.away) + elapsed
		if float(record.away) < respawn_time:
			continue
		if not bool(record.loaded):
			# Unloaded: a fresh group is there when its segment loads again.
			if int(record.alive) == 0:
				record.seed = _respawn_rng.randi()
				record.alive = -1
				record.away = 0.0
			continue
		if _any_alive(record.members):
			continue
		record.seed = _respawn_rng.randi()
		record.members = _spawn_group(home, float(record.kill_y), kinds, _seeded(int(record.seed)))
		record.away = 0.0
		for npc: Node in record.members:
			(npc as Node).process_mode = Node.PROCESS_MODE_DISABLED  # far away: asleep (wake_near)


## Whether any of [param members] is still there and alive.
func _any_alive(members: Array) -> bool:
	for member: Variant in members:
		if is_instance_valid(member) and not (member as NpcController).is_dead():
			return true
	return false


## Pauses NPCs farther than awake_distance from [param x] (global) and wakes the rest.
func wake_near(x: float) -> void:
	for child: Node in get_children():
		var npc: Node2D = child as Node2D
		if npc == null or npc.has_meta(&"unloading"):
			continue
		var awake: bool = absf(npc.global_position.x - x) < awake_distance
		npc.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED


## Removes every NPC (and their droppings) and forgets the group spots.
func clear() -> void:
	_clears += 1
	_spots.clear()
	if droppings != null:
		droppings.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func _watch(npc: NpcController) -> void:
	npc.died.connect(func(dead: NpcController) -> void: npc_died.emit(dead))
	npc.decapitated.connect(func(dead: NpcController) -> void: npc_decapitated.emit(dead))
	npc.aggroed.connect(func(who: NpcController, target: Node2D) -> void: npc_aggroed.emit(who, target))
	var combat: PlayerCombat = npc.get_node_or_null(^"Combat") as PlayerCombat
	if combat != null:
		combat.swing_started.connect(func(_weapon: MeleeWeapon, heavy: bool) -> void:
			npc_swing_started.emit(npc, heavy))
		combat.hit_landed.connect(func(target: Node2D, hit: MeleeHit) -> void:
			npc_hit_landed.emit(npc, target, hit))
		combat.shot_fired.connect(func(gun: Gun, muzzle: Vector2, end: Vector2, normal: Vector2, struck: Node2D) -> void:
			npc_shot_fired.emit(npc, gun, muzzle, end, normal, struck))
		combat.gun_clicked.connect(func(at: Vector2) -> void: npc_gun_clicked.emit(npc, at))
	if dust != null:
		dust.watch(npc.rig)
	if droppings != null:
		npc.pooped.connect(droppings.drop)
	if footsteps != null:
		npc.rig.footstep.connect(func(at: Vector2, strength: float, draw_z: int) -> void:
			if _on_screen(at):
				footsteps.play_step(at, strength, footstep_volume_db))
		# Jumps and landings sound as the player's do (on screen, footstep_volume_db quieter).
		npc.jumped.connect(func() -> void:
			if _on_screen(npc.global_position):
				footsteps.play_jump(npc.global_position, footstep_volume_db))
		npc.rig.landed.connect(func(at: Vector2, strength: float, _z: int) -> void:
			if _on_screen(at):
				footsteps.play_impact(at, strength, footstep_volume_db))
		npc.rig.impacted.connect(func(at: Vector2, _normal: Vector2, strength: float, _z: int) -> void:
			if _on_screen(at):
				footsteps.play_impact(at, strength, footstep_volume_db))


func _on_screen(point: Vector2) -> bool:
	var screen_point: Vector2 = get_canvas_transform() * point
	return get_viewport_rect().grow(32.0).has_point(screen_point)
