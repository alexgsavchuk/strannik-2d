class_name GunReticle
extends Control
## The gun reticle, drawn at the cursor in place of the mouse pointer while the gun in hand
## is raised, aimed or reloading: a centre dot, a faint dark fill and an outer ring.
##
## The ring's radius shows the current spread where the cursor is (the spread angle
## [method PlayerCombat.get_spread_degrees] at the cursor's distance from the muzzle), so it
## widens from the hip, while moving or in the air, and for a moment after each shot. The
## ring is a donut chart of the gun's rounds: one slice per round of its capacity, bright
## while loaded and dimmed once fired. While reloading the slices light up one by one, the
## whole reticle dims a little and "Reloading..." shows just above the ring.
## Over the HUD's windows the normal cursor comes back.

## Whose gun it shows.
var combat: PlayerCombat

@export var dot_radius: float = 2.5
@export var fill_color: Color = Color(0.0, 0.0, 0.0, 0.08)
@export var ring_width: float = 2.0
@export var loaded_color: Color = Color(1.0, 1.0, 1.0, 0.95)
@export var spent_color: Color = Color(1.0, 1.0, 1.0, 0.22)
## A dark edge around the dot, so it reads over the pale sky.
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 0.45)
@export var outline_width: float = 1.5
## Ring radius limits (screen px).
@export var radius_range: Vector2 = Vector2(12.0, 240.0)
## How fast (per s) it fades in and out, and how fast the drawn radius follows.
@export var fade_speed: float = 8.0
@export var radius_ease: float = 18.0
## While reloading: the reticle's opacity share (eased in and out at fade_speed), and the
## "Reloading" line over it, its dots appearing one after another (up to reload_dots, one
## every reload_dot_time s, then over again). Its font size is in world px, scaled by the
## camera zoom like the enemies' names over their health bars (HealthBar.title_size 13),
## so the two always look the same size. Colours, and the gap above the ring (screen px).
@export_range(0.0, 1.0) var reload_dim: float = 0.55
@export var reload_text: String = "Reloading"
@export var reload_dots: int = 3
@export var reload_dot_time: float = 0.3
@export var reload_font_size: int = 13
@export var reload_text_color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var reload_outline_color: Color = Color(0.0, 0.0, 0.0, 0.6)
@export var reload_outline_size: int = 4
@export var reload_text_gap: float = 8.0

var _alpha: float = 0.0
var _reloading: float = 0.0  # 0..1, eased: how far into the reload dimming
var _reload_clock: float = 0.0  # s since the reload began (for the dots)
var _font: Font
var _radius: float = 0.0
var _hiding_mouse: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _exit_tree() -> void:
	_show_mouse(true)


func _process(delta: float) -> void:
	var wanted: bool = _wanted()
	_alpha = move_toward(_alpha, 1.0 if wanted else 0.0, fade_speed * delta)
	var reloading: bool = combat != null and is_instance_valid(combat) and combat.get_reload_progress() >= 0.0
	_reloading = move_toward(_reloading, 1.0 if reloading else 0.0, fade_speed * delta)
	_reload_clock = _reload_clock + delta if reloading else 0.0
	_show_mouse(not wanted)
	if _alpha > 0.0 and combat != null:
		var target: float = _ring_radius()
		_radius = target if _radius <= 0.0 else lerpf(_radius, target, 1.0 - exp(-radius_ease * delta))
	queue_redraw()


## Shown while the gun in hand is raised, aimed or reloading, unless the cursor is over the
## HUD's windows.
func _wanted() -> bool:
	if combat == null or not is_instance_valid(combat) or combat.get_gun() == null:
		return false
	var viewport: Viewport = get_viewport()
	if viewport.has_method(&"gui_get_hovered_control") and viewport.call(&"gui_get_hovered_control") != null:
		return false
	return combat.get_raise() > 0.05 or combat.is_aiming() or combat.get_reload_progress() >= 0.0


## The spread at the cursor, in screen px.
func _ring_radius() -> float:
	var muzzle: Vector2 = combat.get_muzzle()
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	var cursor_world: Vector2 = canvas.affine_inverse() * get_viewport().get_mouse_position()
	if muzzle == Vector2.INF:
		muzzle = (combat.get_parent() as Node2D).global_position
	var distance: float = muzzle.distance_to(cursor_world)
	var world_radius: float = distance * tan(deg_to_rad(combat.get_spread_degrees()))
	return clampf(world_radius * canvas.get_scale().x, radius_range.x, radius_range.y)


func _show_mouse(show: bool) -> void:
	if show == not _hiding_mouse:
		return
	_hiding_mouse = not show
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show else Input.MOUSE_MODE_HIDDEN


func _draw() -> void:
	if _alpha <= 0.0 or combat == null or combat.get_gun() == null:
		return
	var center: Vector2 = get_local_mouse_position()
	var r: float = _radius
	var shown: float = _alpha  # the text keeps the full opacity
	_alpha *= lerpf(1.0, reload_dim, _reloading)  # dimmed while reloading
	draw_circle(center, r, Color(fill_color, fill_color.a * _alpha))
	# The ring: one slice per round.
	var gun: Gun = combat.get_gun()
	var slices: int = maxi(gun.capacity, 1)
	var lit: int = combat.get_loaded()
	var reload: float = combat.get_reload_progress()
	if reload >= 0.0:
		lit = floori(reload * float(combat.get_reload_target()) + 0.0001)
	# Two arcs, no gaps: the loaded rounds' share bright, the fired ones' dim.
	var span: float = TAU / float(slices)
	var split: float = -PI * 0.5 + span * float(clampi(lit, 0, slices))
	var points: int = maxi(8, ceili(r * 0.8))
	if lit > 0:
		draw_arc(center, r, -PI * 0.5, split, points, Color(loaded_color, loaded_color.a * _alpha), ring_width, true)
	if lit < slices:
		draw_arc(center, r, split, PI * 1.5, points, Color(spent_color, spent_color.a * _alpha), ring_width, true)
	# Centre dot.
	draw_circle(center, dot_radius + outline_width, Color(outline_color, outline_color.a * _alpha))
	draw_circle(center, dot_radius, Color(loaded_color, loaded_color.a * _alpha))
	_alpha = shown
	# "Reloading" just above the ring, its dots appearing one by one (centred on the full
	# line, so it doesn't shift as they come).
	if _reloading > 0.0:
		var a: float = shown * _reloading
		var size: int = maxi(roundi(float(reload_font_size) * get_viewport().get_canvas_transform().get_scale().x), 8)
		var dots: int = floori(_reload_clock / maxf(reload_dot_time, 0.01)) % (maxi(reload_dots, 0) + 1)
		var text: String = reload_text + ".".repeat(dots)
		var full: float = _font.get_string_size(reload_text + ".".repeat(reload_dots), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at: Vector2 = (center + Vector2(-full * 0.5, -r - reload_text_gap)).round()
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			reload_outline_size, Color(reload_outline_color, reload_outline_color.a * a))
		draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			Color(reload_text_color, reload_text_color.a * a))
