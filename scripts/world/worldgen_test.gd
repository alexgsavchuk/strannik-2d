extends Node2D
## Test level: generates a world, drops the player in it, and lets you try new seeds.

## 0 picks a random seed on start.
@export var start_seed: int = 1
## Column the player starts on (inside the flat safe zone).
@export var spawn_column: int = 4
## Gold coins scattered over each new world: one cluster per this many columns, each
## cluster 1 to max_coin_cluster coins side by side.
@export var coin: PickupDefinition
@export var columns_per_coin_cluster: int = 7
@export var max_coin_cluster: int = 3

@onready var _world: GeneratedWorld = $GeneratedWorld
@onready var _player: PlayerController = $Player
@onready var _camera: FollowCamera = $Camera
@onready var _wind: Wind = $Wind
@onready var _atmosphere: Atmosphere = $Atmosphere
@onready var _info: Label = $Hud/Info
@onready var _hud: CanvasLayer = $Hud
@onready var _pickups: PickupManager = $Pickups
@onready var _dust: DustPuffs = $Dust

var _seed: int = 0
var _gold: int = 0


func _ready() -> void:
	InputDefaults.ensure()
	_wind.materials = _wind.materials + _world.get_mesa_plant_materials()
	_atmosphere.add_sky_users(_world.get_hazed_materials())
	_world.generated.connect(_on_world_generated)
	_player.fell_out_of_world.connect(_respawn)
	_pickups.collected.connect(_on_pickup_collected)
	_dust.watch(_player.rig)
	var combat: PlayerCombat = _player.get_node_or_null(^"Combat")
	if combat != null:
		combat.swing_started.connect(_on_swing_started)
	_world.generate(start_seed if start_seed != 0 else _random_seed())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_world"):
		_world.generate(_random_seed())
	elif event.is_action_pressed(&"toggle_hud"):
		_hud.visible = not _hud.visible


func _random_seed() -> int:
	return randi_range(1, 999999)


func _on_swing_started(_weapon: MeleeWeapon, heavy: bool) -> void:
	_camera.zoom_pop(1.0 if heavy else _camera.pop_quick_share)


func _respawn() -> void:
	_player.spawn_at(_world.get_surface_position(spawn_column))
	_camera.snap_to_target()


func _on_world_generated(layout: WorldLayout) -> void:
	var bounds: Rect2 = _world.get_bounds()
	_camera.set_bounds(bounds)
	_player.kill_y = bounds.end.y
	_respawn()
	_seed = layout.world_seed
	_scatter_coins(layout)
	_update_info()


func _scatter_coins(layout: WorldLayout) -> void:
	_pickups.clear()
	if coin == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.world_seed
	# Not right where the player appears.
	var skip: Array[int] = []
	for column: int in range(spawn_column - 2, spawn_column + 3):
		skip.append(column)
	var clusters: int = maxi(layout.width() / maxi(columns_per_coin_cluster, 1), 1)
	for spot: Dictionary in _world.get_pickup_spots(clusters, rng, skip):
		var count: int = rng.randi_range(1, maxi(max_coin_cluster, 1))
		for i: int in count:
			var offset := Vector2((float(i) - float(count - 1) * 0.5) * 30.0, 0.0)
			_pickups.spawn(coin, (spot.position as Vector2) + offset, int(spot.stand_z) + 5)


func _on_pickup_collected(definition: PickupDefinition, amount: int) -> void:
	if definition.id == &"gold":
		_gold += amount
		_update_info()


func _update_info() -> void:
	_info.text = "Seed %d    Gold: %d\nA/D: move   Space: jump   Shift: run   S: crouch   1: sword   2: shield   LMB: swing (hold: heavy)   RMB: block (shield)   Mouse: look   Page Up/Down: zoom   N: new world   Esc: hide UI" \
		% [_seed, _gold]
