class_name CombatAudio
extends SoundPool
## Melee sounds: the swing ([method play_swing]), the wet hit on a body
## ([method play_hit]) and, sometimes, the one hit grunting ([method play_grunt]). Every play varies a little (pitch and volume), so repeated swings
## don't sound identical.

@export_group("Swing")
@export var swing_sound: AudioStream
## Volume (dB) of a quick swing; a heavy one is heavy_swing_db louder, at a lower pitch.
@export var swing_volume_db: float = -8.0
@export var heavy_swing_db: float = 2.5
## Pitch range (min, max) of a quick swing, and how much lower a heavy one is.
@export var swing_pitch: Vector2 = Vector2(0.92, 1.12)
@export var heavy_swing_pitch_drop: float = 0.14
## Volume jitter (± dB) per play.
@export var volume_jitter_db: float = 1.5

@export_group("Hit")
## One is picked per hit, never the same twice in a row.
@export var hit_sounds: Array[AudioStream] = []
## Volume (dB) of a weak hit (strength 0) and a full one (1).
@export var hit_volume_db: Vector2 = Vector2(-9.0, -3.0)
@export var hit_pitch: Vector2 = Vector2(0.9, 1.1)

@export_group("Block")
## A blow taken on a shield (the player's on an NPC's, or an NPC's on his): impact_shield.wav
## (the user's, converted from AIFF on 2026-12-07).
@export var block_sound: AudioStream = preload("res://assets/audio/combat/impact_shield.wav")
@export var block_volume_db: Vector2 = Vector2(-6.0, 0.0)
@export var block_pitch: Vector2 = Vector2(0.92, 1.08)

@export_group("Grunt")
## One grunt per hit at most, picked at random (never the same twice in a row), with
## grunt_chance; none within grunt_gap (s) of the last.
@export var grunt_sounds: Array[AudioStream] = []
@export_range(0.0, 1.0) var grunt_chance: float = 0.5
@export var grunt_volume_db: float = 1.0
@export var grunt_pitch: Vector2 = Vector2(0.92, 1.08)
@export var grunt_gap: float = 0.4

var _rng := RandomNumberGenerator.new()
var _last_hit: int = -1
var _last_grunt: int = -1
var _grunt_time: float = -INF


func _ready() -> void:
	super._ready()
	_rng.randomize()


## A swing starting at [param at] (world); [param heavy]: a charged swing.
func play_swing(at: Vector2, heavy: bool) -> void:
	var pitch: float = _rng.randf_range(swing_pitch.x, swing_pitch.y) - (heavy_swing_pitch_drop if heavy else 0.0)
	var volume: float = swing_volume_db + (heavy_swing_db if heavy else 0.0) \
		+ _rng.randf_range(-volume_jitter_db, volume_jitter_db)
	play(swing_sound, at, volume, pitch)


## A blade hit a body at [param at] (world) with [param strength] 0..1.
func play_hit(at: Vector2, strength: float) -> void:
	if hit_sounds.is_empty():
		return
	var index: int = _rng.randi_range(0, hit_sounds.size() - 1)
	if hit_sounds.size() > 1 and index == _last_hit:
		index = (index + 1) % hit_sounds.size()
	_last_hit = index
	var volume: float = lerpf(hit_volume_db.x, hit_volume_db.y, clampf(strength, 0.0, 1.0)) \
		+ _rng.randf_range(-volume_jitter_db, volume_jitter_db)
	play(hit_sounds[index], at, volume, _rng.randf_range(hit_pitch.x, hit_pitch.y))


## A blow stopped by a shield at [param at] (world), [param strength] 0..1.
func play_block(at: Vector2, strength: float) -> void:
	if block_sound == null:
		return
	var volume: float = lerpf(block_volume_db.x, block_volume_db.y, clampf(strength, 0.0, 1.0)) 		+ _rng.randf_range(-volume_jitter_db, volume_jitter_db)
	play(block_sound, at, volume, _rng.randf_range(block_pitch.x, block_pitch.y))


## The body hit at [param at] (world) grunts, with [member grunt_chance].
## A grunt at [param at] now (no chance roll or gap): e.g. each NPC a stomp knocks over.
func play_grunt_now(at: Vector2) -> void:
	if grunt_sounds.is_empty():
		return
	var index: int = _rng.randi_range(0, grunt_sounds.size() - 1)
	play(grunt_sounds[index], at, grunt_volume_db + _rng.randf_range(-volume_jitter_db, volume_jitter_db),
		_rng.randf_range(grunt_pitch.x, grunt_pitch.y))


func play_grunt(at: Vector2) -> void:
	if grunt_sounds.is_empty() or _rng.randf() >= grunt_chance:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _grunt_time < grunt_gap:
		return
	_grunt_time = now
	var index: int = _rng.randi_range(0, grunt_sounds.size() - 1)
	if grunt_sounds.size() > 1 and index == _last_grunt:
		index = (index + 1 + _rng.randi_range(0, grunt_sounds.size() - 2)) % grunt_sounds.size()
	_last_grunt = index
	play(grunt_sounds[index], at, grunt_volume_db + _rng.randf_range(-volume_jitter_db, volume_jitter_db),
		_rng.randf_range(grunt_pitch.x, grunt_pitch.y))
