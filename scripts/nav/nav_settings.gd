class_name NavSettings
extends Resource
## Tuning for Nav, the ghostly world the player's soul crosses back to its body after he
## dies (see NavRealm): how the soul flies and dashes, how the souls of those he killed
## hunt and grab it, and how their grip drags it down.

@export_group("Player soul")
## Flying (px/s) and how quickly it gets to that speed or stops (px/s²).
@export var fly_speed: float = 380.0
@export var fly_accel: float = 2600.0
## Letting go, it slows only this fast (px/s²), so it drifts on a little.
@export var drift_decel: float = 900.0
## Sprinting (the run action held): flying speed (px/s).
@export var sprint_speed: float = 640.0
## Dash (double-tap a direction): speed (px/s), how long (s), the wait before the next,
## and how quickly the second tap must follow the first (s).
@export var dash_speed: float = 1150.0
@export var dash_time: float = 0.17
@export var dash_cooldown: float = 0.45
@export var double_tap_window: float = 0.26
## Where it starts: this far (px) above the ground at the region's start.
@export var start_height: float = 190.0
## Within this distance (px) of the body's middle, it goes back into the body.
@export var body_reach: float = 70.0
## Within merge_reach (px) of the body's middle the soul is drawn in: over merge_time s it
## drifts onto the body and takes the shape of its ragdoll, the screen whitening (up to
## merge_white) as it does; then it is back (NavRealm.returned).
@export var merge_reach: float = 240.0
@export var merge_time: float = 2.4
@export_range(0.0, 1.0) var merge_white: float = 1.0
## How far in from the top and bottom of the world's bounds (px) the soul can fly (the
## level sets top_limit and bottom_limit from these).
@export var fly_top_margin: float = 450.0
@export var fly_bottom_margin: float = 950.0
## Near those limits it slows smoothly instead of stopping dead: its speed toward one is
## at most fly_edge_ease × its distance from it (px/s per px), so it eases in.
@export var fly_edge_ease: float = 2.5
## How strong it shows (the shader's alpha) and how bright (its tint is Nav's hue, as the
## souls of the slain), and its soft aura (strength 0..1, reach px; Nav's hue, paler).
@export_range(0.0, 1.0) var soul_alpha: float = 0.65
@export var soul_brightness: float = 1.25
@export_range(0.0, 1.0) var soul_aura: float = 0.25
@export var soul_aura_radius: float = 14.0
## Moving fast it thins out: at sprint speed its strength is fast_alpha of soul_alpha
## (less the faster), flickering by up to fast_flicker of that (a slow, uneven wave).
@export_range(0.0, 1.0) var fast_alpha: float = 0.55
@export_range(0.0, 1.0) var fast_flicker: float = 0.25
## Its ghostly waver and fraying, much calmer than a dead enemy's ghost: how far its
## outline wavers (px, top and bottom), where fraying starts (0 head .. 1 feet) and how
## ragged it is (see GhostBody.set_waver).
@export var soul_waver: Vector2 = Vector2(1.0, 4.0)
@export var soul_fray_start: float = 0.55
@export_range(0.0, 1.0) var soul_raggedness: float = 0.5
## Floating still, the player's soul rocks gently as if treading water: its body tilts
## back and forth by rock_angle (rad) at rock_rate (cycles/s), its legs swaying after it
## like a fishtail (fishtail rad, a beat behind), fading out as it starts moving.
@export var rock_angle: float = 0.07
@export var rock_rate: float = 0.3
@export var fishtail: float = 0.16
## The wisp trailing every soul (the player's too): its strength (none by default).
@export_range(0.0, 1.0) var wisp_alpha: float = 0.0

@export_group("Swimming")
## The soul swims toward the mouse: its head points at the cursor, fully while it moves
## and idle_tilt of the way while it hovers. How quickly the body turns (1/s), and how
## much more slowly the legs and the arms follow it (1/s): they trail the turn.
@export_range(0.0, 1.0) var idle_tilt: float = 0.5
@export var body_turn: float = 6.0
@export var legs_follow: float = 3.0
@export var arms_follow: float = 6.0
## The player's soul, once it stops, floats back upright (rather than idle_tilt toward
## the cursor), turning at upright_turn (1/s): slowly.
@export var upright_turn: float = 1.2
## The cursor right by the soul: within aim_dead_zone px of its middle it doesn't turn or
## tilt toward it, and the pull grows smoothly out to aim_full px (so tiny moves near it
## don't swing it about); it turns to face the cursor's side only once the cursor is
## face_margin px to that side.
@export var aim_dead_zone: float = 90.0
@export var aim_full: float = 220.0
@export var face_margin: float = 40.0
## How far the chest and head lead a turn (share of what is still left to turn).
@export var chest_lead: float = 0.35
@export var head_lead: float = 0.5
## The swimming wave while moving: how far the chest and head undulate (rad, at full
## speed) and how fast (cycles per second at full speed). The legs only trail.
@export var undulation: float = 0.06
@export var stroke_rate: float = 1.0

@export_group("The living")
## Characters still alive show in Nav as still shapes of how they stood (no weapons): one
## flat fill of living_color at living_alpha (very faint), its edges wavering by
## living_waver (world px) and mottled by living_mottle (nav_living.gdshader).
@export var living_color: Color = Color(0.0, 0.0, 0.0)
@export_range(0.0, 1.0) var living_alpha: float = 0.16
@export var living_waver: float = 3.0
@export_range(0.0, 1.0) var living_mottle: float = 0.35
## They flicker gently all the time: each one's strength drops by up to living_flicker,
## unevenly, at living_flicker_speed (× the wave's base rates, about 1-3 Hz at 1).
@export_range(0.0, 1.0) var living_flicker: float = 0.6
@export var living_flicker_speed: float = 0.7

@export_group("Souls of the slain")
## Whether they appear at all (off for now, while the place itself is tuned).
@export var shades_enabled: bool = false
## They notice the player's soul within this distance (px), react after up to
## notice_delay s, and give up beyond give_up_distance.
## (Noticing starts beyond the screen's edge, so they come into view already coming.)
## (A soul noticing him while out of view starts chasing at once, at full speed.)
@export var notice_distance: float = 2200.0
@export var notice_delay: float = 0.25
@export var give_up_distance: float = 2900.0
## Chasing: speed (px/s, each soul ± chase_spread of it) and steering (px/s²).
@export var chase_speed: float = 230.0
@export_range(0.0, 1.0) var chase_spread: float = 0.15
@export var chase_accel: float = 650.0
## How fast a chasing soul can turn (rad/s): dodged, it carries on and swings round (it
## can be juked). Turning sharply (more than about 90°) it slows to this share to pivot.
@export var chase_turn: float = 2.4
@export_range(0.0, 1.0) var pivot_slow: float = 0.45
## Lunging: within lunge_range (px) they lunge at lunge_speed for lunge_time s, then drift
## for lunge_rest s before chasing again.
@export var lunge_range: float = 230.0
@export var lunge_speed: float = 600.0
@export var lunge_time: float = 0.32
@export var lunge_rest: float = 0.8
## They grab the soul when within grab_radius (px) of its middle (not while it dashes).
@export var grab_radius: float = 46.0
## Hovering where they died: up to this far (px), bobbing.
@export var hover_radius: float = 60.0
## They keep this far (px) apart.
@export var spacing: float = 55.0
## How strong they show and their tint.
@export_range(0.0, 1.0) var shade_alpha: float = 0.6
## Souls farther than this (px along x) from the player's soul are hidden and still.
@export var active_distance: float = 2600.0

@export_group("Grip")
## Each soul holding on slows its flying by this share (at most down to min_speed_share).
@export var slow_per_soul: float = 0.35
@export var min_speed_share: float = 0.15
## Souls holding on hang from the soul's feet, trailing along its legs; each after the
## first swings out this far (radians) more, alternating sides.
@export var grip_fan: float = 0.5
## Held, the soul's life drains: empty after grip_life_time s held (however many hold on;
## more only means more to shake off), and the run is lost. Free, it refills at
## grip_life_recover (share per s). The screen darkens as it drains (grip_dim overall,
## grip_edge more toward the edges, at empty).
@export var grip_life_time: float = 6.0
@export var grip_life_recover: float = 0.2
@export_range(0.0, 1.0) var grip_dim: float = 0.6
@export_range(0.0, 1.0) var grip_edge: float = 0.85
## While held: a faint ring around the soul shows the life left (radius in world px,
## scaled by the zoom), with grip_text above it (font size in world px, as the reload
## text). It fades in and out at ring_fade (1/s).
@export var ring_radius: float = 180.0
@export var ring_width: float = 2.5
@export var ring_fade: float = 6.0
@export var grip_text: String = "Shake them off!"
@export var grip_text_size: int = 15
## A dash throws off one soul (the one holding longest): flung away at shake_speed (px/s)
## and dazed for shake_daze s.
@export var shake_speed: float = 560.0
@export var shake_daze: float = 1.4

@export_group("Look")
## Nav's hue: it drifts between these three (how far: hue_shift, how fast: hue_speed,
## cycles per second), graded bluish at the top of the screen to purplish at the bottom
## (hue_gradient). The souls take it too, paler (soul_pale: share of white mixed in).
@export var hue_neutral: Color = Color(0.6, 0.66, 0.68)
@export var hue_blue: Color = Color(0.48, 0.63, 0.84)
@export var hue_purple: Color = Color(0.62, 0.53, 0.8)
@export_range(0.0, 1.0) var hue_shift: float = 0.7
@export var hue_speed: float = 0.035
@export_range(0.0, 1.0) var hue_gradient: float = 0.55
@export_range(0.0, 1.0) var soul_pale: float = 0.35
## The plain backdrop that stands in for the sky (the Nav look tints it into its
## bluish-to-purplish gradient).
@export var backdrop: Color = Color(0.8, 0.82, 0.84)
## The clouds (the overworld's SkyClouds) stream away from the body, against the way the
## soul should go; once it is passed they slow, stop and turn round at cloud_turn (1/s).
## Behind the world and in front of it: how many, how strong (min far .. max near; each
## ± cloud_opacity_jitter) and how fast (screen px/s, far .. near).
@export var cloud_turn: float = 0.8
@export var back_cloud_count: int = 14
@export var back_cloud_opacity: Vector2 = Vector2(0.15, 0.5)
@export var back_cloud_speed: Vector2 = Vector2(110.0, 210.0)
@export var front_cloud_count: int = 8
@export var front_cloud_opacity: Vector2 = Vector2(0.06, 0.32)
@export var front_cloud_speed: Vector2 = Vector2(200.0, 340.0)
@export var cloud_opacity_jitter: float = 0.1
## Motes: small, faint white specks streaming with the clouds (the same way, at their
## speeds, screen px/s), wandering a little up and down (px/s). How many, their size (px)
## and opacity (min..max), and how much they shift against the camera.
@export var mote_count: int = 420
@export var mote_speed: Vector2 = Vector2(110.0, 340.0)
@export var mote_size: Vector2 = Vector2(2.5, 5.0)
@export var mote_alpha: Vector2 = Vector2(0.1, 0.3)
@export var mote_wander: float = 26.0
@export var mote_parallax: float = 0.3
## Some motes drift in front of everything (the soul too): fewer, faster and larger
## (speed and size are these multiples of the others'), shifting more with the camera.
@export var front_mote_count: int = 70
@export var front_mote_speed: float = 1.8
@export var front_mote_size: float = 2.0
@export var front_mote_parallax: float = 0.7
## The soul swimming through the motes behind it stirs them: those within stir_radius
## screen px of its middle are pushed along its motion (stir_share of its speed) and a
## little out of its way, easing back into the flow at stir_settle (1/s).
@export var stir_radius: float = 130.0
@export var stir_share: float = 0.6
@export var stir_settle: float = 1.5

@export_group("Body")
## The body glows over Nav's look: washed this far toward a pale glow (0..1), this
## bright, pulsing every body_pulse s, with a glow around its shape (strength, reach px).
@export_range(0.0, 1.0) var body_whiten: float = 0.55
@export var body_brightness: float = 1.3
@export var body_pulse: float = 2.4
@export_range(0.0, 1.0) var body_aura: float = 0.6
@export var body_aura_radius: float = 16.0
## A very large, very faint glow around it that grows as the soul nears: its radius (px),
## its strength right at the body, and from how far (px) it starts to show.
@export var halo_radius: float = 1100.0
@export_range(0.0, 1.0) var halo_alpha: float = 0.16
@export var halo_reach: float = 2600.0
## Small white specks rising off it (as off a heart): how many at once, how long each
## lives (s), their speed (px/s, min..max) and size (share of a 16 px dot, min..max).
@export var body_motes: int = 16
@export var body_mote_life: float = 2.2
@export var body_mote_speed: Vector2 = Vector2(15.0, 45.0)
@export var body_mote_size: Vector2 = Vector2(0.25, 0.5)
## The words by the pointer's arrow, before the distance (always, while the body is off
## screen).
@export var hint_text: String = "Return to your body"
