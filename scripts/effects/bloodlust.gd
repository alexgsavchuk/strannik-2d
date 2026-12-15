class_name Bloodlust
extends CanvasLayer
## A red haze with blood spots over the whole screen (assets/effects/bloodlust.png) that
## builds the longer the player fights and the more blows he lands, lingers a little after
## the fighting stops, then fades away. Under the hit flash (ScreenBlood), over the world.
##
## Its level (0..1): each blow landed ([method add_hit]) adds hit_gain (more for a strong
## one), and every second in combat adds combat_gain. Combat lasts combat_timeout s past
## the last blow landed or taken ([method notify_combat]). Once out of combat the level
## holds linger s, then falls at fade_rate per s. Nothing shows until the level passes
## onset; from there to 1 it fades in to max_alpha (eased), with a slow, faint pulse.

@export var texture: Texture2D = preload("res://assets/effects/bloodlust.png")
## Opacity at full bloodlust.
@export_range(0.0, 1.0) var max_alpha: float = 0.85
## Level a blow landed adds: hit_gain.x for a light one up to hit_gain.y for a full one.
@export var hit_gain: Vector2 = Vector2(0.03, 0.06)
## Level added per second spent in combat.
@export var combat_gain: float = 0.012
@export var combat_timeout: float = 4.0
## Level the fight must build before any red shows (the first few blows show nothing).
@export_range(0.0, 0.9) var onset: float = 0.25
## Seconds it holds after combat ends, then how fast (level per s) it fades.
@export var linger: float = 2.5
@export var fade_rate: float = 0.12
## How fast (per s) what is shown follows the level (so it builds in smoothly).
@export var follow_rate: float = 1.0
## The pulse: share of the opacity, and speed (rad/s).
@export_range(0.0, 0.5) var pulse: float = 0.08
@export var pulse_speed: float = 2.2

var _rect: TextureRect
var _level: float = 0.0
var _shown: float = 0.0
var _since_combat: float = INF
var _clock: float = 0.0


func _ready() -> void:
	layer = 4
	_rect = TextureRect.new()
	_rect.name = "Lust"
	_rect.texture = texture
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


## The player landed a blow with [param strength] 0..1.
func add_hit(strength: float) -> void:
	_level = minf(_level + lerpf(hit_gain.x, hit_gain.y, clampf(strength, 0.0, 1.0)), 1.0)
	notify_combat()


## Something happened in the fight (a blow taken, blocked): keeps combat going.
func notify_combat() -> void:
	_since_combat = 0.0


## Gone at once (a new world).
func clear() -> void:
	_level = 0.0
	_shown = 0.0
	_since_combat = INF
	_rect.visible = false


func get_level() -> float:
	return _level


func _process(delta: float) -> void:
	_since_combat += delta
	if _since_combat < combat_timeout:
		_level = minf(_level + combat_gain * delta, 1.0)
	elif _since_combat > combat_timeout + linger:
		_level = maxf(_level - fade_rate * delta, 0.0)
	var target: float = clampf((_level - onset) / (1.0 - onset), 0.0, 1.0)
	_shown = lerpf(_shown, target, 1.0 - exp(-follow_rate * delta))
	if target <= 0.0 and _shown < 0.003:
		_shown = 0.0
	_rect.visible = _shown > 0.0
	if not _rect.visible:
		return
	_clock += delta
	var eased: float = _shown * _shown * (3.0 - 2.0 * _shown)
	var beat: float = 1.0 - pulse * (0.5 + 0.5 * sin(_clock * pulse_speed))
	_rect.modulate.a = max_alpha * eased * beat
