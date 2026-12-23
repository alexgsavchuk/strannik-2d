class_name FootstepAudio
extends SoundPool
## Movement sounds for characters: each step plays one of [member sounds] at random
## (never the same one twice in a row), louder when running, at a slightly random pitch;
## landing on something, slamming into a wall or the ground (knocked back, ragdolling)
## plays [member impact_sound] by how hard ([method play_impact]); [method play_jump] plays
## [member jump_sound]. Connect a [HumanoidRig]'s steps, landings and impacts with
## [method watch].

@export var sounds: Array[AudioStream] = []
## Volume (dB) of a walking and a running step. A step's strength (HumanoidRig: 0.4
## walking to 1 running, less crouching) blends between them; below walking strength
## (crouching) it gets quieter still.
@export var walk_volume_db: float = -14.0
@export var run_volume_db: float = -7.0
## Pitch range, min and max.
@export var pitch_range: Vector2 = Vector2(0.9, 1.1)

@export_group("Impacts")
@export var impact_sound: AudioStream
## Volume (dB) of the softest impact (strength 0) and the hardest (1); pitch range (harder
## is a little lower). Impacts closer together than impact_gap (s) play once.
@export var impact_volume_db: Vector2 = Vector2(-20.0, -5.0)
@export var impact_pitch: Vector2 = Vector2(0.86, 1.08)
@export var impact_gap: float = 0.06
## A stomp landing: the impact sound this much over a full-strength impact (dB, at full
## strength; less for a weaker stomp), pitched lower. Plays even right after another impact.
@export var stomp_boost_db: float = 6.0
@export var stomp_pitch: Vector2 = Vector2(0.7, 0.82)
## The stomp landing's own sound (the user's stomp.wav, since 2026-12-22), played instead
## of the impact sound: its volume at full strength (less for a weaker stomp, by
## stomp_soft_db at none) and pitch range. None: the impact sound as above.
@export var stomp_sound: AudioStream = preload("res://assets/audio/combat/stomp.wav")
@export var stomp_volume_db: float = -2.0
@export var stomp_soft_db: float = 6.0
@export var stomp_sound_pitch: Vector2 = Vector2(0.95, 1.05)
@export_group("Jump")
@export var jump_sound: AudioStream
@export var jump_volume_db: float = -9.0
@export var jump_pitch: Vector2 = Vector2(0.95, 1.06)

var _rng := RandomNumberGenerator.new()
var _last: int = -1
var _impact_time: float = -INF


func watch(rig: HumanoidRig) -> void:
	rig.footstep.connect(_on_footstep)
	rig.landed.connect(func(at: Vector2, strength: float, _z: int) -> void: play_impact(at, strength))
	rig.impacted.connect(func(at: Vector2, _normal: Vector2, strength: float, _z: int) -> void:
		play_impact(at, strength))


## Something landing on or slamming into a surface at [param at] (world), [param strength]
## 0..1 (a landing: HumanoidRig's 0.25..1 by fall speed). [param volume_offset_db] is added.
func play_impact(at: Vector2, strength: float, volume_offset_db: float = 0.0) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if impact_sound == null or now - _impact_time < impact_gap:
		return
	_impact_time = now
	var s: float = clampf(strength, 0.0, 1.0)
	var pitch: float = lerpf(impact_pitch.y, impact_pitch.x, s) * _rng.randf_range(0.96, 1.04)
	play(impact_sound, at, lerpf(impact_volume_db.x, impact_volume_db.y, s) + volume_offset_db
		+ _rng.randf_range(-1.0, 1.0), pitch)


## A jump at [param at] (world), at a slightly random pitch.
## A stomp landing at [param at] with [param strength] 0..1: louder and deeper than a landing.
func play_stomp(at: Vector2, strength: float) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	if stomp_sound != null:
		_impact_time = Time.get_ticks_msec() / 1000.0
		play(stomp_sound, at, stomp_volume_db - stomp_soft_db * (1.0 - s),
			_rng.randf_range(stomp_sound_pitch.x, stomp_sound_pitch.y))
		return
	if impact_sound == null:
		return
	_impact_time = Time.get_ticks_msec() / 1000.0
	play(impact_sound, at, impact_volume_db.y + lerpf(0.0, stomp_boost_db, s),
		_rng.randf_range(stomp_pitch.x, stomp_pitch.y))


func play_jump(at: Vector2, volume_offset_db: float = 0.0) -> void:
	if jump_sound == null:
		return
	play(jump_sound, at, jump_volume_db + volume_offset_db + _rng.randf_range(-1.0, 1.0),
		_rng.randf_range(jump_pitch.x, jump_pitch.y))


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
