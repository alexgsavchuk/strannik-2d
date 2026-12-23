class_name MusicDirector
extends Node
## The music and the night's sounds (owls, crickets).
##
## [b]Day and night:[/b] [member day_music] plays from dawn to dusk, [member night_music] at
## night ([DayNight] phases); a phase change crossfades between them. A track that fades
## out is paused, not stopped, so it picks up where it left off when it comes back.
##
## [b]Combat:[/b] [method notify_hit] (a blow landed on an enemy) starts combat;
## [method notify_hit] and [method notify_swing] keep it going, and so does anyone being
## after the player ([method set_aggro], which starts it too): it never ends while someone
## is. Once no one is, it ends [member combat_timeout] s after the last hit or swing. [member combat_music] starts at a random
## point in the track when combat starts, fading in over the day/night track (which pauses);
## [member combat_linger] s after combat ends it fades out and the day/night track fades
## back in where it left off. Combat starting again before then keeps it playing.
##
## [b]Owls:[/b] [member owl_sound] hoots once [member owl_first_delay] s after it is
## really dark ([member dark_progress]: the sky's night look, well after sunset), then
## every [member owl_interval] s through the night (combat music or not), on a bus with a
## light echo.
##
## [b]Crickets:[/b] now and then in the dark ([member crickets_interval] s apart), a
## [member crickets_length] s stretch of [member crickets_sound] from a random point in it,
## faded in and out (not during combat; combat fades them out).
##
## [b]Nav:[/b] while [method set_nav] is on (the player's soul crossing Nav), only
## [member nav_music] plays: from its start, fading in over [member nav_fade_in] s while
## everything else fades out (combat ends; no owls or crickets). Off, it fades out and the
## day/night track comes back.
##
## [b]Silent:[/b] [method set_silent] fades every track out (over a given time), e.g. with
## the fade to black at death or to white leaving Nav; let go, whatever is still fading
## out finishes first, the pitch is set back to the [method set_pitch] target (as recorded
## once out of Nav) while nothing is heard, and only then does the music come back (the
## day/night track over a given time, e.g. as the screen clears).

@export var day_night: DayNight
## Night sounds wait for this point of the cycle ([method DayNight.get_progress]: 1 is
## sunset; sky_cycle turns from its dusk look at 0.97 to its night look at 1.14): about
## where sunset turns into night.
@export var dark_progress: float = 1.06

@export_group("Day and night")
@export var day_music: AudioStream
@export var night_music: AudioStream
## Volume (dB) of the day/night music at full.
@export var music_volume_db: float = -12.0
## Time (s) to crossfade between day and night, and to fade the music in at the start.
@export var crossfade_time: float = 4.0

@export_group("Combat")
@export var combat_music: AudioStream
@export var combat_volume_db: float = -9.0
## Combat ends this long (s) after the last hit or swing.
@export var combat_timeout: float = 1.5
## After combat ends, the combat music keeps playing this long (s), then fades out over
## combat_fade_out (s). It fades in over combat_fade_in (s).
@export var combat_linger: float = 0.5
@export var combat_fade_in: float = 0.35
@export var combat_fade_out: float = 3.0
## The random start point is at least this long (s) before the track's end.
@export var combat_start_margin: float = 30.0

@export_group("Nav")
## Nav's soundtrack (default: Spectral Ritual).
@export var nav_music: AudioStream
@export var nav_volume_db: float = -10.0
@export var nav_fade_in: float = 2.5
@export var nav_fade_out: float = 2.0

@export_group("Owls")
@export var owl_sound: AudioStream
@export var owl_volume_db: float = -9.0
@export var owl_pitch: Vector2 = Vector2(0.94, 1.04)
## First hoot this long (s) after night falls; then one every owl_interval (s, min and max).
@export var owl_first_delay: float = 1.0
@export var owl_interval: Vector2 = Vector2(25.0, 55.0)
## The echo: two repeats (ms after the hoot, and their volume in dB), panned apart.
@export var owl_echo_ms: Vector2 = Vector2(340.0, 690.0)
@export var owl_echo_db: Vector2 = Vector2(-9.0, -16.0)

@export_group("Crickets")
@export var crickets_sound: AudioStream
@export var crickets_volume_db: float = -15.0
## First stretch this long (s, min and max) after it gets dark; then one every
## crickets_interval (s, from the end of the last); each lasts crickets_length (s), with
## crickets_fade (s) fades.
@export var crickets_first_delay: Vector2 = Vector2(6.0, 20.0)
@export var crickets_interval: Vector2 = Vector2(18.0, 50.0)
@export var crickets_length: Vector2 = Vector2(5.0, 11.0)
@export var crickets_fade: float = 1.8

const MUSIC_BUS: StringName = &"Music"
const OWL_BUS: StringName = &"OwlEcho"

## One music player and its fade: level 0..1 moving to target at rate (per s).
class Track:
	var player: AudioStreamPlayer
	var volume_db: float = 0.0
	var level: float = 0.0
	var target: float = 0.0
	var rate: float = 1.0
	## Stop (not pause) when faded out, so it starts afresh next time.
	var stop_when_silent: bool = false

var _day: Track
var _night: Track
var _combat: Track
var _nav: Track
var _nav_on: bool = false
var _silent: bool = false
var _pitch: float = 1.0  # the music's speed and pitch now (see set_pitch)
var _pitch_target: float = 1.0
var _silent_fade: float = 2.0  # time (s) tracks take to fade out while silent
var _return_fade: float = -1.0  # the day/night track's fade-in after silence (-1: crossfade_time)
var _hold_quiet: bool = false  # just set off silent: nothing starts until every track is out
var _owl: AudioStreamPlayer
var _crickets: Track
var _crickets_timer: float = INF  # until the next stretch starts
var _crickets_left: float = 0.0  # of the current stretch
var _rng := RandomNumberGenerator.new()
var _clock: float = 0.0
var _in_combat: bool = false
var _last_action: float = -INF  # _clock of the last hit or swing in combat
var _combat_end: float = -INF  # _clock when combat last ended
var _aggro: bool = false  # someone is after the player (set_aggro)
var _owl_timer: float = INF


func _ready() -> void:
	_rng.randomize()
	_ensure_buses()
	_day = _make_track("DayMusic", day_music, music_volume_db, MUSIC_BUS)
	_night = _make_track("NightMusic", night_music, music_volume_db, MUSIC_BUS)
	_combat = _make_track("CombatMusic", combat_music, combat_volume_db, MUSIC_BUS)
	_combat.stop_when_silent = true
	if nav_music == null:
		nav_music = load("res://assets/audio/music/spectral_ritual.mp3") as AudioStream
	_nav = _make_track("NavMusic", nav_music, nav_volume_db, MUSIC_BUS)
	_nav.stop_when_silent = true
	_crickets = _make_track("Crickets", crickets_sound, crickets_volume_db, &"Master")
	_crickets.stop_when_silent = true
	_owl = AudioStreamPlayer.new()
	_owl.name = "Owl"
	_owl.stream = owl_sound
	_owl.bus = OWL_BUS
	add_child(_owl)


## A blow landed on an enemy: starts combat, or keeps it going.
func notify_hit() -> void:
	_last_action = _clock
	if not _in_combat:
		_in_combat = true
		if _combat.level <= 0.0 and not _combat.player.playing:
			_start_at_random(_combat)


## Whether anyone is after the player now (the level checks a few times a second). On:
## starts combat or keeps it going; combat can't end while it is.
func set_aggro(on: bool) -> void:
	_aggro = on
	if on:
		notify_hit()


## A swing: keeps combat going (it doesn't start it).
func notify_swing() -> void:
	if _in_combat:
		_last_action = _clock


func is_in_combat() -> bool:
	return _in_combat


## Nav on (only its music, from the start) or off (back to the day/night music).
func set_nav(on: bool) -> void:
	if on == _nav_on:
		return
	_nav_on = on
	if on:
		_in_combat = false
		_aggro = false
		_combat_end = -INF
		if _nav.player.stream != null:
			_nav.player.stop()
			_nav.level = 0.0


## The music slowed and deepened (pitch_scale: speed and pitch together, e.g. 0.75 a
## quarter slower and lower), eased to over about a second; 1 is as recorded.
func set_pitch(scale: float) -> void:
	_pitch_target = clampf(scale, 0.25, 2.0)


## Silent (fading every track out over [param fade_time] s; -1: nav_fade_out) until set
## off again. Off, [param fade_time] is how long the day/night track takes to come back
## (-1: crossfade_time).
func set_silent(on: bool, fade_time: float = -1.0) -> void:
	var was_silent: bool = _silent
	_silent = on
	if on:
		if fade_time >= 0.0 or not was_silent:  # already fading out: keep that pace
			_silent_fade = fade_time if fade_time >= 0.0 else nav_fade_out
		_return_fade = -1.0
	else:
		_return_fade = fade_time
		_hold_quiet = true  # what is still fading out (e.g. Nav's music) finishes first


func _process(delta: float) -> void:
	_clock += delta
	if not is_equal_approx(_pitch, _pitch_target):
		_pitch = lerpf(_pitch, _pitch_target, 1.0 - exp(-3.0 * delta))
		if absf(_pitch - _pitch_target) < 0.002:
			_pitch = _pitch_target
		for track: Track in [_day, _night, _combat, _nav]:
			track.player.pitch_scale = _pitch
	if (_silent or _hold_quiet) and _pitch != _pitch_target and _all_quiet():
		# Nothing heard: the pitch goes straight to where it should be.
		_pitch = _pitch_target
		for track: Track in [_day, _night, _combat, _nav]:
			track.player.pitch_scale = _pitch
	if _hold_quiet and not _silent and _all_quiet():
		# All silent: back to the recorded pitch at once (unheard), then the music returns.
		_hold_quiet = false
		_pitch = _pitch_target
		for track: Track in [_day, _night, _combat, _nav]:
			track.player.pitch_scale = _pitch
	if _silent or _hold_quiet:
		for track: Track in [_day, _night, _combat, _crickets, _nav]:
			if _silent or track.target > 0.0:
				_fade(track, 0.0, _silent_fade)
			_update(track, delta)
		return
	if _aggro and _in_combat:
		_last_action = _clock
	if _in_combat and not _aggro and _clock - _last_action >= combat_timeout:
		_in_combat = false
		_combat_end = _clock
	var combat_on: bool = _in_combat or _clock - _combat_end < combat_linger
	var night: bool = day_night != null and day_night.get_phase() == DayNight.NIGHT
	var ambient: Track = _night if night else _day
	var other: Track = _day if night else _night
	if _nav_on:
		_fade(_nav, 1.0, nav_fade_in)
		for track: Track in [_day, _night, _combat, _crickets]:
			_fade(track, 0.0, nav_fade_out)
		for track: Track in [_day, _night, _combat, _crickets, _nav]:
			_update(track, delta)
		return
	_fade(_nav, 0.0, nav_fade_out)
	if combat_on:
		_fade(_combat, 1.0, combat_fade_in)
		_fade(ambient, 0.0, combat_fade_in)
		_fade(other, 0.0, combat_fade_in)
	else:
		_fade(_combat, 0.0, combat_fade_out)
		# Back from combat, the day/night track returns as the combat music fades out.
		var back: float = _return_fade if _return_fade >= 0.0 else crossfade_time
		_fade(ambient, 1.0, combat_fade_out if _combat.level > 0.0 else back)
		_fade(other, 0.0, crossfade_time)
		if ambient.level >= 1.0:
			_return_fade = -1.0
	var dark: bool = night and day_night.get_progress() >= dark_progress
	_update_crickets(delta, dark, combat_on)
	for track: Track in [_day, _night, _combat, _crickets, _nav]:
		_update(track, delta)
	_update_owl(delta, dark)


## Whether every track has faded all the way out.
func _all_quiet() -> bool:
	for track: Track in [_day, _night, _combat, _crickets, _nav]:
		if track.level > 0.0:
			return false
	return true


## A stretch of crickets now and then while it's dark.
func _update_crickets(delta: float, dark: bool, combat_on: bool) -> void:
	if crickets_sound == null:
		return
	if not dark:
		_crickets_timer = _rng.randf_range(crickets_first_delay.x, crickets_first_delay.y)
		_crickets_left = 0.0
		_fade(_crickets, 0.0, crickets_fade)
		return
	if _crickets_left > 0.0:
		_crickets_left -= delta
		if _crickets_left <= crickets_fade or combat_on:
			_fade(_crickets, 0.0, crickets_fade * (0.5 if combat_on else 1.0))
		if _crickets_left <= 0.0 or (combat_on and _crickets.level <= 0.0):
			_crickets_left = 0.0
			_crickets_timer = _rng.randf_range(crickets_interval.x, crickets_interval.y)
		return
	_crickets_timer -= delta
	if _crickets_timer > 0.0 or combat_on or _crickets.player.playing:
		return
	_crickets_left = _rng.randf_range(crickets_length.x, crickets_length.y)
	var length: float = crickets_sound.get_length()
	_crickets.player.stream_paused = false
	_crickets.player.volume_db = -80.0
	_crickets.player.play(_rng.randf_range(0.0, maxf(length - _crickets_left, 0.0)))
	_fade(_crickets, 1.0, crickets_fade)


## Hoots once owl_first_delay after it gets dark, then every owl_interval.
func _update_owl(delta: float, dark: bool) -> void:
	if not dark or owl_sound == null:
		_owl_timer = owl_first_delay
		return
	_owl_timer -= delta
	if _owl_timer > 0.0:
		return
	_owl_timer = _rng.randf_range(owl_interval.x, owl_interval.y)
	_owl.volume_db = owl_volume_db + _rng.randf_range(-2.0, 1.0)
	_owl.pitch_scale = _rng.randf_range(owl_pitch.x, owl_pitch.y)
	_owl.play()


func _make_track(track_name: String, stream: AudioStream, volume_db: float, bus: StringName) -> Track:
	var track := Track.new()
	track.player = AudioStreamPlayer.new()
	track.player.name = track_name
	track.player.stream = stream
	track.player.bus = bus
	track.player.volume_db = -80.0
	track.volume_db = volume_db
	_set_loop(stream)
	add_child(track.player)
	return track


func _fade(track: Track, target: float, time: float) -> void:
	track.target = target
	track.rate = 1.0 / maxf(time, 0.01)


## Moves the track's level toward its target; plays (or resumes) it while audible, pauses
## (or stops) it once silent.
func _update(track: Track, delta: float) -> void:
	if track.player.stream == null:
		return
	track.level = move_toward(track.level, track.target, track.rate * delta)
	if track.level > 0.0:
		if track.player.stream_paused:
			track.player.stream_paused = false
		elif not track.player.playing:
			track.player.play()
		# An eased equal-power curve: the fade starts and ends gently (no sudden drop at
		# either end), and a crossfade doesn't dip.
		track.player.volume_db = track.volume_db + linear_to_db(sin(smoothstep(0.0, 1.0, track.level) * PI * 0.5))
	elif track.player.playing:
		if track.stop_when_silent:
			track.player.stop()
		else:
			track.player.stream_paused = true


func _start_at_random(track: Track) -> void:
	if track.player.stream == null:
		return
	var length: float = track.player.stream.get_length()
	var latest: float = maxf(length - combat_start_margin, 0.0)
	track.player.stream_paused = false
	track.player.volume_db = -80.0
	track.player.play(_rng.randf_range(0.0, latest))


static func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


## The Music bus (for a volume setting later) and the owls' echo bus, made here if the
## project's bus layout doesn't have them.
func _ensure_buses() -> void:
	if AudioServer.get_bus_index(MUSIC_BUS) < 0:
		AudioServer.add_bus()
		var music: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(music, MUSIC_BUS)
		AudioServer.set_bus_send(music, &"Master")
	if AudioServer.get_bus_index(OWL_BUS) < 0:
		AudioServer.add_bus()
		var owl: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(owl, OWL_BUS)
		AudioServer.set_bus_send(owl, &"Master")
		var echo := AudioEffectDelay.new()
		echo.tap1_active = true
		echo.tap1_delay_ms = owl_echo_ms.x
		echo.tap1_level_db = owl_echo_db.x
		echo.tap1_pan = -0.35
		echo.tap2_active = true
		echo.tap2_delay_ms = owl_echo_ms.y
		echo.tap2_level_db = owl_echo_db.y
		echo.tap2_pan = 0.35
		echo.feedback_active = false
		AudioServer.add_bus_effect(owl, echo)
