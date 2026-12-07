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
## Smaller silver coins mixed in (2026-12-07): this share of the scattered and dropped
## coins is silver. A silver coin is worth 1, a gold one 5 (each definition's amount); both
## add to the gold count.
@export var silver_coin: PickupDefinition = preload("res://resources/pickups/silver_coin.tres")
@export_range(0.0, 1.0) var silver_share: float = 0.7
@export var columns_per_coin_cluster: int = 7
@export var max_coin_cluster: int = 3
## Coins a dead NPC drops stay out of walls: walls within coin_wall_reach (px) either side
## of the body bound where they fly (coin_room px short of the wall), and with a wall
## closer than coin_wall_clear (px) on one side only, they all fly the other way.
@export var coin_wall_reach: float = 240.0
@export var coin_room: float = 16.0
@export var coin_wall_clear: float = 150.0
## What lootable things hold (rolled once per thing, the first time it's looted): their
## "loot_table" metadata (crates), else this (bushes).
@export var bush_loot: LootTable
## A cut-off head's neck spurts blood this many times, this far apart (s).
@export var decapitation_spurts: int = 6
@export var decapitation_spurt_gap: float = 0.12
## What a dying NPC held is thrown away from the player: sideways and upward speed
## (px/s, min/max) and spin (rad/s, min/max, either way). See FallingGear.
@export var drop_side_speed: Vector2 = Vector2(80.0, 260.0)
@export var drop_up_speed: Vector2 = Vector2(280.0, 480.0)
@export var drop_spin: Vector2 = Vector2(5.0, 11.0)
## A stomp knocks NPCs within this far (px along x; weakest stomp, full stomp) and this
## far above or below the landing.
@export var stomp_radius: Vector2 = Vector2(140.0, 300.0)
@export var stomp_reach_height: float = 120.0
## A lunge into an NPC shoves it this hard (0..1, see NpcController.shoved_by); the
## lunge stops short.
@export_range(0.0, 1.0) var lunge_shove: float = 0.22
## Chance each NPC a stomp knocks grunts (its hurt sound).
@export_range(0.0, 1.0) var stomp_grunt_chance: float = 0.5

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
@onready var _combat_audio: CombatAudio = $CombatAudio
@onready var _music: MusicDirector = $Music
@onready var _blood: BloodEffects = $Blood
@onready var _haze: BattleHaze = $BattleHaze
@onready var _player_blood: BloodStains = $PlayerBlood
@onready var _kill_cam: KillCam = $KillCam
var _falling_gear: FallingGear
var _screen_blood: ScreenBlood
var _bloodlust: Bloodlust
var _debris: GroundDebris
var _lunge_hits: Array[Node] = []  # NPCs the current lunge has shoved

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
	_npcs.npc_decapitated.connect(_on_npc_decapitated)
	_npcs.player = _player
	_falling_gear = FallingGear.new()
	_falling_gear.name = "FallingGear"
	_falling_gear.dust = _dust
	_falling_gear.sounds = _footsteps
	add_child(_falling_gear)
	_screen_blood = ScreenBlood.new()
	_screen_blood.name = "ScreenBlood"
	add_child(_screen_blood)
	_bloodlust = Bloodlust.new()
	_bloodlust.name = "Bloodlust"
	add_child(_bloodlust)
	_debris = GroundDebris.new()
	_debris.name = "GroundDebris"
	for i: int in 6:
		_debris.textures.append(load("res://assets/effects/dirt/dirt_%d.png" % (i + 1)))
	add_child(_debris)
	_dust.debris = _debris
	_npcs.npc_hit_landed.connect(func(_npc: NpcController, target: Node2D, hit: MeleeHit) -> void:
		_on_hit_landed(target, hit))
	_npcs.npc_swing_started.connect(_on_npc_swing_started)
	_npcs.npc_aggroed.connect(func(_npc: NpcController, _target: Node2D) -> void: _music.notify_hit())
	_pickups.collected.connect(_on_pickup_collected)
	_dust.watch(_player.rig)
	_player_blood.track(_player.rig)
	_footsteps.watch(_player.rig)
	_player.jumped.connect(func() -> void: _footsteps.play_jump(_player.global_position))
	_player.stomped.connect(_on_player_stomped)
	_player.lunged.connect(_on_player_lunged)
	_player.stomp_started.connect(func() -> void: _footsteps.play_jump(_player.global_position))
	_hover.interacted.connect(_on_interacted)
	_game_hud.loot.visibility_changed.connect(func() -> void:
		if not _game_hud.loot.visible:
			_hover.set_selected(null))
	_game_hud.loot.closing_started.connect(func() -> void: _hover.set_selected(null))
	_loot_rng.randomize()
	_game_hud.bind(_player.get_node(^"Inventory"))
	var combat: PlayerCombat = _player.get_node_or_null(^"Combat")
	if combat != null:
		combat.swing_started.connect(_on_swing_started)
		combat.hit_landed.connect(_on_hit_landed)
		combat.item_swapped.connect(func(_item: HandItem, _drawn: bool) -> void: _game_hud.play_item_sound())
	_start_world(start_seed if start_seed != 0 else _random_seed())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_world"):
		_start_world(_random_seed())
	elif event.is_action_pressed(&"debug_rain"):
		var weather: Weather = get_node_or_null(^"Weather") as Weather
		if weather != null:
			weather.toggle_test_rain()
	elif event.is_action_pressed(&"toggle_hud"):
		_hud.visible = not _hud.visible


## Clicking (or F on) a hovered thing opens its loot. While its loot panel is open it
## stays highlighted; once looted empty, its tooltip says "(Empty)".
func _on_interacted(target: Node2D) -> void:
	if target.has_meta(&"pickup_item"):
		_take(target)
		return
	# Clicking the open thing again takes everything in it ("Click to loot all").
	if _game_hud.loot.is_open() and _game_hud.loot.get_source() == target and _loot.has(target) 			and not (_loot[target] as Inventory).is_empty():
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
	_hover.set_selected(target if _game_hud.loot.is_open() else null, _game_hud.loot)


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


## A sword hit something (the player's on an NPC, or an NPC's on the player): the impact
## burst, a cloud of dust off the body, blood (drops, a splat, stains where it lands; on the
## player; the battle haze), the splat sound (and sometimes a grunt), a damage number (on
## something with health), maybe a slow-motion kill cam, a camera pop; it starts (or keeps
## up) the combat music. A blow on a shield: see _on_blow_blocked.
func _on_hit_landed(target: Node2D, hit: MeleeHit) -> void:
	if hit.blocked:
		_on_blow_blocked(target, hit)
		return
	_impacts.spawn(hit.point, hit.direction, hit.strength, (target as CanvasItem).z_index)
	var target_rig: CanvasItem = target.get(&"rig") as CanvasItem
	var draw_z: int = target.z_index + (target_rig.z_index if target_rig != null else 0)
	_dust.puff_hit(hit.point, hit.direction, hit.strength, draw_z)
	_blood.bleed(hit.point, hit.direction, hit.strength, draw_z, target.z_index)
	_haze.add_blow(hit.point, hit.strength)
	if target == _player:
		_player_blood.add_hurt(hit.strength)  # much bloodier from blows taken
		_screen_blood.flash(hit.strength)
		_bloodlust.notify_combat()
	else:
		_player_blood.add_blow(hit.strength)
		_bloodlust.add_hit(hit.strength)  # NPCs don't hit each other: the player's blow
	_combat_audio.play_hit(hit.point, hit.strength)
	_combat_audio.play_grunt(hit.point)
	_music.notify_hit()
	var health: Variant = target.get(&"health")
	if health != null:
		_damage_numbers.spawn(hit.point + Vector2(0.0, -10.0), hit.damage, hit.heavy, hit.direction)
	# Sometimes a charged kill amid a lot of blood plays in slow motion, zoomed in.
	if hit.heavy and health != null and float(health) <= 0.0 and hit.attacker == _player:
		_kill_cam.on_kill(hit.point, true)
	# A pop like the swing's: a quick hit's size, a heavy one by its strength.
	_camera.zoom_pop(hit.strength if hit.heavy else _camera.pop_quick_share)


## A blow stopped by a shield: sparks off the shield (a smaller burst), a little dust, the
## block sound, a small camera pop. No blood, no damage. A heavy blow that broke the guard:
## the full burst, more dust, a heavy hit's camera pop.
func _on_blow_blocked(target: Node2D, hit: MeleeHit) -> void:
	var target_rig: CanvasItem = target.get(&"rig") as CanvasItem
	var draw_z: int = target.z_index + (target_rig.z_index if target_rig != null else 0)
	var share: float = 1.0 if hit.guard_broken else 0.6
	_impacts.spawn(hit.point, hit.direction, hit.strength * share, (target as CanvasItem).z_index)
	_dust.puff_hit(hit.point, hit.direction, hit.strength * (0.8 if hit.guard_broken else 0.4), draw_z)
	_combat_audio.play_block(hit.point, hit.strength)
	_music.notify_hit()
	_bloodlust.notify_combat()
	_camera.zoom_pop(hit.strength if hit.guard_broken else _camera.pop_quick_share * 0.6)


## An NPC's swing: its sound, if it is near the player (heard like his own).
## The player came down from a stomp: a big dust cloud, a thud, the view pops (zoom_pop),
## and NPCs near enough are knocked away (harder the stronger the stomp and the closer).
func _on_player_stomped(at: Vector2, strength: float, drop: float) -> void:
	var draw_z: int = _player.z_index + _player.rig.z_index
	_dust.puff_stomp(at, strength, draw_z, drop)
	_dust.puff_impact(at, Vector2.UP, strength, draw_z + 5)
	_footsteps.play_stomp(at, strength)
	_camera.zoom_pop(strength)  # the same pop as a heavy hit's, by the stomp's strength
	var radius: float = lerpf(stomp_radius.x, stomp_radius.y, strength)
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc == null or not npc.is_physics_processing():
			continue
		var offset: Vector2 = npc.global_position - at
		if absf(offset.y) > stomp_reach_height or absf(offset.x) > radius:
			continue
		npc.shoved_by(at, strength * (1.0 - 0.6 * absf(offset.x) / radius), _player)
		if randf() < stomp_grunt_chance:
			_combat_audio.play_grunt_now(npc.global_position + Vector2(0.0, -110.0))


## The player dodged (a lunge: a low sideways hop): a kick of dust (and dirt) behind his
## feet and the jump sound. The landing makes its own dust and thud.
func _on_player_lunged(direction: int) -> void:
	_lunge_hits.clear()
	if not _player.is_on_floor():
		return
	var at: Vector2 = _player.global_position
	var draw_z: int = _player.z_index + _player.rig.z_index
	_dust.puff_impact(at - Vector2(float(direction) * 12.0, 0.0), Vector2(-float(direction) * 0.8, -1.0), 0.55, draw_z)
	_footsteps.play_jump(at)


## While the player lunges, an NPC he runs into is shoved away once, and the lunge stops short.
func _check_lunge() -> void:
	if not _player.is_lunging():
		return
	var side: float = float(_player.get_lunge_side())
	var at: Vector2 = _player.global_position
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc == null or not npc.is_physics_processing() or _lunge_hits.has(npc):
			continue
		var dx: float = npc.global_position.x - at.x
		if absf(npc.global_position.y - at.y) > 100.0 or absf(dx) > 70.0 or (dx * side < 0.0 and absf(dx) > 25.0):
			continue
		_lunge_hits.append(npc)
		npc.shoved_by(at - Vector2(side * 40.0, 0.0), lunge_shove, _player)
		_combat_audio.play_grunt(npc.global_position + Vector2(0.0, -110.0))
		_dust.puff_hit(npc.global_position + Vector2(-side * 14.0, -80.0), Vector2(side, 0.0), 0.4, npc.z_index + npc.rig.z_index)
		_camera.zoom_pop(_camera.pop_quick_share * 0.5)
		_player.end_lunge()


## Combat music stays on while an NPC is fighting the player (closing in counts, not only blows).
func _keep_combat_music() -> void:
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc != null and npc.is_physics_processing() and npc.get_target() == _player:
			_music.notify_hit()
			return


func _on_npc_swing_started(npc: NpcController, heavy: bool) -> void:
	if npc.global_position.distance_to(_player.global_position) < 1400.0:
		_combat_audio.play_swing(npc.global_position + Vector2(0.0, -90.0 * npc.rig.size), heavy)
	_music.notify_swing()


func _on_swing_started(_weapon: MeleeWeapon, heavy: bool) -> void:
	_camera.zoom_pop(1.0 if heavy else _camera.pop_quick_share)
	_combat_audio.play_swing(_player.global_position + Vector2(0.0, -90.0), heavy)
	_music.notify_swing()
	if _music.is_in_combat():
		_player_blood.keep()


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
	_blood.clear()
	_haze.clear()
	_bloodlust.clear()
	_debris.clear()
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
	_check_lunge()
	if Engine.get_physics_frames() % 20 == 0:
		_npcs.wake_near(x)
		_pickups.wake_near(x)
		_keep_combat_music()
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


## A head came off: the neck spurts blood a few times, weaker each time, along the neck.
func _on_npc_decapitated(npc: NpcController) -> void:
	for i: int in decapitation_spurts:
		if not is_instance_valid(npc):
			return
		var neck: Transform2D = npc.get_neck()
		var draw_z: int = npc.z_index + npc.rig.z_index
		# bleed() sends most drops back against its direction: spray them out of the neck.
		_blood.bleed(neck.origin, -neck.x, lerpf(1.0, 0.25, float(i) / maxf(decapitation_spurts - 1, 1)),
				draw_z, npc.z_index)
		await get_tree().create_timer(decapitation_spurt_gap).timeout


## A dying NPC lets go of what it held: each item is thrown up and away from the player,
## spinning, and falls, bounces and fades (FallingGear).
func _drop_held(npc: NpcController) -> void:
	var combat: PlayerCombat = npc.get_node_or_null(^"Combat") as PlayerCombat
	if combat == null or _falling_gear == null:
		return
	var away: float = signf(npc.global_position.x - _player.global_position.x)
	if away == 0.0:
		away = 1.0
	for item: Dictionary in combat.release_held():
		var velocity := Vector2(away * randf_range(drop_side_speed.x, drop_side_speed.y) + randf_range(-60.0, 60.0),
			-randf_range(drop_up_speed.x, drop_up_speed.y))
		_falling_gear.drop(item.texture, item.transform, int(item.z), velocity,
			randf_range(drop_spin.x, drop_spin.y) * (1.0 if randf() < 0.5 else -1.0))


## A dead NPC may drop coins (its definition's chance and count): they pop out of the body
## and come to rest on the ground under them, never into a wall: they fly away from a wall
## close on one side, and bounce off walls within reach (see coin_wall_reach).
func _on_npc_died(npc: NpcController) -> void:
	_drop_held(npc)
	var definition: NpcDefinition = npc.definition
	if definition != null and definition.xp > 0:
		var chest: Node2D = npc.rig.find_child("Torso", true, false) as Node2D
		_damage_numbers.spawn_xp(chest.global_position if chest != null else npc.global_position + Vector2(0.0, -90.0),
			definition.xp)
	if coin == null or definition == null or randf() >= definition.coin_drop_chance:
		return
	var count: int = randi_range(definition.coin_drop_count.x, maxi(definition.coin_drop_count.y, definition.coin_drop_count.x))
	var hip: Node2D = npc.rig.find_child("Hip", true, false) as Node2D
	var from: Vector2 = Vector2(hip.global_position.x, npc.global_position.y) if hip != null else npc.global_position
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var left: float = _wall_distance(space, from, -1.0, npc.z_index)
	var right: float = _wall_distance(space, from, 1.0, npc.z_index)
	var limits := Vector2(from.x - left + coin_room, from.x + right - coin_room)
	if limits.x > limits.y:
		limits = Vector2.ONE * (limits.x + limits.y) * 0.5
	# A wall close on one side only: every coin flies the other way.
	var away: float = 0.0
	if left < coin_wall_clear and right >= coin_wall_clear:
		away = 1.0
	elif right < coin_wall_clear and left >= coin_wall_clear:
		away = -1.0
	for i: int in count:
		# They burst out of the body to either side, up, and land around it.
		var side: float = (float(i) - float(count - 1) * 0.5) + randf_range(-0.6, 0.6)
		if away != 0.0:
			side = away * (absf(side) + randf_range(0.3, 0.8))
		var x: float = clampf(from.x + randf_range(-8.0, 8.0), limits.x, limits.y)
		var pickup: Pickup = _pickups.spawn(_pick_coin(), Vector2(x, from.y), npc.z_index + 5)
		pickup.pop(randf_range(380.0, 520.0), clampf(side * 70.0, -110.0, 110.0), limits)


## How far (px, up to coin_wall_reach) the nearest wall is from [param from] (on the
## ground) toward [param direction] (-1 left, 1 right), anywhere from just above the ground
## to a coin's flight height. One-way surfaces (crates, mesa tops) and surfaces at other
## depths than [param depth] don't count.
func _wall_distance(space: PhysicsDirectSpaceState2D, from: Vector2, direction: float, depth: int) -> float:
	var nearest: float = coin_wall_reach
	for height: float in [10.0, 45.0, 90.0, 140.0]:
		var start: Vector2 = from + Vector2(0.0, -height)
		var end: Vector2 = from + Vector2(direction * coin_wall_reach, -height)
		var exclude: Array[RID] = []
		for attempt: int in 6:
			var query := PhysicsRayQueryParameters2D.create(start, end, GroundProbe.GROUND_MASK, exclude)
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty():
				break
			var other: CollisionObject2D = hit.collider as CollisionObject2D
			if other != null and int(other.get_meta(&"stand_z", depth)) != depth:
				exclude.append(other.get_rid())  # a surface at another depth
				continue
			if other != null and GroundProbe.is_one_way(other, int(hit.shape)):
				start = (hit.position as Vector2) + Vector2(direction * 2.0, 0.0)  # pass through it
				continue
			nearest = minf(nearest, absf((hit.position as Vector2).x - from.x))
			break
	return nearest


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
			_pickups.spawn(_pick_coin(), (spot.position as Vector2) + offset, int(spot.stand_z) + 5)


func _on_pickup_collected(definition: PickupDefinition, amount: int) -> void:
	# Coins: their amount is their worth in gold (silver 1, gold 5).
	if definition.id == &"gold" or definition.id == &"silver":
		_gold += amount
		_game_hud.set_gold(_gold)
		_update_info()


## A gold coin, or silver_share of the time a silver one.
func _pick_coin() -> PickupDefinition:
	return silver_coin if silver_coin != null and randf() < silver_share else coin


func _update_info() -> void:
	_info.text = "Seed %d    Gold: %d\nA/D: move   Space: jump   Shift: run   S: crouch   1: sword   2: shield   LMB: swing (hold: heavy)   RMB: block (shield)   Mouse: look   Page Up/Down: zoom   E: equipment   B: backpack   Click / F: loot (hovered bush or crate)   N: new world (new bandits too)   Esc: close windows / show or hide debug UI" \
		% [_seed, _gold]
