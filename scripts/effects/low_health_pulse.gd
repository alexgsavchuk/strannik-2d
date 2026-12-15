class_name LowHealthPulse
extends CanvasLayer
## A heartbeat over the whole screen while the player is close to death: below
## [member threshold] health the red texture (assets/effects/low_health.png, through
## low_health_pulse.gdshader: multiplied over the picture) beats in a double pulse
## ("lub-dub"), stronger and quicker the lower his health; back at the threshold or more
## (or dead) it fades out. Every beat plays [member beat_sound] (non-positional, Master bus). Over the world and the weather (layer 5, with ScreenBlood), under
## the world's UI and the HUD. Fed by [method set_health].

@export var texture: Texture2D = preload("res://assets/effects/low_health.png")
## Health below which it beats.
@export var threshold: float = 20.0
## Strength of a beat's peak: at the threshold, and at no health left.
@export var beat_strength: Vector2 = Vector2(0.55, 0.9)
## The faint red that stays between beats (share of the beat strength).
@export_range(0.0, 1.0) var rest_share: float = 0.3
## Seconds per heartbeat: at the threshold, and at no health left.
@export var beat_period: Vector2 = Vector2(1.0, 0.7)
## The second beat ("dub"): this long after the first (s), and this strong (share).
@export var second_beat: Vector2 = Vector2(0.27, 0.65)
## How fast (per s) it fades in and out as he crosses the threshold.
@export var fade_speed: float = 2.0

@export_group("Sound")
## Played once per heartbeat: heartbeat.wav (the user's; 1 s, its own "lub" at 0 s and
## "dub" at about 0.27 s, matching second_beat).
@export var beat_sound: AudioStream = preload("res://assets/audio/player/heartbeat.wav")
## Above 0 dB so it carries over the music (the file already peaks near full scale).
@export var beat_volume_db: float = 3.0

var _rect: TextureRect
var _material: ShaderMaterial
var _low: float = 0.0  # 0 (at the threshold) .. 1 (no health): how close to death
var _active: bool = false
var _fade: float = 0.0
var _clock: float = 0.0
var _beating: bool = false  # a beat has started since the pulse came on
var _player: AudioStreamPlayer


func _ready() -> void:
	layer = 5
	_rect = TextureRect.new()
	_rect.name = "Pulse"
	_rect.texture = texture
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://assets/shaders/low_health_pulse.gdshader")
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)
	_player = AudioStreamPlayer.new()
	_player.name = "Heartbeat"
	_player.stream = beat_sound
	_player.volume_db = beat_volume_db
	add_child(_player)


## The player's health is [param health] of [param max_health]; [param dead]: no pulse.
func set_health(health: float, _max_health: float, dead: bool = false) -> void:
	_active = not dead and health > 0.0 and health < threshold
	if _active:
		_low = clampf(1.0 - health / maxf(threshold, 0.01), 0.0, 1.0)


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0 if _active else 0.0, fade_speed * delta)
	if _fade <= 0.0:
		_rect.visible = false
		_clock = 0.0
		_beating = false
		return
	var period: float = maxf(lerpf(beat_period.x, beat_period.y, _low), 0.05)
	if not _beating and _active:
		_beating = true
		_clock = 0.0
		_play_beat()
	elif _clock + delta >= period:
		if _active:
			_play_beat()
		else:
			_beating = false  # fading out: no new beats
	_clock = fmod(_clock + delta, period)
	var beat: float = maxf(_spike(_clock), second_beat.y * _spike(_clock - second_beat.x))
	var strength: float = lerpf(beat_strength.x, beat_strength.y, _low)
	_material.set_shader_parameter(&"intensity", _fade * strength * lerpf(rest_share, 1.0, beat))
	_rect.visible = true


## One beat's shape at [param t] s after it: up in 0.06 s, then dying away.
static func _spike(t: float) -> float:
	if t < 0.0:
		return 0.0
	if t < 0.06:
		return t / 0.06
	return exp(-(t - 0.06) / 0.14)


func _play_beat() -> void:
	if beat_sound != null:
		_player.volume_db = beat_volume_db
		_player.play()
