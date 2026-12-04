class_name FootstepAudio
extends SoundPool
## Footstep sounds for characters: each step plays one of [member sounds] at random
## (never the same one twice in a row), louder when running, at a slightly random pitch.
## Connect a [HumanoidRig] with [method watch].

@export var sounds: Array[AudioStream] = []
## Volume (dB) of a walking and a running step. A step's strength (HumanoidRig: 0.4
## walking to 1 running, less crouching) blends between them; below walking strength
## (crouching) it gets quieter still.
@export var walk_volume_db: float = -14.0
@export var run_volume_db: float = -7.0
## Pitch range, min and max.
@export var pitch_range: Vector2 = Vector2(0.9, 1.1)

var _rng := RandomNumberGenerator.new()
var _last: int = -1


func watch(rig: HumanoidRig) -> void:
	rig.footstep.connect(_on_footstep)


func _on_footstep(at: Vector2, strength: float, _draw_z: int) -> void:
	play_step(at, strength)


## Plays one step at [param at] (world px); [param strength] as the rig's footstep signal
## gives it. [param volume_offset_db] is added (e.g. quieter for NPCs).
func play_step(at: Vector2, strength: float, volume_offset_db: float = 0.0) -> void:
	if sounds.is_empty():
		return
	var index: int = _rng.randi_range(0, sounds.size() - 1)
	if sounds.size() > 1 and index == _last:
		index = (index + 1 + _rng.randi_range(0, sounds.size() - 2)) % sounds.size()
	_last = index
	var volume: float = lerpf(walk_volume_db, run_volume_db, clampf(inverse_lerp(0.4, 1.0, strength), 0.0, 1.0)) 		+ linear_to_db(clampf(strength / 0.4, 0.05, 1.0))
	play(sounds[index], at, volume + volume_offset_db,
		_rng.randf_range(pitch_range.x, pitch_range.y))
