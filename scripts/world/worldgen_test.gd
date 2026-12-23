extends Node2D
## Test level: generates an endless world, drops the player in the middle of its first
## segment, and lets you try new seeds.
##
## The world is made of segments ([GeneratedWorld]s side by side, each settings.width
## columns): the first is the level's own GeneratedWorld node; whenever the player gets
## within [member stream_load_distance] of a segment that isn't there, it is built (each
## with its own bandits and coins). A segment joins its neighbor at the same height (flat
## ends); one on the left is generated starting there and then mirrored.
## Segments farther than [member stream_unload_distance] are unloaded (all but segment 0,
## the spawn): their nodes, bandits and pickups are freed, and what changed there is kept
## for when they load again: their layout (rebuilt the same), the coins lying there, which
## bushes and crates were looted, and how many of each camp were alive (see NpcSpawner).

## 0 picks a random seed on start.
@export var start_seed: int = 221224
## A segment is built when the player is within this many px of it, and unloaded when he
## is farther than stream_unload_distance (the gap keeps one from loading and unloading
## over and over as he walks back and forth).
@export var stream_load_distance: float = 6000.0
@export var stream_unload_distance: float = 16000.0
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
## What lootable things hold (rolled once per thing, the first time it's looted): bushes
## their forage (GeneratedWorld: "forage_item" and "forage_count" metadata), crates their
## "loot_table" metadata, anything else this.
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
## A stomp also jolts what's near (since 2026-12-14): within stomp_shake_radius px
## sideways (weakest stomp, strongest) and stomp_shake_height px up or down, bushes wobble
## (stomp_bush_kick rad/s), pickups jump (stomp_pickup_speed px/s) and dead bodies bounce
## (stomp_body_speed px/s), all less the farther away.
@export var stomp_shake_radius: Vector2 = Vector2(220.0, 460.0)
@export var stomp_shake_height: float = 160.0
@export var stomp_bush_kick: Vector2 = Vector2(2.5, 5.0)
@export var stomp_pickup_speed: Vector2 = Vector2(160.0, 320.0)
@export var stomp_body_speed: Vector2 = Vector2(260.0, 480.0)
## Living NPCs the stomp doesn't knock away (off its plane, or past stomp_radius) but
## within the shake's reach and stomp_hop_height px up or down hop in place, like the
## pickups: up at stomp_npc_hop px/s (weakest stomp, strongest), less the farther away.
@export var stomp_npc_hop: Vector2 = Vector2(160.0, 300.0)
@export var stomp_hop_height: float = 420.0
## A lunge into an NPC shoves it this hard (0..1, see NpcController.shoved_by); the
## lunge stops short.
@export_range(0.0, 1.0) var lunge_shove: float = 0.22
## Chance each NPC a stomp knocks grunts (its hurt sound).
@export_range(0.0, 1.0) var stomp_grunt_chance: float = 0.5
## Share of a shot's sparks and dirt thrown back toward the shooter; the rest glance off the surface.
@export_range(0.0, 1.0) var shot_back_share: float = 0.7
## The player only gets spattered by a blow on an enemy this near (px from his chest): a
## sword's reach, not a shot from across the screen. His own wounds always bloody him.
@export var spatter_reach: float = 260.0
## The camera's zoom pop on a heavy (charged) sword blow that lands, × its strength.
@export var heavy_hit_pop: float = 1.8
## Chance a swing of the player's makes the blade flash white for a moment.
@export_range(0.0, 1.0) var blade_flash_chance: float = 0.5
## Coins picked up back to back (each within coin_chain_gap s of the last): from the
## coin_flare_from-th on, each has coin_flare_chance of a small white lens flare.
@export var coin_chain_gap: float = 0.7
@export var coin_flare_from: int = 2
@export_range(0.0, 1.0) var coin_flare_chance: float = 0.4
@export_range(0.0, 1.0) var coin_flare_intensity: float = 1.0
@export var coin_flare_size: float = 0.3
## ...turned any way (not near level like the hits'), and up to this far (px) off the coin.
@export var coin_flare_scatter: float = 26.0
## Levelling up: a gold lens flare on his chest this strong and big.
@export_range(0.0, 1.0) var level_up_flare_intensity: float = 0.9
@export var level_up_flare_color: Color = Color(1.0, 0.85, 0.5)
## Gun smoke haze (a second BattleHaze, grey): each shot heats it like a blow of this
## strength, at the muzzle.
@export var smoke_haze_tint: Color = Color(0.8, 0.8, 0.8)
@export_range(0.0, 1.0) var smoke_haze_strength: float = 0.5
## Its own build-up (BattleHaze settings): it shows from about 2 shots at a spot
## (heat_threshold), is at its thickest (max_alpha) by about 9 (heat_full), and fades in
## at alpha_rate. The red haze's are 3, 12, 0.14 and 0.05: grey that faint doesn't show.
@export var smoke_haze_threshold: float = 1.5
@export var smoke_haze_full: float = 8.0
@export_range(0.0, 1.0) var smoke_haze_alpha: float = 0.32
@export var smoke_haze_fade_in: float = 0.15
## Placeholder regions (2026-12-08), shown at the top of the screen: one after another,
## each about region_length m long (± region_jitter, by the seed), the first centered on
## the spawn point; in this order going east (repeating), backwards going west.
@export var regions: Array[WorldRegion] = [
	preload("res://resources/world/regions/blackwood.tres"),
	preload("res://resources/world/regions/rotten_mire.tres"),
	preload("res://resources/world/regions/birch_hollow.tres"),
	preload("res://resources/world/regions/witchs_ford.tres"),
	preload("res://resources/world/regions/barrow_steppe.tres"),
	preload("res://resources/world/regions/crow_ridge.tres"),
	preload("res://resources/world/regions/ashen_fields.tres"),
	preload("res://resources/world/regions/mill_hollow.tres"),
]
@export var region_length: float = 150.0
@export var region_jitter: float = 25.0
## A region with its own trees (WorldRegion.tree_textures, e.g. Birch Hollow's birches)
## blends with its neighbour's over this many m either side of their border: half and
## half at the border, all its own (tree_share) this far in; a few strays either way.
@export var region_tree_blend: float = 20.0
## Each region's colour grade (WorldRegion tint, saturation, brightness) blends into the
## next one's over this many m either side of their border (half and half at it).
@export var region_grade_blend: float = 30.0
## In Nav the region grade eases away (Nav looks the same everywhere), at this rate (1/s),
## and back on leaving.
@export var region_grade_nav_rate: float = 1.5
## Hills on the backdrop, in front of the far mountains (MountainBackdrop): the picture,
## its parallax (share of the camera's movement, sideways and up/down), where its top sits
## (share of the screen height; negative: above the screen's top, as the picture's hills
## fill only its lower third), how far it may rise or sink (share), and its haze.
@export var hills_texture: Texture2D = preload("res://assets/sky/hills.png")
@export var hills_parallax: Vector2 = Vector2(0.12, 0.08)
@export var hills_top_share: float = 0.07
@export var hills_max_rise: float = 0.2
@export_range(0.0, 1.0) var hills_haze: float = 0.15
## Their colours × this at full night (the mountains' is 0.35; nearer and greener, they
## went almost black at that).
@export_range(0.0, 1.0) var hills_night_dim: float = 0.5
## Hovering an NPC (to see its health bar): the box round each NPC that counts (px: width,
## height up from its feet).
@export var npc_hover_size: Vector2 = Vector2(90.0, 180.0)
## Damage that sprays the most blood drops (BloodEffects.drops); less sprays fewer (a quick
## sword hit about 10, a full heavy one about 25, a shot 18).
@export var blood_full_damage: float = 26.0
var _region_grade_off: float = 0.0  # 0..1: how much of the region grade is dropped (Nav)
## World px per meter (2026-12-08): the player is 1.73 m tall, a tile 0.64 m.
@export var pixels_per_meter: float = 100.0
## Dead: how long (s) the body lies before the screen fades out, the fade, and the fade
## back in once he is up again at the spawn point.
@export var death_wait: float = 2.2
@export var death_fade_out: float = 0.7
@export var death_fade_in: float = 1.15
## Lost in Nav, the screen stays black this long (s) before the new run fades in.
@export var nav_lost_black_time: float = 0.8
## The lost screen's words (font sizes): its title, its line, and the prompt under them.
@export var nav_lost_title_size: int = 72
@export var nav_lost_line_size: int = 30
@export var nav_lost_prompt_size: int = 22
## XP a level takes (kills' XP fills the HUD's XP bar).
@export var level_curve: LevelCurve = LevelCurve.new()
## Skill points each level grants (placeholder: nothing spends them yet).
@export var skill_points_per_level: int = 5
## Max health each level adds, for good.
@export var health_per_level: float = 20.0

## Nav's subtitles ("Realm of the wandering dead", "The dead dragged your soul..."): a
## neutral light blue, Nav's own, instead of the usual gold.
@export var nav_text_color: Color = Color(0.74, 0.83, 0.92)
## "The dead dragged your soul into the dark.": a light grey.
@export var nav_lost_text_color: Color = Color(0.8, 0.8, 0.8)
## Dragged toward being lost in Nav, the music slows and deepens: its pitch_scale at the
## brink (1 free); back in the world it is as recorded.
@export var nav_doom_pitch: float = 0.72
## Nav is always day: the clock shows nav_hour (and stops) while in it, and goes back to
## the time he died at on the way out.
@export var nav_hour: float = 12.0
## Back in the body: the white (Nav's merge) flashes away over return_flash s, he gets up
## over get_up_time s and draws his weapons, his heart beats return_beats times
## return_beat_gap s apart (from return_beat_db, return_beat_fade dB quieter each), while
## the world's music fades back in over return_music_fade s.
## The view starts in return_tint (Nav's blue) and fades to its own colours over
## return_tint_time s. NPCs leave him alone until return_spare s after he is up.
@export var return_flash: float = 0.5
@export var get_up_time: float = 0.55
@export var return_tint: Color = Color(0.62, 0.72, 0.92)
@export var return_tint_time: float = 1.6
@export var return_spare: float = 1.0
@export var return_beats: int = 4
@export var return_beat_gap: float = 0.85
@export var return_beat_db: float = 2.0
@export var return_beat_fade: float = 4.0
## Back in the body, the world's music fades in over this long (s) as the white clears.
@export var return_music_fade: float = 1.6

@export_group("Testing")
## Testing Nav: the run starts dead, in Nav at the spawn point, with the body
## debug_nav_body_meters into the next region and debug_nav_souls souls of the slain (in
## the looks of the bandits around the spawn) spread between. Turn off for normal play.
@export var debug_start_in_nav: bool = false
@export var debug_nav_body_meters: float = 40.0
@export var debug_nav_souls: int = 10
## Testing: the soul wakes in Nav at the original spawn point, wherever he died, instead
## of at the start of the region he died in. Turn off for normal play.
@export var debug_nav_from_spawn: bool = true
@export_group("")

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
var _hurt_blur: HurtBlur
var _low_health: LowHealthPulse
var _lost_screen: CanvasLayer  # lost in Nav: the words on the black (made on first use)
var _awaiting_restart: bool = false
var _bloodlust: Bloodlust
var _debris: GroundDebris
var _coin_chain: int = 0  # coins picked up back to back
var _coin_chain_at: float = -INF  # real time (s) of the last
var _gun_fx: GunEffects
var _smoke_haze: BattleHaze
var _ghosts: DeathGhosts
## Nav: where the player's soul goes when he dies (see _on_player_died).
var _nav: NavRealm
## Everyone he has killed since he last crossed Nav: {snapshot (GhostBody.capture), at
## (where its hip was)}; their souls wait for him there.
var _slain: Array[Dictionary] = []
var _base_max_health: float = 100.0
## Where the next crossing starts instead of the region's start (the Nav test start).
var _nav_start: Variant = null
## What the region title shows while in Nav.
var _nav_region: WorldRegion
var _reticle_layer: CanvasLayer
var _inspected: NpcController = null  # the NPC whose health bar hovering shows (see _update_inspected)
var _ui_before_nav: Dictionary = {}  # the test HUD and others: were they shown
var _bounds: Rect2 = Rect2()
## When (s, engine ticks) the player was last in combat (hit, fighting, or an enemy after
## him): his blood starts fading after.
var _last_combat: float = -1000.0
## Food he has eaten that heals over time (he has no other healing over time since
## 2026-12-18: no regeneration out of combat).
var _food_effects := OverTimeEffects.new()
var _level_up: LevelUpEffect
var _heal_glow: LevelUpEffect  # a heart collected: a red level-up glow, no screen hue
## Each looted thing's "+1 ..." lines still up: source -> Array of when (s) each is gone.
var _collect_rows: Dictionary = {}
var _fade: ColorRect
var _return_tint_layer: CanvasLayer
var _quiet_region: bool = false  # the next region shown isn't announced (back from Nav)
var _hour_before_nav: float = -1.0
var _lunge_hits: Array[Node] = []  # NPCs the current lunge has shoved

var _seed: int = 0
var _spawn_known: bool = false  # _spawn_point (and so the regions) is set for this world
## Loaded segments by index (0 = the first, negative to the left): index -> GeneratedWorld.
var _segments: Dictionary = {}
## Every segment's layout made so far, loaded or not: index -> WorldLayout.
var _layouts: Dictionary = {}
## Unloaded segments' lasting pickups (PickupManager.take_between): index -> Array. A
## segment loading with none here is new, and gets its coins scattered.
var _saved_pickups: Dictionary = {}
## Where the player (re)spawns: the middle of segment 0, and its column there.
var _spawn_point: Vector2 = Vector2.ZERO
var _spawn_column: int = 0
## A segment is being built (over several frames); no other starts meanwhile.
var _building: bool = false
## Bumped by each new world, so a segment still building for an old one is dropped.
var _world_generation: int = 0
var _gold: int = 0
var _xp: int = 0
var _skill_points: int = 0
var _level: int = 1
var _loot_rng := RandomNumberGenerator.new()
var _loot: Dictionary = {}  # loot key (see _loot_key) -> Inventory
var _loot_nodes: Dictionary = {}  # loot key -> the bush or crate showing it now
var _loot_full: Dictionary = {}  # loot key -> it still had something in it (for the check)
var _loot_check: LootCheck
var _falling_leaves: FallingLeaves
var _wind_motes: WindMotes
var _mountains: MountainBackdrop
var _hills: MountainBackdrop
var _foreground_trees: ForegroundTrees


func _ready() -> void:
	InputDefaults.ensure()
	_wind.materials = _wind.materials + _world.get_mesa_plant_materials()
	_atmosphere.add_sky_users(_world.get_hazed_materials())
	# Far mountains: on the sky's layer, in front of the sky and behind the clouds.
	_mountains = MountainBackdrop.new()
	_mountains.name = "Mountains"
	_mountains.camera = _camera
	$Background.add_child(_mountains)
	$Background.move_child(_mountains, $Background/Sky.get_index() + 1)
	# Nearer hills in front of them (the same kind of backdrop): moving more with the camera,
	# less hazed.
	_hills = MountainBackdrop.new()
	_hills.name = "Hills"
	_hills.texture = hills_texture
	_hills.camera = _camera
	_hills.parallax = hills_parallax
	_hills.top_share = hills_top_share
	_hills.max_rise = hills_max_rise
	_hills.haze = hills_haze
	_hills.night_dim = hills_night_dim
	$Background.add_child(_hills)
	$Background.move_child(_hills, _mountains.get_index() + 1)
	_atmosphere.add_sky_users([_mountains.get_sky_material(), _hills.get_sky_material()])
	# Big blurred trees in front of everything, rising into view when he is low.
	_foreground_trees = ForegroundTrees.new()
	_foreground_trees.name = "ForegroundTrees"
	_foreground_trees.textures = _world.tree_textures
	_foreground_trees.camera = _camera
	_foreground_trees.surface_at = _surface_y
	add_child(_foreground_trees)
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
	_hurt_blur = HurtBlur.new()
	_hurt_blur.name = "HurtBlur"
	add_child(_hurt_blur)
	_low_health = LowHealthPulse.new()
	_low_health.name = "LowHealthPulse"
	add_child(_low_health)
	_bloodlust = Bloodlust.new()
	_bloodlust.name = "Bloodlust"
	add_child(_bloodlust)
	_debris = GroundDebris.new()
	_debris.name = "GroundDebris"
	for i: int in 6:
		_debris.textures.append(load("res://assets/effects/dirt/dirt_%d.png" % (i + 1)))
	add_child(_debris)
	_dust.debris = _debris
	_ghosts = DeathGhosts.new()
	_ghosts.name = "DeathGhosts"
	_ghosts.look_target = _player
	_ghosts.atmosphere = _atmosphere
	add_child(_ghosts)
	_nav = NavRealm.new()
	_nav.name = "Nav"
	_nav.living = _npcs
	_nav.settings = load("res://resources/nav/nav_settings.tres") as NavSettings
	var sky_clouds: SkyClouds = get_node_or_null(^"Background/Clouds") as SkyClouds
	if sky_clouds != null:
		_nav.cloud_textures = sky_clouds.textures
	add_child(_nav)
	_nav.merging.connect(func(time: float) -> void: _music.set_silent(true, time))  # Nav's music fades with the white
	_nav.returned.connect(_on_nav_returned)
	_nav.lost.connect(_on_nav_lost)
	# Grabbed: the struggle ring's words take over; Nav's title goes at once if still up.
	_nav.gripped.connect(_game_hud.region_title.clear_banner)
	_base_max_health = _player.max_health
	_nav_region = WorldRegion.new()
	_nav_region.name = "Nav"
	_nav_region.area = "Realm of the wandering dead"
	_gun_fx = GunEffects.new()
	_gun_fx.name = "GunEffects"
	add_child(_gun_fx)
	# Gun smoke haze: the battle haze's behaviour, built up by shots where they are fired.
	_smoke_haze = BattleHaze.new()
	_smoke_haze.name = "SmokeHaze"
	_smoke_haze.texture = preload("res://assets/effects/haze_smoke.png")
	_smoke_haze.tint = smoke_haze_tint
	_smoke_haze.heat_threshold = smoke_haze_threshold
	_smoke_haze.heat_full = smoke_haze_full
	_smoke_haze.max_alpha = smoke_haze_alpha
	_smoke_haze.alpha_rate = smoke_haze_fade_in
	_smoke_haze.wisp_rate = 0.0  # no stray wisps of gun smoke
	add_child(_smoke_haze)
	# The gun reticle, over the world and under the HUD.
	var reticle_layer := CanvasLayer.new()
	_reticle_layer = reticle_layer
	reticle_layer.name = "ReticleLayer"
	reticle_layer.layer = 9
	add_child(reticle_layer)
	var reticle := GunReticle.new()
	reticle.name = "GunReticle"
	reticle.combat = _player.get_node_or_null(^"Combat") as PlayerCombat
	reticle_layer.add_child(reticle)
	_npcs.npc_hit_landed.connect(func(_npc: NpcController, target: Node2D, hit: MeleeHit) -> void:
		_on_hit_landed(target, hit))
	_npcs.npc_swing_started.connect(_on_npc_swing_started)
	_npcs.npc_shot_fired.connect(_on_npc_shot_fired)
	_npcs.npc_gun_clicked.connect(func(_npc: NpcController, at: Vector2) -> void: _combat_audio.play_click(at))
	_npcs.npc_aggroed.connect(func(_npc: NpcController, _target: Node2D) -> void: _music.notify_hit())
	_pickups.collected.connect(_on_pickup_collected)
	# Hearts stay lying while his health is full.
	_pickups.can_collect = func(definition: PickupDefinition) -> bool:
		return definition.id != &"health" or _player.health < _player.max_health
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
	_game_hud.loot_taken.connect(_on_loot_taken)
	_game_hud.minimap.day_night = get_node_or_null(^"DayNight") as DayNight
	_game_hud.minimap.atmosphere = _atmosphere
	_game_hud.minimap.weather = get_node_or_null(^"Weather") as Weather
	_game_hud.minimap.npcs = _npcs
	_game_hud.minimap.pixels_per_meter = pixels_per_meter
	_game_hud.set_health(_player.health, _player.max_health, true)
	_player.hit_taken.connect(func(_hit: MeleeHit) -> void: _last_combat = _now())
	_player.health_changed.connect(func(health: float, max_health: float) -> void:
		_game_hud.set_health(health, max_health)
		_low_health.set_health(health, max_health, _player.is_dead()))
	_player.player_died.connect(_on_player_died)
	_game_hud.character_frame.set_level(_level)
	_game_hud.set_xp(_xp, level_curve.xp_for(_level), true)
	_level_up = LevelUpEffect.new()
	_level_up.name = "LevelUp"
	add_child(_level_up)
	_falling_leaves = FallingLeaves.new()
	_falling_leaves.name = "FallingLeaves"
	_falling_leaves.wind = _wind
	add_child(_falling_leaves)
	_wind.set_weather(get_node_or_null(^"Weather") as Weather)  # wind strength and gusts by the weather
	_wind_motes = WindMotes.new()
	_wind_motes.name = "WindMotes"
	_wind_motes.wind = _wind
	_wind_motes.camera = _camera
	_wind_motes.world_tint = get_node_or_null(^"WorldTint") as CanvasModulate
	$WeatherFront.add_child(_wind_motes)  # over the world, under the HUD
	_loot_check = LootCheck.new()
	_loot_check.name = "LootCheck"
	add_child(_loot_check)
	_heal_glow = LevelUpEffect.new()
	_heal_glow.name = "HealGlow"
	_heal_glow.flash_length = 0.3
	_heal_glow.flash_amount = 0.3
	_heal_glow.light_color = Color(1.0, 0.22, 0.16)
	_heal_glow.light_energy = 1.2
	_heal_glow.light_radius = 320.0
	_heal_glow.light_times = Vector3(0.12, 0.4, 1.0)
	_heal_glow.screen_tint = Color(1.0, 0.2, 0.15, 0.0)  # no whole-screen hue
	_heal_glow.aura_color = Color(1.0, 0.25, 0.2)
	_heal_glow.aura_strength = 0.5
	_heal_glow.rays_alpha = 0.0  # no rays: those are the level-up's
	_heal_glow.aura_times = Vector3(0.2, 0.8, 0.8)
	_heal_glow.dot_color = Color(1.0, 0.9, 0.9)
	_heal_glow.rise_count = 18
	_heal_glow.rise_time = 0.9
	add_child(_heal_glow)
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "DeathFade"
	fade_layer.layer = 30
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(_fade)
	var combat: PlayerCombat = _player.get_node_or_null(^"Combat")
	if combat != null:
		combat.ate.connect(_on_player_ate)
		combat.bit.connect(_on_player_bit)
		combat.swing_started.connect(_on_swing_started)
		combat.hit_landed.connect(_on_hit_landed)
		combat.shot_fired.connect(_on_shot_fired)
		combat.gun_clicked.connect(_combat_audio.play_click)
		combat.item_swapped.connect(func(_item: HandItem, _drawn: bool) -> void: _game_hud.play_item_sound())
	add_child(DebugGameSpeed.new())  # Up / Down arrows: game speed (testing)
	_start_world(start_seed if start_seed != 0 else _random_seed())
	if debug_start_in_nav:
		_debug_nav_start.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_world"):
		_start_world(_random_seed())
	elif event.is_action_pressed(&"debug_rain"):
		var weather: Weather = get_node_or_null(^"Weather") as Weather
		if weather != null:
			weather.toggle_test_rain()
	elif event.is_action_pressed(&"debug_level_up") and not _player.is_dead():
		_play_level_up()
	elif event.is_action_pressed(&"toggle_debug"):
		_hud.visible = not _hud.visible


## Clicking (or F on) a hovered thing opens its loot. While its loot panel is open it
## stays highlighted; once looted empty, its tooltip says "(Empty)".
func _on_interacted(target: Node2D) -> void:
	if target.has_meta(&"pickup_item"):
		_take(target)
		return
	# Clicking the open thing again takes everything in it ("Click to loot all").
	var key: Vector2i = _loot_key(target)
	var showing: bool = _game_hud.loot.is_open() and _game_hud.loot.get_source() == target
	if showing and _loot.has(key) and not (_loot[key] as Inventory).is_empty():
		_game_hud.take_all_loot()
		return
	if not _loot.has(key):
		var contents: Inventory
		if target.has_meta(&"forage_count"):
			contents = Inventory.new(1)
			var item: ItemDefinition = target.get_meta(&"forage_item") if target.has_meta(&"forage_item") else null
			if item != null and int(target.get_meta(&"forage_count")) > 0:
				contents.add(item, int(target.get_meta(&"forage_count")))
		else:
			var table: LootTable = target.get_meta(&"loot_table", bush_loot)
			contents = table.roll(_loot_rng) if table != null else Inventory.new()
		_loot[key] = contents
		_loot_nodes[key] = target
		contents.changed.connect(_mark_loot.bind(key))
		_mark_loot(key)
	# Nothing in it: no empty panel (its tooltip says "(Empty)"); a grey X pops over it.
	if (_loot[key] as Inventory).is_empty() and not showing:
		_loot_check.play_empty(_loot_check_spot(target))
		return
	_game_hud.toggle_loot(str(target.get_meta(&"interact_name", "")), target, _player, _loot[key])
	_hover.set_selected(target if _game_hud.loot.is_open() else null, _game_hud.loot)


## What a bush's or crate's loot is kept under: where it stands (global px). A segment
## loading again rebuilds its bushes and crates as new nodes in the same places.
func _loot_key(target: Node2D) -> Vector2i:
	return Vector2i(target.global_position.round())


## Its tooltip says "(Empty)" once the thing under [param key] is emptied, and a bush's
## berries go. Emptied by the player just now (it had something): a green check pops
## over it (LootCheck).
func _mark_loot(key: Vector2i) -> void:
	var empty: bool = (_loot[key] as Inventory).is_empty()
	var node: Variant = _loot_nodes.get(key)
	if empty and bool(_loot_full.get(key, false)) and is_instance_valid(node):
		_loot_check.play(_loot_check_spot(node as Node2D))
	_loot_full[key] = not empty
	if is_instance_valid(node):
		(node as Node2D).set_meta(&"interact_note", "Empty" if empty else "")
		var berries: Variant = (node as Node2D).get_meta(&"forage_sprite") if (node as Node2D).has_meta(&"forage_sprite") else null
		if is_instance_valid(berries):
			(berries as CanvasItem).visible = not empty
		var glints: Variant = (node as Node2D).get_meta(&"loot_sparkles") if (node as Node2D).has_meta(&"loot_sparkles") else null
		if is_instance_valid(glints):
			(glints as LootSparkles).set_on(not empty)  # (taken: no more hint)


## Where the "looted" check pops over a bush or crate: the optical middle of its picture
## (where its opaque pixels weigh, not its padded box; LootCheck.optical_center).
func _loot_check_spot(target: Node2D) -> Vector2:
	var sprite := target as Sprite2D
	if sprite == null or sprite.texture == null:
		return target.global_position
	var rect: Rect2 = sprite.get_rect()
	var middle: Vector2 = LootCheck.optical_center(sprite.texture)
	if sprite.flip_h:
		middle.x = 1.0 - middle.x
	if sprite.flip_v:
		middle.y = 1.0 - middle.y
	return sprite.to_global(rect.position + rect.size * middle)


## A segment loaded again: its looted bushes and crates (new nodes) get their loot back.
func _restore_loot(segment: GeneratedWorld) -> void:
	if _loot.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(&"interactable"):
		var target := node as Node2D
		if target == null or not segment.is_ancestor_of(target):
			continue
		var key: Vector2i = _loot_key(target)
		if _loot.has(key):
			_loot_nodes[key] = target
			_mark_loot(key)


## Picks up a thing lying in the world (its "pickup_item" metadata) into the backpack, if
## it fits: it flies to the player, shrinking (PickupFly), and its owner removes it.
func _take(target: Node2D) -> void:
	var item: ItemDefinition = target.get_meta(&"pickup_item")
	var inventory: PlayerInventory = _player.get_node(^"Inventory")
	if inventory.pick_up(ItemStack.new(item, 1)) > 0:
		return  # no room
	_on_loot_taken(item, 1, target)  # "+1 Name", like loot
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
## burst (no dust since 2026-12-16: dust is for shots into the ground), blood (drops, a splat, stains where it lands; on the
## player; the battle haze), the splat sound (and sometimes a grunt), a damage number (on
## something with health), maybe a slow-motion kill cam, a camera pop; it starts (or keeps
## up) the combat music. A blow on a shield: see _on_blow_blocked.
func _on_hit_landed(target: Node2D, hit: MeleeHit) -> void:
	if hit.shot:
		_impacts.shot_flare(hit.point, (target as CanvasItem).z_index)  # sometimes
	if hit.blocked:
		_on_blow_blocked(target, hit)
		return
	# No warm glow where a blow draws blood (it does on shields and the ground).
	_impacts.spawn(hit.point, hit.direction, hit.strength, (target as CanvasItem).z_index, -1.0, Vector2.ZERO, false)
	if not hit.shot and hit.attacker == _player:  # his sword blows only
		_impacts.hit_flare(hit.point, (target as CanvasItem).z_index, hit.heavy, hit.strength)
	var target_rig: CanvasItem = target.get(&"rig") as CanvasItem
	var draw_z: int = target.z_index + (target_rig.z_index if target_rig != null else 0)
	# How much blood: the damage done, as a share of blood_full_damage.
	_blood.bleed(hit.point, hit.direction, hit.strength, draw_z, target.z_index, true,
		float(hit.damage) / blood_full_damage)
	_haze.add_blow(hit.point, hit.strength)
	if target == _player:
		_player_blood.add_hurt(hit.strength)  # much bloodier from blows taken
		_screen_blood.flash(hit.strength)
		_hurt_blur.hit(hit.strength, hit.heavy)  # sometimes
		_bloodlust.notify_combat()
	else:
		if hit.point.distance_to(_player.global_position + Vector2(0.0, -90.0)) <= spatter_reach:
			_player_blood.add_blow(hit.strength)  # spattered only from close by
		_bloodlust.add_hit(hit.strength)  # NPCs don't hit each other: the player's blow
	_combat_audio.play_hit(hit.point, hit.strength)
	_combat_audio.play_grunt(hit.point)
	_music.notify_hit()
	var health: Variant = target.get(&"health")
	if health != null:
		if target == _player:
			# Off his body (where the blow landed, pulled onto him), thrown away from the
			# attacker, so it reads as coming off him rather than off the enemy.
			var body_x: float = lerpf(hit.point.x, _player.global_position.x, 0.7)
			var body_y: float = clampf(hit.point.y, _player.global_position.y - 150.0, _player.global_position.y - 60.0)
			_damage_numbers.spawn(Vector2(body_x, body_y - 10.0), hit.damage, hit.heavy, -hit.direction)
		else:
			_damage_numbers.spawn(hit.point + Vector2(0.0, -10.0), hit.damage, hit.heavy, hit.direction)
	# Sometimes a charged kill amid a lot of blood plays in slow motion, zoomed in.
	if hit.heavy and health != null and float(health) <= 0.0 and hit.attacker == _player:
		_kill_cam.on_kill(hit.point, true)
	# A pop like the swing's: a quick hit's size, a heavy one by its strength.
	# Heavier for a charged sword blow (heavy_hit_pop).
	_camera.zoom_pop(hit.strength * (heavy_hit_pop if not hit.shot else 1.0) if hit.heavy else _camera.pop_quick_share)


## A blow stopped by a shield: sparks off the shield (a smaller burst), the block sound,
## a small camera pop. No blood, no damage, no dust. A heavy blow that broke the guard:
## the full burst, a heavy hit's camera pop.
func _on_blow_blocked(target: Node2D, hit: MeleeHit) -> void:
	var share: float = 1.0 if hit.guard_broken else 0.6
	_impacts.spawn(hit.point, hit.direction, hit.strength * share, (target as CanvasItem).z_index)
	_combat_audio.play_block(hit.point, hit.strength)
	_music.notify_hit()
	_bloodlust.notify_combat()
	_camera.zoom_pop(hit.strength if hit.guard_broken else _camera.pop_quick_share * 0.6)


## The player fired: flash, tracer and smoke, the shot, a small camera pop; where it struck terrain, the impact burst and a puff of dust (and dirt). A body
## it hit is handled by _on_hit_landed.
func _on_shot_fired(_gun: Gun, muzzle: Vector2, end: Vector2, normal: Vector2, struck: Node2D) -> void:
	_shot_effects(_player, muzzle, end, normal, struck)
	_camera.zoom_pop(_camera.pop_quick_share * 0.5)


## A gunner fired: the same flash, smoke, sounds and impacts as the player's shots (no
## camera pop); it counts as combat for the music.
func _on_npc_shot_fired(npc: NpcController, _gun: Gun, muzzle: Vector2, end: Vector2, normal: Vector2,
		struck: Node2D) -> void:
	if not is_instance_valid(npc):
		return
	_shot_effects(npc, muzzle, end, normal, struck)
	_music.notify_hit()


## What every shot shows and sounds like, fired by [param shooter] (the player or a gunner):
## the flash, bullet, casing and smoke from its gun, the shot, the whoosh (misses only), the smoke haze;
## where it struck terrain, the impact burst, dust and dirt and a thud.
func _shot_effects(shooter: PlayerController, muzzle: Vector2, end: Vector2, normal: Vector2, struck: Node2D) -> void:
	var draw_z: int = shooter.z_index + shooter.rig.z_index
	var combat: PlayerCombat = shooter.get_node(^"Combat") as PlayerCombat
	_gun_fx.fire(muzzle, end, draw_z, combat.get_muzzle, combat.get_eject_point(), combat.get_barrel_direction())
	_impacts.sparks(muzzle, (end - muzzle).normalized(), draw_z)
	_smoke_haze.add_blow(muzzle, smoke_haze_strength)
	_combat_audio.play_shot(muzzle)
	if struck == null:
		_combat_audio.play_fly(muzzle, end)  # the whoosh: only a miss (off screen or into terrain)
	_shot_through_bushes(muzzle, end)
	if struck == null and normal != Vector2.ZERO:
		# Sparks and dirt fly mostly back toward the shooter: 70% back, 30% off the surface.
		var back: Vector2 = (muzzle - end).normalized()
		_impacts.spawn(end, -back, 0.3, shooter.z_index, shot_back_share, normal)
		_impacts.shot_flare(end, shooter.z_index)  # sometimes
		_dust.puff_impact(end, normal, 0.35, draw_z, (back * shot_back_share + normal * (1.0 - shot_back_share)).normalized())
		_combat_audio.play_ground_hit(end)


## Bushes the shot passed through wobble (PlantWobble.shot_through).
func _shot_through_bushes(muzzle: Vector2, end: Vector2) -> void:
	var plant_wobble: PlantWobble = get_node_or_null(^"PlantWobble") as PlantWobble
	if plant_wobble != null:
		plant_wobble.shot_through(muzzle, end)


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
	var reach: float = lerpf(stomp_shake_radius.x, stomp_shake_radius.y, strength)
	var hop: float = lerpf(stomp_npc_hop.x, stomp_npc_hop.y, strength)
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc == null or not npc.is_physics_processing():
			continue
		var offset: Vector2 = npc.global_position - at
		if absf(offset.y) > stomp_reach_height or absf(offset.x) > radius:
			# Not knocked away: off the stomp's plane or too far, it only hops with the jolt.
			if npc.is_on_floor() and absf(offset.x) <= reach and absf(offset.y) <= stomp_hop_height:
				var near: float = lerpf(0.3, 1.0, 1.0 - absf(offset.x) / reach) * lerpf(1.0, 0.5, absf(offset.y) / stomp_hop_height)
				npc.knock_back(Vector2(npc.velocity.x * 0.5, -hop * near), 0.0)
			continue
		npc.shoved_by(at, strength * (1.0 - 0.6 * absf(offset.x) / radius), _player)
		if randf() < stomp_grunt_chance:
			_combat_audio.play_grunt_now(npc.global_position + Vector2(0.0, -110.0))
	_shake_ground(at, strength)


## A stomp's jolt through the ground at [param at]: nearby bushes wobble, pickups jump and
## dead bodies bounce (see stomp_shake_radius).
func _shake_ground(at: Vector2, strength: float) -> void:
	var reach: float = lerpf(stomp_shake_radius.x, stomp_shake_radius.y, strength)
	var plant_wobble: PlantWobble = get_node_or_null(^"PlantWobble") as PlantWobble
	if plant_wobble != null:
		plant_wobble.shake(at, reach, stomp_shake_height, lerpf(stomp_bush_kick.x, stomp_bush_kick.y, strength))
	_pickups.bump(at, reach, stomp_shake_height, lerpf(stomp_pickup_speed.x, stomp_pickup_speed.y, strength))
	var body_speed: float = lerpf(stomp_body_speed.x, stomp_body_speed.y, strength)
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		var ragdoll: PhysicsRagdoll = npc.get_physics_ragdoll() if npc != null else null
		if ragdoll == null:
			continue
		var offset: Vector2 = ragdoll.get_center() - at
		if absf(offset.x) > reach or absf(offset.y) > stomp_shake_height + 60.0:
			continue
		var near: float = lerpf(0.35, 1.0, 1.0 - absf(offset.x) / reach)
		var side: float = signf(offset.x) * 0.25
		ragdoll.kick(Vector2(side, -1.0) * body_speed * near)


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


## Combat music stays on while an NPC is after the player (closing in counts, not only
## blows), and ends soon after no one is (MusicDirector.set_aggro).
func _keep_combat_music() -> void:
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc != null and npc.is_physics_processing() and npc.get_target() == _player:
			_music.set_aggro(true)
			_last_combat = _now()
			return
	_music.set_aggro(false)


## The NPC (awake and alive) whose box
## npc_hover_size (px, width × height up from its feet) holds world point
## [param point] (roomier than its collision capsule, so arms and edges count), or null.
## None in Nav.
func _npc_at(point: Vector2) -> NpcController:
	if _nav.active:
		return null
	for child: Node in _npcs.get_children():
		var npc: NpcController = child as NpcController
		if npc == null or not npc.is_physics_processing() or npc.is_dead():
			continue
		var feet: Vector2 = npc.global_position
		var size: Vector2 = npc_hover_size * absf(npc.scale.y)
		if absf(point.x - feet.x) < size.x * 0.5 and point.y < feet.y + 6.0 and point.y > feet.y - size.y:
			return npc
	return null


## Hovering an NPC within touch distance (the reach a lootable can be looted from,
## InteractionHover.reach from his chest to its middle) shows its health bar, neutral unless
## it is fighting him (NpcController.set_inspected).
func _update_inspected() -> void:
	var npc: NpcController = null
	var viewport: Viewport = get_viewport()
	if viewport.gui_get_hovered_control() == null and not _player.is_dead():
		npc = _npc_at(get_global_mouse_position())
		if npc != null:
			var chest: Vector2 = _player.global_position + _hover.chest_offset
			var middle: Vector2 = npc.global_position + Vector2(0.0, -npc_hover_size.y * 0.5 * absf(npc.scale.y))
			if middle.distance_to(chest) > _hover.reach:
				npc = null
	if npc == _inspected:
		return
	if is_instance_valid(_inspected):
		_inspected.set_inspected(false)
	_inspected = npc
	if npc != null:
		npc.set_inspected(true)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Keeps his blood from fading while in combat, and heals him by the food he has eaten
## (OverTimeEffects, a whole HP at a time), in combat or not.
func _regenerate(delta: float) -> void:
	var combat: PlayerCombat = _player.get_node_or_null(^"Combat") as PlayerCombat
	if combat != null and combat.is_fighting():
		_last_combat = _now()
	if _now() - _last_combat < 1.0:
		_player_blood.keep()  # his blood only starts fading once he is out of combat
	if _player.is_dead():
		return
	var due: float = _food_effects.step(delta, _player.health < _player.max_health)
	if due > 0.0:
		_player.heal(due)
	_game_hud.set_effects(_food_effects.effects)


func _on_npc_swing_started(npc: NpcController, heavy: bool) -> void:
	if npc.global_position.distance_to(_player.global_position) < 1400.0:
		_combat_audio.play_swing(npc.global_position + Vector2(0.0, -90.0 * npc.rig.size), heavy)
	_music.notify_swing()


func _on_swing_started(_weapon: MeleeWeapon, heavy: bool) -> void:
	_camera.zoom_pop(1.0 if heavy else _camera.pop_quick_share)
	if randf() < blade_flash_chance:
		(_player.get_node(^"Combat") as PlayerCombat).flash_blade()
	_combat_audio.play_swing(_player.global_position + Vector2(0.0, -90.0), heavy)
	_music.notify_swing()
	if _music.is_in_combat():
		_player_blood.keep()


func _respawn() -> void:
	if _player.is_dead():
		_player.revive(_spawn_point)
	else:
		_player.spawn_at(_spawn_point)
	_camera.snap_to_target()
	_mountains.reset_parallax()  # the mountains' height is measured from here
	_hills.reset_parallax()
	_foreground_trees.snap()


# --- The endless world ---------------------------------------------------------------

## A new world from [param world_seed]: drops every segment but the first, rebuilds that
## one, and puts the player in its middle.
func _start_world(world_seed: int) -> void:
	_leave_nav()
	_slain.clear()
	_seed = world_seed
	_world_generation += 1
	_building = false
	for index: int in _segments:
		var segment: GeneratedWorld = _segments[index]
		if segment != _world:
			segment.queue_free()
	_segments = {0: _world}
	_layouts.clear()
	_saved_pickups.clear()
	_pickups.clear()
	_npcs.clear()
	_blood.clear()
	_haze.clear()
	_smoke_haze.clear()
	_ghosts.clear()
	_bloodlust.clear()
	_debris.clear()
	_loot.clear()
	_loot_nodes.clear()
	_world.position = Vector2.ZERO
	_spawn_known = false
	_world.tree_picker = _pick_tree
	_world.generate(_segment_seed(0))
	_layouts[0] = _world.layout
	_spawn_column = _middle_column(_world.layout)
	_spawn_point = _world.get_surface_position(_spawn_column)
	_spawn_known = true
	_world.refresh_trees()  # (built before the regions were known)
	_game_hud.minimap.reset(_spawn_point, Vector2.ONE * (_world.get_width() / _world.layout.width()), _world.get_width())
	_game_hud.minimap.add_segment(0, _world.layout)
	_on_segment_added(_world, 0, _spawn_column)
	_respawn()
	_update_info()


## The minimap follows the player, and the region title shows where he is.
func _process(_delta: float) -> void:
	if _world.layout == null:
		return
	_game_hud.minimap.track(_focus())
	_camera.zoom_scale = _nav.get_view_zoom() if _nav.active else 1.0  # Nav: wider when fast
	_camera.offset = _nav.get_view_jitter()  # Nav: shaking while the dead hold him
	_update_inspected()
	# Nav: wiggling the mouse to break free doesn't swing the view.
	_camera.look_scale = 0.0 if _nav.active and _nav.get_grip_count() > 0 else 1.0
	# Nav: the music slows and deepens as he is dragged toward being lost.
	_music.set_pitch(lerpf(nav_doom_pitch, 1.0, _nav.get_life()) if _nav.active else 1.0)
	_region_grade_off = move_toward(_region_grade_off, 1.0 if _nav.active else 0.0, region_grade_nav_rate * _delta)
	_update_region_grade(_focus().x)
	if _nav.active:
		_game_hud.region_title.show_region(null, false)  # no title at the top in Nav (announced on the way in)
	else:
		_game_hud.region_title.show_region(_region_at(_focus().x), not _quiet_region)
		_quiet_region = false


## The region (see [member regions]) at world x [param x].
func _region_at(x: float) -> WorldRegion:
	if regions.is_empty():
		return null
	return regions[posmod(_region_index_at((x - _spawn_point.x) / pixels_per_meter), regions.size())]


## Sets the colour filter's region grade (color_filter.gdshader) for world x [param x]:
## its region's (WorldRegion tint, saturation, brightness), blended with the neighbour's
## within region_grade_blend m of their border.
func _update_region_grade(x: float) -> void:
	var filter: CanvasItem = _atmosphere.color_filter
	if filter == null or not filter.material is ShaderMaterial or regions.is_empty() or not _spawn_known:
		return
	var meters: float = (x - _spawn_point.x) / pixels_per_meter
	var index: int = _region_index_at(meters)
	var from_start: float = meters - _region_start(index)
	var to_end: float = _region_start(index + 1) - meters
	var inside: float = minf(from_start, to_end)
	var other: float = 0.5 - 0.5 * smoothstep(0.0, maxf(region_grade_blend, 0.001), inside)
	var here: WorldRegion = regions[posmod(index, regions.size())]
	var next: WorldRegion = regions[posmod(index + (-1 if from_start < to_end else 1), regions.size())]
	# Nav has no regional colours: the grade eases to none there (and back on leaving).
	var plain: float = _region_grade_off
	var material := filter.material as ShaderMaterial
	material.set_shader_parameter(&"region_tint", here.tint.lerp(next.tint, other).lerp(Color(1.0, 1.0, 1.0, 0.0), plain))
	material.set_shader_parameter(&"region_saturation", lerpf(lerpf(here.saturation, next.saturation, other), 1.0, plain))
	material.set_shader_parameter(&"region_brightness", lerpf(lerpf(here.brightness, next.brightness, other), 1.0, plain))


## Which region (its index: 0 around the spawn point, negative to the west) [param meters]
## from the spawn point is in.
func _region_index_at(meters: float) -> int:
	var index: int = floori(meters / region_length + 0.5)
	if meters < _region_start(index):
		index -= 1
	elif meters >= _region_start(index + 1):
		index += 1
	return index


## Which tree grows at world x [param x] (GeneratedWorld.tree_picker): its region's own
## (WorldRegion.tree_textures, by [param variant_roll]) for tree_share of them, else the
## world's own (null). Near a border it may be the neighbour's tree instead: its own region
## wins half the time at the border, rising smoothly to always region_tree_blend m in.
func _pick_tree(x: float, variant_roll: float, rolls: Vector2) -> Texture2D:
	if regions.is_empty() or not _spawn_known:
		return null
	var meters: float = (x - _spawn_point.x) / pixels_per_meter
	var index: int = _region_index_at(meters)
	var from_start: float = meters - _region_start(index)
	var to_end: float = _region_start(index + 1) - meters
	var inside: float = minf(from_start, to_end)
	var own: float = 0.5 + 0.5 * smoothstep(0.0, maxf(region_tree_blend, 0.001), inside)
	if rolls.x >= own:
		index += -1 if from_start < to_end else 1
	var region: WorldRegion = regions[posmod(index, regions.size())]
	if region.tree_textures.is_empty() or rolls.y >= region.tree_share:
		return null
	var count: int = region.tree_textures.size()
	return region.tree_textures[mini(int(variant_roll * count), count - 1)]


## Where region [param index] starts (m from the spawn point; region 0 is around it).
func _region_start(index: int) -> float:
	var jitter: float = 0.0
	if index != 0 and index != 1:
		jitter = (float(hash(Vector2i(_seed, index)) % 1001) / 500.0 - 1.0) * region_jitter
	return (float(index) - 0.5) * region_length + jitter


## Dead: the body lies a moment, the screen fades to black, and his soul wakes in Nav at
## the start of the region he died in (see _enter_nav). It has to fly back to the body.
func _on_player_died() -> void:
	_food_effects.clear()  # what he ate is lost with his life
	_game_hud.set_effects(_food_effects.effects)
	var soul: Dictionary = GhostBody.capture(_player.rig)
	# What he held falls from his hands as an enemy's does (only the look: his belt and
	# backpack keep everything; he draws again once back on his feet).
	_drop_held(_player, -float(_player.rig.facing))
	await get_tree().create_timer(death_wait if _nav_start == null else 0.2).timeout
	var tween: Tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 1.0, death_fade_out)
	_music.set_silent(true, death_fade_out)  # the world's music goes with the light
	await tween.finished
	if _player.is_dead():  # (a new world may have revived him meanwhile)
		if soul.is_empty():
			_respawn()
		else:
			await _enter_nav(soul)
	_music.set_silent(false)  # Nav's music starts (or, respawned, the world's comes back)
	if _nav.active:
		_nav.restart_unfold()  # the soul unfolds as the screen clears
	tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 0.0, death_fade_in)
	if _nav.active and _nav.get_grip_count() == 0:  # (already held: the ring's words instead)
		_game_hud.announce(_nav_region.name, _nav_region.area, nav_text_color)


# --- Nav ---------------------------------------------------------------------------------

## His soul ([param soul], GhostBody.capture of him) in Nav: at the start of the region his
## body lies in (in the first region, around the spawn point: at the spawn point), nav_settings.start_height above the ground, with the souls of everyone he
## killed since his last crossing (_slain) where they died. The living (NPCs, pickups) are
## hidden and paused meanwhile; the world streams around the soul. Returns once the ground
## there is built (the screen is still black).
func _enter_nav(soul: Dictionary) -> void:
	var body_at: Vector2 = _player.get_body_center()
	var meters: float = (body_at.x - _spawn_point.x) / pixels_per_meter
	var index: int = floori(meters / region_length + 0.5)
	if meters < _region_start(index):
		index -= 1
	elif meters >= _region_start(index + 1):
		index += 1
	var start_x: float = _spawn_point.x + _region_start(index) * pixels_per_meter
	if index == 0 or debug_nav_from_spawn:
		start_x = _spawn_point.x
	if _nav_start != null:
		start_x = (_nav_start as Vector2).x
		_nav_start = null
	_nav.enter(soul, Vector2(start_x, body_at.y - 400.0), body_at, _slain, _player.rig)
	_set_living_shown(false)
	_camera.target = _nav.get_camera_target()
	# Wait for the ground at the start (streamed around the soul), then lift it above it.
	var width: float = _world.get_width()
	var segment_index: int = floori(start_x / width)
	var waited: int = 0
	while (not _segments.has(segment_index) or _building) and waited < 1200 and _nav.active:
		await get_tree().physics_frame
		waited += 1
	if _segments.has(segment_index):
		var segment: GeneratedWorld = _segments[segment_index]
		var column: int = clampi(segment.get_column(start_x - segment.global_position.x), 0, segment.layout.width() - 1)
		_nav.place_soul(Vector2(start_x, segment.get_surface_position(column).y - _nav.settings.start_height))
	_camera.snap_to_target()


## Testing (debug_start_in_nav): the run starts dead, in Nav at the spawn point. The body
## lies debug_nav_body_meters into the next region, and debug_nav_souls souls of the slain
## (looking like the bandits around the spawn) wait spread out between.
func _debug_nav_start() -> void:
	_fade.color.a = 1.0
	var generation: int = _world_generation
	# The bandits around the spawn lend their looks.
	var looks: Array[Dictionary] = []
	for i: int in 600:
		await get_tree().physics_frame
		if i < 20 or _building:
			continue
		for node: Node in _npcs.get_children():
			var npc := node as NpcController
			if npc != null and not npc.is_dead() and npc.rig != null:
				var look: Dictionary = GhostBody.capture(npc.rig)
				if not look.is_empty():
					looks.append(look)
		if not looks.is_empty():
			break
	if generation != _world_generation or _player.is_dead():
		_fade.color.a = 0.0
		return
	# The body: carried (paused, so it doesn't fall) to the next region, laid on the ground
	# once that is built.
	var body_x: float = _spawn_point.x + (_region_start(1) + debug_nav_body_meters) * pixels_per_meter
	var width: float = _world.get_width()
	var body_segment: int = floori(body_x / width)
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = Vector2(body_x, _spawn_point.y)
	var waited: int = 0
	while (not _segments.has(body_segment) or _building) and waited < 1800:
		await get_tree().physics_frame
		waited += 1
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	if not _segments.has(body_segment):
		_player.spawn_at(_spawn_point)
		_fade.color.a = 0.0
		return
	_player.spawn_at(Vector2(body_x, _surface_y(body_x, _spawn_point.y)))
	for i: int in 10:
		await get_tree().physics_frame
	# The souls, spread between the spawn and the body, a little off the ground.
	_slain.clear()
	var from_x: float = _spawn_point.x + 900.0
	var to_x: float = body_x - 700.0
	for i: int in debug_nav_souls:
		var x: float = lerpf(from_x, to_x, (float(i) + randf_range(0.2, 0.8)) / float(debug_nav_souls))
		var y: float = _surface_y(x, lerpf(_spawn_point.y, _player.global_position.y, float(i) / debug_nav_souls))
		_slain.append({"snapshot": looks[i % looks.size()], "at": Vector2(x, y - randf_range(60.0, 220.0))})
	# Dead where he lies; the crossing starts at the spawn point.
	_nav_start = _spawn_point
	var blow := MeleeHit.new()
	blow.point = _player.global_position + Vector2(0.0, -80.0)
	blow.direction = Vector2.RIGHT
	blow.strength = 0.0
	blow.knockback_distance = 0.0
	blow.knockback_lift = 0.0
	blow.damage = 999999
	_player.take_hit(blow)


## The ground's top (global y) at world x [param x], or [param fallback] where that isn't
## built.
func _surface_y(x: float, fallback: float) -> float:
	var index: int = floori(x / _world.get_width())
	if not _segments.has(index):
		return fallback
	var segment: GeneratedWorld = _segments[index]
	var column: int = clampi(segment.get_column(x - segment.global_position.x), 0, segment.layout.width() - 1)
	return segment.get_surface_position(column).y


## The soul reached the body: a moment of black, and he gets up where he fell with full
## health (his level, XP and items as they were). The souls he passed are at rest: the
## next crossing only meets those he kills from now on.
func _on_nav_returned(at: Vector2) -> void:
	# Nav has whitened the screen: the fade takes the white over, Nav goes, and he is up.
	_fade.color = Color(1.0, 1.0, 1.0, 1.0)
	_music.set_silent(true)  # (already, if Nav's music faded with the merge)
	_quiet_region = true  # no "Entering ..." coming back
	_game_hud.region_title.clear_banner()  # nor Nav's name, if still up
	_leave_nav()
	_slain.clear()
	# The world's music comes back as the screen clears (over the blue's fade).
	_music.set_pitch(1.0)
	_music.set_silent(false, return_music_fade)
	if _player.is_dead():
		_player.spare_time = return_spare
		_player.revive(_ground_below(at), _player.get_depth(), get_up_time)
	_camera.snap_to_target()
	# He gets up as the white clears, the world in Nav's blue fading to its own colours.
	var tint: ShaderMaterial = _return_tint_material()
	tint.set_shader_parameter(&"tint", return_tint)
	tint.set_shader_parameter(&"strength", 1.0)
	_return_tint_layer.visible = true
	var tween: Tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 0.0, return_flash).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: _fade.color = Color(0.0, 0.0, 0.0, 0.0))
	var fading: Tween = create_tween()
	fading.tween_property(tint, ^"shader_parameter/strength", 0.0, return_tint_time).set_trans(Tween.TRANS_SINE)
	fading.tween_callback(func() -> void: _return_tint_layer.visible = false)
	_beat_heart()


## The layer for the return's blue (layer 6: over the world and the screen filters at 3-5,
## under the reticle at 9 and the HUDs at 10 and 11), made on first use.
func _return_tint_material() -> ShaderMaterial:
	if _return_tint_layer == null:
		_return_tint_layer = CanvasLayer.new()
		_return_tint_layer.name = "ReturnTint"
		_return_tint_layer.layer = 6
		add_child(_return_tint_layer)
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/nav_return_tint.gdshader")
		rect.material = material
		_return_tint_layer.add_child(rect)
	return (_return_tint_layer.get_child(0) as ColorRect).material as ShaderMaterial


## His heart, coming back: return_beats beats, each a little quieter.
func _beat_heart() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = preload("res://assets/audio/player/heartbeat.wav")
	add_child(player)
	for i: int in return_beats:
		player.volume_db = return_beat_db - return_beat_fade * float(i)
		player.play()
		await get_tree().create_timer(return_beat_gap).timeout
	await get_tree().create_timer(0.6).timeout
	player.queue_free()


## The ground under [param at] (the body's middle): where he stands up. [param at] itself
## if nothing is within 500 px below.
func _ground_below(at: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(at - Vector2(0.0, 30.0), at + Vector2(0.0, 500.0),
		_player.collision_mask, [_player.get_rid()])
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else at


## The souls dragged him under: the run is over. A word on screen, a long fade, and a new
## run in a new world: level 1, no XP or gold, the starting items.
func _on_nav_lost() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(_fade, ^"color:a", 1.0, 1.6)
	# Nav's music goes with the light (all of it gone by black), so the new run's music
	# starts from silence at its normal pitch (set back while nothing is heard).
	get_tree().create_timer(1.2).timeout.connect(func() -> void: _music.set_silent(true, 1.5))
	await tween.finished
	# On the black: "Lost in Nav", its line, and the prompt; any key starts over.
	await _show_lost_screen()
	_leave_nav()
	_slain.clear()
	_level = 1
	_xp = 0
	_gold = 0
	_skill_points = 0
	_player.max_health = _base_max_health
	(_player.get_node(^"Inventory") as PlayerInventory).reset_to_start()
	_player.reset_pose()  # nothing in hand, no weapon poses: he starts the new run as set up
	_game_hud.set_gold(_gold)
	_game_hud.character_frame.set_level(_level)
	_game_hud.set_xp(_xp, level_curve.xp_for(_level), true)
	_start_world(_random_seed())
	await get_tree().create_timer(nav_lost_black_time).timeout  # a while in the dark first
	_music.set_pitch(1.0)  # (now, not next frame: it is set back before anything plays)
	_music.set_silent(false, return_music_fade)  # the world's music fades in with the light
	tween = create_tween()
	tween.tween_property(_fade, ^"color:a", 0.0, death_fade_in * 1.5)


signal _restart_pressed

## Lost: on the black, "Lost in Nav" large in the middle with its line under it, then
## "Press any key to start over." a little below; waits for a key (or a mouse or pad
## button), then fades the words out.
func _show_lost_screen() -> void:
	if _lost_screen == null:
		_lost_screen = _make_lost_screen()
	var words: Control = _lost_screen.get_child(0)
	var prompt: Label = words.get_child(2)
	words.modulate.a = 0.0
	prompt.modulate.a = 0.0
	_lost_screen.visible = true
	var tween: Tween = create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(words, ^"modulate:a", 1.0, 1.0)
	tween.tween_interval(0.8)
	tween.tween_property(prompt, ^"modulate:a", 1.0, 0.6)
	await tween.finished
	_awaiting_restart = true
	await _restart_pressed
	_awaiting_restart = false
	tween = create_tween()
	tween.tween_property(words, ^"modulate:a", 0.0, 0.5)
	await tween.finished
	_lost_screen.visible = false


func _make_lost_screen() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "LostScreen"
	layer.layer = 31  # over the fade
	layer.visible = false
	add_child(layer)
	var words := VBoxContainer.new()
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override(&"separation", 10)
	layer.add_child(words)
	var lines: Array = [["Lost in Nav", nav_lost_title_size, Color(0.97, 0.96, 0.93), true],
		["The dead dragged your soul into the dark.", nav_lost_line_size, nav_lost_text_color, false],
		["Press any key to start over.", nav_lost_prompt_size, Color(0.62, 0.62, 0.62), false]]
	for line: Array in lines:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if line[3]:
			label.add_theme_font_override(&"font", HudPanel.bold_font())
		label.add_theme_font_size_override(&"font_size", int(line[1]))
		label.add_theme_color_override(&"font_color", line[2])
		words.add_child(label)
	(words.get_child(2) as Label).custom_minimum_size.y = 70.0  # (a little below the rest)
	(words.get_child(2) as Label).vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return layer


func _input(event: InputEvent) -> void:
	if not _awaiting_restart or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_restart_pressed.emit()


## Out of Nav: the living shown again, the camera back on him.
func _leave_nav() -> void:
	if not _nav.active:
		return
	_nav.leave()
	_set_living_shown(true)
	_camera.target = _player


## Shows (and runs) or hides (and pauses) the living: NPCs and pickups (and the falling
## leaves and wind motes).
func _set_living_shown(shown: bool) -> void:
	for node: Node2D in [_npcs, _pickups, _falling_leaves, _wind_motes, _foreground_trees]:
		node.visible = shown
		node.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	# His body: Nav shows a glowing copy of it, without what he held; the real one hides.
	_player.visible = shown
	_music.set_nav(not shown)
	# Always day in Nav; the clock stops, and is put back on the way out.
	var day_night: DayNight = get_node_or_null(^"DayNight") as DayNight
	if day_night != null:
		if not shown and _hour_before_nav < 0.0:
			_hour_before_nav = day_night.get_hour()
			day_night.set_hour(nav_hour)
		elif shown and _hour_before_nav >= 0.0:
			day_night.set_hour(_hour_before_nav)
			_hour_before_nav = -1.0
		day_night.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	# No weather in Nav: no rain, a clear sky, the weather's clouds over the world gone;
	# the weather waits and goes on as it was.
	var weather: Weather = get_node_or_null(^"Weather") as Weather
	if weather != null:
		weather.set_held(not shown)
	# Nor the weather's or the fighting's marks: rain, blood on the ground and on the
	# screen, the low-health pulse, the bloodlust tint, and weapons knocked flying. The sky's
	# clouds stop too (they'd thin out under the held weather's clear sky), so the weather
	# is just as it was on the way out.
	var hidden: Array[Node] = [get_node_or_null(^"Rain"), get_node_or_null(^"WeatherFront"),
		get_node_or_null(^"Background/Clouds"), _blood, _screen_blood, _low_health, _bloodlust, _falling_gear]
	for node: Node in hidden:
		if node == null:
			continue
		node.set(&"visible", shown)
		node.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	# No UI in Nav but the region's name: the HUD, the test HUD, the reticle and the world
	# tooltip go, and hovering things is off.
	_game_hud.set_only_title(not shown)
	var hover: Node = get_node_or_null(^"InteractionHover")
	if hover != null:
		hover.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	for layer: CanvasLayer in [_hud, _reticle_layer, get_node_or_null(^"WorldUi") as CanvasLayer]:
		if layer == null:
			continue
		if not shown:
			_ui_before_nav[layer] = layer.visible
			layer.visible = false
		elif _ui_before_nav.has(layer):
			layer.visible = _ui_before_nav[layer]
	if shown:
		_ui_before_nav.clear()


## Items taken from a bush or crate: "+1 Green Sash" shoots up from its top and stops. All
## taken together show at once, one line under another; a line taken while earlier ones
## from the same thing are still up goes under them too.
func _on_loot_taken(item: ItemDefinition, count: int, source: Node2D) -> void:
	if item == null or count <= 0 or not is_instance_valid(source) or not item.show_collected_text:
		return
	var at: Vector2 = source.global_position
	var sprite := source as Sprite2D
	if sprite != null:
		var rect: Rect2 = sprite.get_rect()
		at = sprite.to_global(Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.3))
	var now: float = Time.get_ticks_msec() / 1000.0
	var times: Vector3 = _damage_numbers.collected_times
	var rows: Array = _collect_rows.get(source, [])
	rows = rows.filter(func(until: float) -> bool: return until > now)
	_damage_numbers.spawn_collected(at, item.display_name, count, rows.size())
	rows.append(now + times.x + times.y + times.z)
	_collect_rows[source] = rows


## Kills' XP fills the XP bar; a full bar is a new level: skill_points_per_level more points
## (nothing spends them yet), health_per_level more max health for good, and its show (see
## [method _play_level_up]: it heals him to the new max).
func _add_xp(amount: int) -> void:
	_xp += amount
	var leveled: bool = false
	while _xp >= level_curve.xp_for(_level):
		_xp -= level_curve.xp_for(_level)
		_level += 1
		_skill_points += skill_points_per_level
		_player.max_health += health_per_level
		leveled = true
	_game_hud.character_frame.set_level(_level)
	_game_hud.set_xp(_xp, level_curve.xp_for(_level), leveled)
	if leveled and not _player.is_dead():
		_play_level_up()


## A level-up's show: the effect on the player, health back to full, and "Level Up"
## announced in the middle of the screen (also L, for testing: shows the current level).
func _play_level_up() -> void:
	_level_up.play(_player)
	_impacts.lens_flare(_player.global_position + Vector2(0.0, -_level_up.body_middle),
		_player.z_index + 300, level_up_flare_intensity, level_up_flare_color)
	_player.heal_full()
	_game_hud.announce("Level Up", "You've reached level %d." % _level)


## Loads the segments near the player and unloads far ones (see stream_load_distance).
func _physics_process(_delta: float) -> void:
	if _world.layout == null:
		return
	var x: float = _focus().x
	if _nav.active:
		_nav.top_limit = _bounds.position.y + _nav.settings.fly_top_margin
		_nav.bottom_limit = _bounds.end.y - _nav.settings.fly_bottom_margin
	_check_lunge()
	_regenerate(_delta)
	if Engine.get_physics_frames() % 20 == 0:
		_npcs.wake_near(x)
		_npcs.update_respawns(x, 20.0 / float(Engine.physics_ticks_per_second))
		_pickups.wake_near(x)
		_keep_combat_music()
	if not _building:
		_stream(x)


## One step of streaming around [param x] (the player's, global): unloads a far segment,
## or starts building a near one that isn't there (one at a time).
func _stream(x: float) -> void:
	var width: float = _world.get_width()
	for index: int in _segments:
		if index != 0 and _span_distance(index, x, width) > stream_unload_distance:
			_unload_segment(index)
			return
	var here: int = floori(x / width)
	for index: int in [here, here + 1, here - 1]:
		if not _segments.has(index) and _span_distance(index, x, width) < stream_load_distance:
			_add_segment(index)
			return


## How far (px along x) [param x] is from segment [param index] (0 inside it).
func _span_distance(index: int, x: float, width: float) -> float:
	var left: float = index * width
	return maxf(maxf(left - x, x - (left + width)), 0.0)


## Builds segment [param index] (its layout made now if it is new, else the one it had)
## over several frames (it is still well off screen), then gives it its coins and bandits.
func _add_segment(index: int) -> void:
	_building = true
	var generation: int = _world_generation
	var fresh: bool = not _layouts.has(index)
	var layout: WorldLayout = _layout_for(index)
	var segment: GeneratedWorld = (load(_world.scene_file_path) as PackedScene).instantiate()
	segment.name = "GeneratedWorld%s%d" % ["L" if index < 0 else "R", absi(index)]
	segment.share_materials_from = _world
	segment.tree_picker = _pick_tree
	segment.position = Vector2(index * _world.get_width(), 0.0)
	_world.add_sibling(segment, true)
	await segment.build_over_frames(layout)
	if generation != _world_generation:
		segment.queue_free()  # a new world started meanwhile
		return
	_segments[index] = segment
	if fresh:
		_game_hud.minimap.add_segment(index, layout)
	await _on_segment_added(segment, index, -1, true)
	_building = false


## Segment [param index]'s layout: the one it had, or a new one joined on to its
## neighbor's (toward segment 0; made first if need be). Kept for good once made.
func _layout_for(index: int) -> WorldLayout:
	if _layouts.has(index):
		return _layouts[index]
	var toward_start: int = -1 if index > 0 else 1
	var neighbor: WorldLayout = _layout_for(index + toward_start)
	var layout: WorldLayout
	if index > 0:
		layout = WorldGenerator.new().generate(_world.settings, _segment_seed(index), neighbor.surface[neighbor.width() - 1])
	else:
		layout = WorldGenerator.new().generate(_world.settings, _segment_seed(index), neighbor.surface[0]).mirrored()
	_layouts[index] = layout
	return layout


## Frees segment [param index] and everything of it (bandits, alive or dead; pickups),
## keeping its lasting pickups for when it loads again. It is hidden at once and freed a
## part a frame (each a few ms), so it doesn't hitch; no other segment starts meanwhile.
func _unload_segment(index: int) -> void:
	_building = true
	var generation: int = _world_generation
	var segment: GeneratedWorld = _segments[index]
	_segments.erase(index)
	_update_bounds()
	segment.visible = false
	segment.process_mode = Node.PROCESS_MODE_DISABLED
	var plant_wobble: PlantWobble = get_node_or_null(^"PlantWobble") as PlantWobble
	if plant_wobble != null:
		plant_wobble.remove_world(segment)
	var left: float = index * _world.get_width()
	_saved_pickups[index] = _pickups.take_between(left, left + _world.get_width())
	_npcs.unload(index)
	for source: Variant in _collect_rows.keys():
		if not is_instance_valid(source) or segment.is_ancestor_of(source as Node):
			_collect_rows.erase(source)
	for child: Node in segment.get_children():
		await get_tree().process_frame
		if generation != _world_generation:
			break
		if is_instance_valid(child):
			child.free()
	segment.queue_free()
	if generation == _world_generation:
		_building = false


## A segment was built: its bushes wobble, it gets coins (scattered the first time, else
## the ones left lying there) and bandits, its loot comes back, and the camera and the
## fall-out line cover it. [param spread]: coins and bandits in separate frames.
func _on_segment_added(segment: GeneratedWorld, index: int, clear_column: int, spread: bool = false) -> void:
	var plant_wobble: PlantWobble = get_node_or_null(^"PlantWobble") as PlantWobble
	if plant_wobble != null:
		plant_wobble.add_world(segment)
	if spread:
		await get_tree().process_frame
	if _saved_pickups.has(index):
		for saved: Dictionary in _saved_pickups[index]:
			_pickups.spawn(saved.definition, saved.point, int(saved.z))
		_saved_pickups.erase(index)
	else:
		_scatter_coins(segment, clear_column)
	_restore_loot(segment)
	if spread:
		await get_tree().process_frame
	await _npcs.populate(segment, segment.layout, clear_column, index, spread)
	_npcs.wake_near(_focus().x)
	_pickups.wake_near(_focus().x)
	_update_info()
	_update_bounds()


## The camera and the fall-out line cover the loaded segments.
func _update_bounds() -> void:
	var bounds := Rect2()
	for index: int in _segments:
		var each: Rect2 = (_segments[index] as GeneratedWorld).get_bounds()
		bounds = bounds.merge(each) if bounds.has_area() else each
	_camera.set_bounds(bounds)
	_player.kill_y = bounds.end.y
	_bounds = bounds


## Where the world streams around (and the minimap and region title follow): the player,
## or his soul while it crosses Nav.
func _focus() -> Vector2:
	return _nav.get_soul_position() if _nav != null and _nav.active else _player.global_position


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
		# bleed() sends most drops along its direction: out of the neck.
		_blood.bleed(neck.origin, neck.x, lerpf(1.0, 0.25, float(i) / maxf(decapitation_spurts - 1, 1)),
				draw_z, npc.z_index, false)  # drops only: splats are for impacts
		await get_tree().create_timer(decapitation_spurt_gap).timeout


## A dying NPC (or the player) lets go of what it held: each item is thrown up and away
## (from the player, or the way [param away] says), spinning, and falls, bounces and fades
## (FallingGear).
func _drop_held(npc: PlayerController, away: float = 0.0) -> void:
	var combat: PlayerCombat = npc.get_node_or_null(^"Combat") as PlayerCombat
	if combat == null or _falling_gear == null:
		return
	if away == 0.0:
		away = signf(npc.global_position.x - _player.global_position.x)
	if away == 0.0:
		away = 1.0
	for item: Dictionary in combat.release_held():
		var velocity := Vector2(away * randf_range(drop_side_speed.x, drop_side_speed.y) + randf_range(-60.0, 60.0),
			-randf_range(drop_up_speed.x, drop_up_speed.y))
		_falling_gear.drop(item.texture, item.transform, int(item.z), velocity,
			randf_range(drop_spin.x, drop_spin.y) * (1.0 if randf() < 0.5 else -1.0))


## A dead NPC may drop coins (its definition's chance and count), and a heart (its
## health_drop_chance, only while the player is hurt): they pop out of the body and come to
## rest on the ground under them, never into a wall: they fly away from a wall close on one
## side, and bounce off walls within reach (see coin_wall_reach).
func _on_npc_died(npc: NpcController) -> void:
	_drop_held(npc)
	# Its ghost rises out of the corpse (copied now: whole, upright, empty-handed), and its
	# soul will wait here in Nav the next time he dies.
	var snapshot: Dictionary = GhostBody.capture(npc.rig)
	var hip_bone: Node2D = npc.rig.find_child("Hip", true, false) as Node2D
	var died_at: Vector2 = hip_bone.global_position if hip_bone != null else npc.global_position + Vector2(0.0, -60.0)
	if not snapshot.is_empty():
		_slain.append({"snapshot": snapshot, "at": died_at})
	_ghosts.spawn(snapshot, died_at, npc.z_index + npc.rig.z_index, func() -> Variant:
		if not is_instance_valid(npc):
			return null
		var ragdoll: PhysicsRagdoll = npc.get_physics_ragdoll()
		return ragdoll.get_center() if ragdoll != null else null)
	var definition: NpcDefinition = npc.definition
	if definition != null and definition.xp > 0:
		var chest: Node2D = npc.rig.find_child("Torso", true, false) as Node2D
		_damage_numbers.spawn_xp(chest.global_position if chest != null else npc.global_position + Vector2(0.0, -90.0),
			definition.xp)
		_add_xp(definition.xp)
	if definition == null:
		return
	var drops: Array[PickupDefinition] = []
	if coin != null and randf() < definition.coin_drop_chance:
		var coins: int = randi_range(definition.coin_drop_count.x, maxi(definition.coin_drop_count.y, definition.coin_drop_count.x))
		for i: int in coins:
			drops.append(_pick_coin())
	var hurt: float = 1.0 - _player.health / maxf(_player.max_health, 1.0)  # 0 at full health
	if not _player.is_dead() and hurt > 0.0 \
			and randf() < definition.health_drop_chance + definition.health_drop_low_bonus * hurt:
		var heart: PickupDefinition = _pick_weighted(definition.health_drops, definition.health_drop_weights)
		if heart != null:
			drops.insert(drops.size() / 2, heart)  # in the middle of the burst
	if drops.is_empty():
		return
	var count: int = drops.size()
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
		var pickup: Pickup = _pickups.spawn(drops[i], Vector2(x, from.y), npc.z_index + 5)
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


func _on_pickup_collected(definition: PickupDefinition, amount: int, at: Vector2) -> void:
	# Coins: their amount is their worth in gold (silver 1, gold 5).
	if definition.id == &"gold" or definition.id == &"silver":
		_coin_flare(at)
		_gold += amount
		_game_hud.set_gold(_gold)
		_update_info()
	elif definition.id == &"health":
		# A heart: its amount in health (not past max), "+N HP" over it, a red glow on him.
		var before: float = _player.health
		_player.heal(float(amount))
		var healed: int = roundi(_player.health - before)
		if healed > 0:
			_damage_numbers.spawn_heal(at + Vector2(0.0, -20.0), healed)
			_heal_glow.play(_player)


## A coin picked up at [param at]: counts the chain of quick pickups, and from the
## coin_flare_from-th on, sometimes a small white lens flare (ImpactEffects.lens_flare).
func _coin_flare(at: Vector2) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	_coin_chain = _coin_chain + 1 if now - _coin_chain_at <= coin_chain_gap else 1
	_coin_chain_at = now
	if _coin_chain >= coin_flare_from and randf() < coin_flare_chance:
		var spot: Vector2 = at + Vector2.from_angle(randf() * TAU) * randf() * coin_flare_scatter
		_impacts.lens_flare(spot, _player.z_index + 300, coin_flare_intensity, Color.WHITE,
			coin_flare_size * randf_range(0.75, 1.25), PI)


func _on_player_bit(mouth: Vector2, facing: int) -> void:
	_impacts.spit(mouth, facing, _player.z_index)


## The player swallowed food: its heal over time starts (OverTimeEffects), and its
## heal_amount in health at once (not past max), "+N HP" from his middle and the heart's
## red glow on him, like a heart pickup.
func _on_player_ate(item: ItemDefinition, mouth: Vector2) -> void:
	if _player.is_dead():
		return
	_food_effects.add(item)
	if item.heal_amount <= 0:
		return
	var before: float = _player.health
	_player.heal(float(item.heal_amount))
	var healed: int = roundi(_player.health - before)
	if healed > 0:
		# From his middle (the torso), like the XP number from a dying bandit.
		var chest: Node2D = _player.get_node("Rig").find_child("Torso", true, false) as Node2D
		_damage_numbers.spawn_heal(chest.global_position if chest != null else mouth + Vector2(0.0, 60.0), healed)
		_heal_glow.play(_player)


## One of [param choices], picked by [param weights] (same order; missing ones count 1).
func _pick_weighted(choices: Array[PickupDefinition], weights: PackedFloat32Array) -> PickupDefinition:
	if choices.is_empty():
		return null
	var total: float = 0.0
	for i: int in choices.size():
		total += weights[i] if i < weights.size() else 1.0
	var roll: float = randf() * total
	for i: int in choices.size():
		roll -= weights[i] if i < weights.size() else 1.0
		if roll < 0.0:
			return choices[i]
	return choices[choices.size() - 1]


## A gold coin, or silver_share of the time a silver one.
func _pick_coin() -> PickupDefinition:
	return silver_coin if silver_coin != null and randf() < silver_share else coin


func _update_info() -> void:
	_info.text = "Seed %d    Gold: %d\nA/D: move   Space: jump   Shift: run   S: crouch   1: sword   2: shield   LMB: swing (hold: heavy)   RMB: block (shield)   Mouse: look   Page Up/Down: zoom   E: equipment   B: backpack   Click / F: loot (hovered bush or crate)   N: new world (new bandits too)   Esc: close windows / show or hide debug UI" \
		% [_seed, _gold]
