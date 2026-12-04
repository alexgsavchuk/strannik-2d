class_name SoundPool
extends Node2D
## A few reusable positional sound players (sounds are frequent: footsteps, coins).
## [method play] takes a free player, or the one that started longest ago.

## Most sounds playing at once from this pool.
@export var voices: int = 6
@export var bus: StringName = &"Master"

var _players: Array[AudioStreamPlayer2D] = []
var _next: int = 0


func _ready() -> void:
	for i: int in voices:
		var player := AudioStreamPlayer2D.new()
		player.bus = bus
		add_child(player)
		_players.append(player)


## Plays [param stream] at [param at] (world px).
func play(stream: AudioStream, at: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if stream == null or _players.is_empty():
		return
	var player: AudioStreamPlayer2D = null
	for candidate: AudioStreamPlayer2D in _players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = _players[_next]
		_next = (_next + 1) % _players.size()
	player.stream = stream
	player.global_position = at
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
