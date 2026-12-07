class_name NpcSpawner
extends Node2D
## Puts groups of NPCs into a generated world: one group per [member columns_per_group]
## columns, at random resting spots (ground or mesa tops, never on crates), each group
## [member NpcDefinition.min_group_size] to max_group_size members of one definition.
## Members are children of this node; [method clear] removes them. Kinds of NPC are data
## ([NpcDefinition]); this knows none by name.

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

var _count: int = 0
## The player, handed to every NPC (who they watch for and fight). Set by the level.
var player: Node2D


## Adds groups to [param world] (a segment just built from [param layout]), leaving the
## columns around [param clear_column] free (-1: none). Others' NPCs stay: see [method clear].
func populate(world: GeneratedWorld, layout: WorldLayout, clear_column: int = -1) -> void:
	var kinds: Array[NpcDefinition] = definitions.duplicate()
	if enemies != null:
		kinds.append_array(enemies.enemies)
	if npc_scene == null or kinds.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.world_seed * 7919 + 17  # its own sequence, the same for a seed
	var skip: Array[int] = []
	if clear_column >= 0:
		for column: int in range(clear_column - keep_clear, clear_column + keep_clear + 1):
			skip.append(column)
	var kill_y: float = world.get_bounds().end.y
	var groups: int = maxi(layout.width() / maxi(columns_per_group, 1), 1)
	for spot: Dictionary in world.get_pickup_spots(groups, rng, skip):
		var definition: NpcDefinition = kinds[rng.randi_range(0, kinds.size() - 1)]
		if definition == null:
			continue
		var size: int = rng.randi_range(maxi(definition.min_group_size, 1),
			maxi(definition.max_group_size, definition.min_group_size))
		var home: Vector2 = spot.position
		var group: Array = []
		# The whole group is hostile or not (NpcDefinition.hostile_chance).
		var hostile: bool = rng.randf() < definition.hostile_chance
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
			_watch(npc)
			group.append(npc)
		for npc: NpcController in group:
			npc.mates = group.filter(func(other: Variant) -> bool: return other != npc)


## Pauses NPCs farther than awake_distance from [param x] (global) and wakes the rest.
func wake_near(x: float) -> void:
	for child: Node in get_children():
		var npc: Node2D = child as Node2D
		if npc == null:
			continue
		var awake: bool = absf(npc.global_position.x - x) < awake_distance
		npc.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED


## Removes every NPC (and their droppings).
func clear() -> void:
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
