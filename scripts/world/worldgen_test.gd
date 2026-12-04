extends Node2D
## Test level: generates an endless world, drops the player in the middle of its first
## segment, and lets you try new seeds.
##
## The world is made of segments ([GeneratedWorld]s side by side, each settings.width
## columns): the first is the level's own GeneratedWorld node; whenever the player gets
## within [member stream_ahead_columns] of either end, another is generated and joined on
## there (each with its own bandits and coins). A segment joins its neighbor at the same
## height (flat ends); one on the left is generated starting there and then mirrored.

## 0 picks a random seed on start.
@export var start_seed: int = 221224
## A new segment is added when the player is this many columns from the world's end.
@export var stream_ahead_columns: int = 60
## Gold coins scattered over each new world: one cluster per this many columns, each
## cluster 1 to max_coin_cluster coins side by side.
@export var coin: PickupDefinition
@export var columns_per_coin_cluster: int = 7
@export var max_coin_cluster: int = 3
## What lootable things hold (rolled once per thing, the first time it's looted): their
## "loot_table" metadata (crates), else this (bushes).
@export var bush_loot: LootTable

@onready var _world: GeneratedWorld = $GeneratedWorld
@onready var _player: PlayerController = $Player
@onready var _camera: FollowCamera = $Camera
@onready var _wind: Wind = $Wind
@onready var _atmosphere: Atmosphere = $Atmosphere
@onready var _info: Label = $Hud/Info
@onready var _hud: CanvasLayer = $Hud
@onready var _pickups: PickupManager = $Pickups
@onready var _dust: DustPuffs = $Dust
@onready var _footsteps: FootstepAudio = $Footsteps
@onready var _game_hud: GameHud = $GameHud
@onready var _hover: InteractionHover = $InteractionHover
@onready var _npcs: NpcSpawner = $Npcs
@onready var _impacts: ImpactEffects = $Impacts
@onready var _damage_numbers: DamageNumbers = $DamageNumbers
@onready var _pickup_fly: PickupFly = $PickupFly

var _seed: int = 0
## Segments by index (0 = the first, negative to the left): index -> GeneratedWorld.
var _segments: Dictionary = {}
var _first: int = 0
var _last: int = 0
## Where the player (re)spawns: the middle of segment 0, and its column there.
var _spawn_point: Vector2 = Vector2.ZERO
var _spawn_column: int = 0
## A segment is being built (over several frames); no other starts meanwhile.
var _building: bool = false
## Bumped by each new world, so a segment still building for an old one is dropped.
var _world_generation: int = 0
var _gold: int = 0
var _loot_rng := RandomNumberGenerator.new()
var _loot: Dictionary = {}  # looted node -> Inventory


func _ready() -> void:
	InputDefaults.ensure()
	_wind.materials = _wind.materials + _world.get_mesa_plant_materials()
	_atmosphere.add_sky_users(_world.get_hazed_materials())
	_player.fell_out_of_world.connect(_respawn)
	_npcs.npc_died.connect(_on_npc_died)
	_pickups.collected.connect(_on_pickup_collected)
	_dust.watch(_player.rig)
	_footsteps.watch(_player.rig)
	_hover.interacted.connect(_on_interacted)
	_game_hud.loot.visibility_changed.connect(func() -> void:
		if not _game_hud.loot.visible:
			_hover.set_selected(null))
	_loot_rng.randomize()
	_game_hud.bind(_player.get_node(^"Inventory"))
	var combat: PlayerCombat = _player.get_node_or_null(^"Combat")
	if combat != null:
		combat.swing_started.connect(_on_swing_started)
		combat.hit_landed.connect(_on_hit_landed)
	_start_world(start_seed if start_seed != 0 else _random_seed())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_world"):
		_start_world(_random_seed())
	elif event.is_action_pressed(&"toggle_hud"):
		_hud.visible = not _hud.visible


## Clicking (or F on) a hovered thing opens its loot. While its loot panel is open it
## stays highlighted; once looted empty, its tooltip says "(Empty)".
func _on_interacted(target: Node2D) -> void:
	if target.has_meta(&"pickup_item"):
		_take(target)
		return
	# Clicking the open thing again takes everything in it ("Click to loot all").
	if _game_hud.loot.visible and _game_hud.loot.get_source() == target and _loot.has(target) 			and not (_loot[target] as Inventory).is_empty():
		_game_hud.take_all_loot()
		return
	if not _loot.has(target):
		var table: LootTable = target.get_meta(&"loot_table", bush_loot)
		var contents: Inventory = table.roll(_loot_rng) if table != null else Inventory.new()
		_loot[target] = contents
		var mark_empty := func() -> void:
			if is_instance_valid(target):
				target.set_meta(&"interact_note", "Empty" if contents.is_empty() else "")
		contents.changed.connect(mark_empty)
		mark_empty.call()
	_game_hud.toggle_loot(str(target.get_meta(&"interact_name", "")), target, _player, _loot[target])
	_hover.set_selected(target if _game_hud.loot.visible else null, _game_hud.loot)


## Picks up a thing lying in the world (its "pickup_item" metadata) into the backpack, if
## it fits: it flies to the player, shrinking (PickupFly), and its owner removes it.
func _take(target: Node2D) -> void:
	var item: ItemDefinition = target.get_meta(&"pickup_item")
	var inventory: PlayerInventory = _player.get_node(^"Inventory")
	if inventory.pick_up(ItemStack.new(item, 1)) > 0:
		return  # no room
	var owner_node: Object = target.get_meta(&"pickup_owner", null)
	if target is Sprite2D:
		_pickup_fly.fly(target as Sprite2D, _player)
	if owner_node != null and owner_node.has_method(&"take"):
		owner_node.call(&"take", target)
	else:
		target.queue_free()


func _random_seed() -> int:
	return randi_range(1, 999999)


## A sword hit something: the impact burst, and a zoom punch on heavy hits.
func _on_hit_landed(target: Node2D, hit: MeleeHit) -> void:
	_impacts.spawn(hit.point, hit.direction, hit.strength, (target as CanvasItem).z_index)
	_damage_numbers.spawn(hit.point + Vector2(0.0, -10.0), hit.damage, hit.heavy, hit.direction)
	# A pop like the swing's: a quick hit's size, a heavy one by its strength.
	_camera.zoom_pop(hit.strength if hit.heavy else _camera.pop_quick_share)


func _on_swing_started(_weapon: MeleeWeapon, heavy: bool) -> void:
	_camera.zoom_pop(1.0 if heavy else _camera.pop_quick_share)


func _respawn() -> void:
	_player.spawn_at(_spawn_point)
	_camera.snap_to_target()


# --- The endless world ---------------------------------------------------------------

## A new world from [param world_seed]: drops every segment but the first, rebuilds that
## one, and puts the player in its middle.
func _start_world(world_seed: int) -> void:
	_seed = world_seed
	_world_generation += 1
	_building = false
	for index: int in _segments:
		var segment: GeneratedWorld = _segments[index]
		if segment != _world:
			segment.queue_free()
	_segments = {0: _world}
	_first = 0
	_last = 0
	_pickups.clear()
	_npcs.clear()
	_loot.clear()
	_world.position = Vector2.ZERO
	_world.generate(_segment_seed(0))
	_spawn_column = _middle_column(_world.layout)
	_spawn_point = _world.get_surface_position(_spawn_column)
	_on_segment_added(_world, _spawn_column)
	_respawn()
	_update_info()


## Adds segments while the player is near either end of the world.
func _physics_process(_delta: float) -> void:
	if _world.layout == null:
		return
	var x: float = _player.global_position.x
	if Engine.get_physics_frames() % 20 == 0:
		_npcs.wake_near(x)
		_pickups.wake_near(x)
	if _building:
		return
	var ahead: float = stream_ahead_columns * 64.0
	var right: GeneratedWorld = _segments[_last]
	if x > right.global_position.x + right.get_width() - ahead:
		_add_segment(_last + 1)
	var left: GeneratedWorld = _segments[_first]
	if x < left.global_position.x + ahead:
		_add_segment(_first - 1)


## Generates segment [param index] (next to the world's left or right end) and joins it on.
## Built over several frames (it is still well off screen), then given its coins and bandits.
func _add_segment(index: int) -> void:
	_building = true
	var generation: int = _world_generation
	var segment: GeneratedWorld = (load(_world.scene_file_path) as PackedScene).instantiate()
	segment.name = "GeneratedWorld%s%d" % ["L" if index < 0 else "R", absi(index)]
	segment.share_materials_from = _world
	var width: float = _world.get_width()
	segment.position = Vector2(index * width, 0.0)
	_world.add_sibling(segment)
	var neighbor: WorldLayout = (_segments[_last if index > _last else _first] as GeneratedWorld).layout
	var layout: WorldLayout
	if index > _last:
		layout = WorldGenerator.new().generate(segment.settings, _segment_seed(index), neighbor.surface[neighbor.width() - 1])
	else:
		layout = WorldGenerator.new().generate(segment.settings, _segment_seed(index), neighbor.surface[0]).mirrored()
	await segment.build_over_frames(layout)
	if generation != _world_generation:
		segment.queue_free()  # a new world started meanwhile
		return
	if index > _last:
		_last = index
	else:
		_first = index
	_segments[index] = segment
	await _on_segment_added(segment, -1, true)
	_building = false


## A segment was built: its bushes wobble, it gets coins and bandits, the camera and the
## fall-out line cover it. [param spread]: coins and bandits in separate frames.
func _on_segment_added(segment: GeneratedWorld, clear_column: int, spread: bool = false) -> void:
	var plant_wobble: PlantWobble = get_node_or_null(^"PlantWobble") as PlantWobble
	if plant_wobble != null:
		plant_wobble.add_world(segment)
	if spread:
		await get_tree().process_frame
	_scatter_coins(segment, clear_column)
	if spread:
		await get_tree().process_frame
	_npcs.populate(segment, segment.layout, clear_column)
	_npcs.wake_near(_player.global_position.x)
	_pickups.wake_near(_player.global_position.x)
	_update_info()
	var bounds: Rect2 = (_segments[_first] as GeneratedWorld).get_bounds()
	bounds = bounds.merge((_segments[_last] as GeneratedWorld).get_bounds())
	_camera.set_bounds(bounds)
	_player.kill_y = bounds.end.y


func _segment_seed(index: int) -> int:
	return _seed if index == 0 else hash(Vector2i(_seed, index)) & 0x7fffffff


## The column nearest the middle of [param layout] with ground and no crate on it.
func _middle_column(layout: WorldLayout) -> int:
	var crate_columns: Dictionary = {}
	for cell: Vector2i in layout.crates:
		crate_columns[cell.x] = true
	var middle: int = layout.width() / 2
	for offset: int in layout.width():
		for column: int in [middle + offset, middle - offset]:
			if column >= 0 and column < layout.width() and layout.has_ground(column) \
					and not crate_columns.has(column):
				return column
	return middle


## A dead NPC may drop coins (its definition's chance and count): they pop out of the body
## and come to rest on the ground under them.
func _on_npc_died(npc: NpcController) -> void:
	var definition: NpcDefinition = npc.definition
	if coin == null or definition == null or randf() >= definition.coin_drop_chance:
		return
	var count: int = randi_range(definition.coin_drop_count.x, maxi(definition.coin_drop_count.y, definition.coin_drop_count.x))
	for i: int in count:
		var at: Vector2 = npc.global_position + Vector2(randf_range(-26.0, 26.0), 0.0)
		var pickup: Pickup = _pickups.spawn(coin, at, npc.z_index + 5)
		pickup.pop(randf_range(260.0, 420.0))


func _scatter_coins(segment: GeneratedWorld, clear_column: int) -> void:
	if coin == null:
		return
	var layout: WorldLayout = segment.layout
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.world_seed
	# Not right where the player appears.
	var skip: Array[int] = []
	if clear_column >= 0:
		for column: int in range(clear_column - 2, clear_column + 3):
			skip.append(column)
	var clusters: int = maxi(layout.width() / maxi(columns_per_coin_cluster, 1), 1)
	for spot: Dictionary in segment.get_pickup_spots(clusters, rng, skip):
		var count: int = rng.randi_range(1, maxi(max_coin_cluster, 1))
		for i: int in count:
			var offset := Vector2((float(i) - float(count - 1) * 0.5) * 30.0, 0.0)
			_pickups.spawn(coin, (spot.position as Vector2) + offset, int(spot.stand_z) + 5)


func _on_pickup_collected(definition: PickupDefinition, amount: int) -> void:
	if definition.id == &"gold":
		_gold += amount
		_game_hud.set_gold(_gold)
		_update_info()


func _update_info() -> void:
	_info.text = "Seed %d    Gold: %d\nA/D: move   Space: jump   Shift: run   S: crouch   1: sword   2: shield   LMB: swing (hold: heavy)   RMB: block (shield)   Mouse: look   Page Up/Down: zoom   E: equipment   B: backpack   Click / F: loot (hovered bush or crate)   N: new world (new bandits too)   Esc: close windows / show or hide debug UI" \
		% [_seed, _gold]
