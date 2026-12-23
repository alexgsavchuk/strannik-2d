class_name NavSettings
extends Resource
## Tuning for Nav, the ghostly world the player's soul crosses back to its body after he
## dies (see NavRealm): how the soul flies, how the souls of those he killed
## hunt and grab it, and how their grip drags it down.

@export_group("Player soul")
## Flying (px/s) and how quickly it gets to that speed or stops (px/s²).
@export var fly_speed: float = 345.0
@export var fly_accel: float = 2600.0
## Letting go, it slows only this fast (px/s²), so it drifts on a little.
@export var drift_decel: float = 900.0
## Sprinting (the run action held): flying speed (px/s).
@export var sprint_speed: float = 580.0
## Dashing (nav_dash, free only): a burst to dash_speed (px/s) for dash_time s, the way he
## steers (else toward the cursor), then easing back; again only after dash_cooldown s.
## It throws a spray of light (the release's, dash_burst strong) and thickens his haze:
## the trail at full and dash_haze times as strong, fading back at dash_haze_fade (1/s).
@export var dash_speed: float = 1150.0
@export var dash_time: float = 0.22
@export var dash_cooldown: float = 1.5
@export_range(0.0, 1.0) var dash_burst: float = 0.55
@export var dash_haze: float = 2.2
@export var dash_haze_fade: float = 1.8
## The cooldown ring: a small ring around him (dash_ring_radius world px, dash_ring_width
## px) filling as the dash comes back, fading in and out at dash_ring_fade (1/s).
@export var dash_ring_radius: float = 100.0
@export var dash_ring_width: float = 3.0
@export var dash_ring_fade: float = 6.0
## The view widens with speed: the camera's zoom × fly_zoom at fly_speed and × sprint_zoom
## at sprint_speed (or faster), × 1 still. It widens at zoom_out_rate and narrows back at
## zoom_in_rate (1/s, eased), so a brief stop barely changes it.
@export var fly_zoom: float = 0.86
@export var sprint_zoom: float = 0.72
@export var zoom_out_rate: float = 1.6
@export var zoom_in_rate: float = 0.7
## Every soul moving (his and the slain's) trails a very faint smoke and faint motes, now
## and then: from trail_min_speed (px/s), trail_moving_share of the most at fly_speed, all
## of it at sprint_speed or faster (a sprint, a lunge). Their strength (0..1).
@export var trail_min_speed: float = 60.0
@export_range(0.0, 1.0) var trail_moving_share: float = 0.3
@export_range(0.0, 1.0) var trail_smoke_alpha: float = 0.1
@export_range(0.0, 1.0) var trail_mote_alpha: float = 0.5
## Nav's current (the way its clouds stream) sweeps the trail away once it has slowed:
## smoke drifts off gently, motes faster (px/s², reached as their own push dies down).
@export var trail_current_smoke: float = 40.0
@export var trail_current_motes: float = 110.0
## Where it starts: this far (px) above the ground at the region's start.
@export var start_height: float = 190.0
## Within this distance (px) of the body's middle, it goes back into the body.
@export var body_reach: float = 70.0
## Within merge_reach (px) of the body's middle the soul is drawn in: over merge_time s it
## drifts onto the body and takes the shape of its ragdoll, the screen whitening (up to
## merge_white) as it does; then it is back (NavRealm.returned).
@export var merge_reach: float = 240.0
## Waking in Nav the soul has the shape its body died in (each limb where the corpse's
## lies, around the soul's middle), holds it unfold_hold s (the screen clearing), then
## unfolds into its own floating pose over unfold_time s. It can't move meanwhile.
@export var unfold_hold: float = 0.15
@export var unfold_time: float = 1.1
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
@export var legs_follow: float = 6.5
@export var arms_follow: float = 11.0
## Swimming like a fish: the thighs sway with the stroke (swim_thigh_wave rad at full
## speed) and the knees bend back with it, up to swim_knee rad (never forward).
@export var swim_thigh_wave: float = 0.2
@export var swim_knee: float = 0.45
## The front and back limbs apart, by a little that drifts at random (each soul its own):
## up to limb_split_legs (thighs; the knees 60% of it) and limb_split_arms (rad), changing
## at about limb_split_rate (Hz).
@export var limb_split_legs: float = 0.14
@export var limb_split_arms: float = 0.22
@export var limb_split_rate: float = 0.3
## The souls of the slain keep their arms more or less at their sides (they reach only
## once holding on): turning sways them by shade_arm_turn of the turn's lag, and their
## momentum (speeding up, slowing, swerving) by up to shade_arm_momentum rad, eased at
## shade_arm_ease (1/s) so they never snap.
@export var shade_arm_turn: float = 0.45
@export var shade_arm_momentum: float = 0.35
@export var shade_arm_ease: float = 4.0
## The player's soul, once it stops, floats back upright (rather than idle_tilt toward
## the cursor), turning at upright_turn (1/s): slowly.
@export var upright_turn: float = 0.3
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
## Whether they appear at all (off 2026-12-14 to 12-15, while the place itself was tuned).
@export var shades_enabled: bool = true
## They notice the player's soul within this distance (px), react after up to
## notice_delay s. Once noticed, they never give up (however far he gets).
## (Noticing starts beyond the screen's edge, so they come into view already coming.)
## (A soul noticing him while out of view starts chasing at once, at full speed.)
@export var notice_distance: float = 2200.0
@export var notice_delay: float = 0.25
## Chasing: speed (px/s, each soul ± chase_spread of it) and steering (px/s²).
@export var chase_speed: float = 320.0
@export_range(0.0, 1.0) var chase_spread: float = 0.35
## Each soul's speed also surges and flags as it goes: ± up to chase_surge of it, on an
## uneven wave of its own, about chase_surge_rate (Hz, min..max per soul).
@export_range(0.0, 1.0) var chase_surge: float = 0.3
@export var chase_surge_rate: Vector2 = Vector2(0.25, 0.7)
@export var chase_accel: float = 650.0
## Where they head (re-picked every chase_lead_repick s): chase_direct_share straight at
## his feet; the rest ahead of him by up to chase_lead s of his motion (at most
## chase_lead_max px) and across his way by up to chase_cut px (to block him). Within
## chase_lead_near px they go for his feet.
@export_range(0.0, 1.0) var chase_direct_share: float = 0.35
@export var chase_lead: float = 1.2
@export var chase_lead_max: float = 900.0
@export var chase_cut: float = 220.0
@export var chase_lead_near: float = 320.0
@export var chase_lead_repick: Vector2 = Vector2(1.5, 4.0)
## Now and then (every chase_burst_interval s, at random per soul) a chasing soul bursts
## after him: chase_burst_boost times its speed for chase_burst_time s, getting there at
## chase_burst_accel (px/s²).
@export var chase_burst_interval: Vector2 = Vector2(2.5, 7.0)
@export var chase_burst_time: Vector2 = Vector2(0.5, 1.1)
@export var chase_burst_boost: float = 2.0
@export var chase_burst_accel: float = 2600.0
## How fast a chasing soul can turn (rad/s): dodged, it carries on and swings round (it
## can be juked). Turning sharply (more than about 90°) it slows to this share to pivot.
@export var chase_turn: float = 3.0
## Within chase_lead_near px of his feet they zero in: turning chase_turn_near times as fast,
## and going at least chase_near_match of his speed (so a fast flier can't simply outrun one
## that has caught up).
@export var chase_turn_near: float = 2.2
@export_range(0.0, 1.5) var chase_near_match: float = 0.9
@export_range(0.0, 1.0) var pivot_slow: float = 0.45
## Lunging: within lunge_range (px) they lunge at lunge_speed (or lunge_outpace times his
## speed, if faster) for lunge_time s, aimed where he will be and steering after him (up to
## lunge_turn rad/s), then drift for lunge_rest s before chasing again.
@export var lunge_range: float = 230.0
@export var lunge_speed: float = 600.0
@export var lunge_outpace: float = 1.25
@export var lunge_turn: float = 6.0
@export var lunge_time: float = 0.32
@export var lunge_rest: float = 0.8
## Hunting, they only reach once close to his feet: within reach_distance (px; easing in
## from it to half of it), up to reach_share of a full reach, swinging their arms at his
## feet, each arm off by up to reach_arm_spread (rad), picked afresh for each reach.
## (Holding on, the hands go right to his ankle.)
@export var reach_distance: float = 170.0
@export_range(0.0, 1.0) var reach_share: float = 0.95
@export var reach_arm_spread: float = 0.35
## The souls of the slain have their shoulders this far (px) lower down the torso than the
## rig's (raised arms looked shrugged).
@export var shade_shoulder_drop: float = 7.0
## They grab the soul when within grab_radius (px) of its feet (chasing, lunging or resting
## after a lunge), anywhere along this frame's movement (so passing fast still counts).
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
## Now and then (every scream_interval s, at random) a distant scream echoes through Nav:
## one of screams at random, at scream_db, pitched scream_pitch (a little low), on its own
## bus (NavScreams: muffled, reverberant, with echoes).
@export var screams: Array[AudioStream] = [
	preload("res://assets/audio/nav/ghost_scream_1.wav"),
	preload("res://assets/audio/nav/ghost_scream_2.wav"),
]
@export var scream_interval: Vector2 = Vector2(14.0, 34.0)
@export var scream_db: float = -12.0
@export var scream_pitch: Vector2 = Vector2(0.8, 0.92)
## Held, the view jitters by up to grip_jitter px (a new offset every grip_jitter_step s),
## grip_jitter_per_soul more (share) for each soul beyond the first.
@export var grip_jitter: float = 5.0
@export var grip_jitter_per_soul: float = 0.35
@export var grip_jitter_step: float = 0.045
## A soul taking hold for the first time pulses the screen's edges (as the world's
## low-health heartbeat, greyed and tinted pulse_tint; the middle gets pulse_center of
## it): grab_pulse_strength over grab_pulse_time s. Breaking free: a big one.
@export var pulse_tint: Color = Color(0.55, 0.58, 0.8)
@export_range(0.0, 1.0) var pulse_center: float = 0.2
@export_range(0.0, 1.0) var grab_pulse_strength: float = 0.55
@export var grab_pulse_time: float = 0.7
@export_range(0.0, 1.0) var release_pulse_strength: float = 1.0
@export var release_pulse_time: float = 1.1
## Held, he still flies (while dragged down), but slower: the first soul holding on slows
## him by first_soul_slow, each more by slow_per_soul (at most down to min_speed_share).
@export_range(0.0, 1.0) var first_soul_slow: float = 0.6
@export_range(0.0, 1.0) var slow_per_soul: float = 0.2
@export_range(0.0, 1.0) var min_speed_share: float = 0.12
## Souls holding on hang from the soul's feet, trailing along its legs; each after the
## first swings out this far (radians) more, alternating sides.
@export var grip_fan: float = 0.5
## Holding on, each swings like a pendulum from his feet as he is jerked about (by the
## wiggles, or his flying): his acceleration pushes it round (as if grip_swing_length px
## long), grip_swing_stiffness pulls it back to its place, grip_swing_damping slows it, and
## it swings at most grip_swing_max rad either way. His acceleration counts up to
## grip_swing_accel_max px/s².
@export var grip_swing_length: float = 70.0
@export var grip_swing_stiffness: float = 22.0
@export var grip_swing_damping: float = 2.2
@export var grip_swing_max: float = 1.2
@export var grip_swing_accel_max: float = 9000.0
## Holding on, its hips sit an arm's stretch from his ankle, plus grip_hand_reach (px: the
## hand past the wrist); a correction of at most grip_fix_max px brings the hands right on.
@export var grip_hand_reach: float = 6.0
@export var grip_fix_max: float = 24.0
## Holding on, it turns its front toward his middle once he is this far (px) to that side.
@export var grip_face_margin: float = 8.0
## Held, they drag him down by the legs: at drag_speed px/s, drag_per_soul faster for each
## soul beyond the first. Dragged drag_depth px in all, he is lost. Free, the drag eases
## off at drag_recover px/s (the screen's colour comes back).
@export var drag_speed: float = 90.0
@export var drag_per_soul: float = 25.0
@export var drag_depth: float = 700.0
@export var drag_recover: float = 220.0
## Struggling (wiggling the mouse while held): each swing of the cursor (a turn back after
## at least wiggle_swing_min screen px one way) fills the ring by struggle_gain × its length
## / wiggle_swing_full (at most wiggle_gain_cap ×), so shaking faster (more swings) and
## harder (longer ones) frees him sooner; it empties by struggle_decay per s for each soul
## holding on. Full: every soul holding on is thrown off.
@export var struggle_gain: float = 0.06
@export var struggle_decay: float = 0.15
@export var wiggle_swing_min: float = 40.0
@export var wiggle_swing_full: float = 320.0
@export var wiggle_gain_cap: float = 1.5
## Held, the soul is jerked about with the cursor: wiggle_follow world px per screen px it
## moves, at most wiggle_max px from where it would be, easing back at wiggle_return (1/s).
@export var wiggle_follow: float = 0.18
@export var wiggle_max: float = 45.0
## Of that jerk, his whole body moves only wiggle_body_share; the rest swings his waist
## and legs: the thighs turn wiggle_leg_bend rad per px of it (his feet going the way he is
## shaken), the knees trailing a little, the chest barely.
@export_range(0.0, 1.0) var wiggle_body_share: float = 0.3
@export var wiggle_leg_bend: float = 0.014
@export var wiggle_return: float = 7.0
## Held, he flails: arms raised flail_arm_raise (rad from hanging down: π is straight up)
## over his head, thrashing there at flail_rate (Hz) up to flail_arms (rad) either way, the
## front and back ones apart by up to flail_split; head and body upright, looking back and forth (turning to the other
## side every look_turn_time s, the head tipped up to flail_head rad either way). Blends in
## and out at flail_blend (1/s).
@export var flail_rate: float = 2.6
@export var flail_arm_raise: float = 2.7
@export var flail_arms: float = 0.55
@export var flail_split: float = 0.6
@export var flail_head: float = 0.5
@export var look_turn_time: Vector2 = Vector2(0.25, 0.8)
@export var flail_blend: float = 6.0
## However many souls hold on, the struggle, the drag, the slowing and the shake count at
## most this many (so the ring can always be beaten by tapping fast enough).
@export var max_counted_souls: int = 5
## Toward being lost the screen darkens (grip_dim overall, grip_edge more toward the
## edges) and loses its colour (grip_mono: how grey, at fully dragged).
@export_range(0.0, 1.0) var grip_dim: float = 0.6
@export_range(0.0, 1.0) var grip_edge: float = 0.85
@export_range(0.0, 1.0) var grip_mono: float = 1.0
## While held: a faint ring around the soul, empty at first, filling with the struggle
## (radius in world px, scaled by the zoom), with grip_text above it (font size in world
## px, as the reload text). It fades in and out at ring_fade (1/s). Each press it pops:
## ring_pop larger and brighter, settling at ring_pop_decay (1/s).
@export var ring_radius: float = 125.0
@export var ring_width: float = 4.5
@export var ring_fade: float = 6.0
@export var ring_pop: float = 0.03
@export var ring_pop_decay: float = 7.0
@export var grip_text: String = "The dead have you!"
@export var grip_text_size: int = 24
## Under it, smaller and dimmer.
@export var grip_subtext: String = "Wiggle the mouse to try and escape."
@export var grip_subtext_size: int = 14
## The first line stays white. The second line, the arrow and the distance turn from
## light blue (NavPointer.color) to grey (NavPointer.ring_subtext_color) over
## grip_text_fade s of being held, and back at grip_text_revert (share/s) once free.
@export var grip_text_fade: float = 5.0
@export var grip_text_revert: float = 2.5
## Thrown off: flung away at shake_speed (px/s), scattered up to shake_scatter (rad) off
## straight away from him, and dazed for shake_daze s.
@export var shake_speed: float = 780.0
@export var shake_scatter: float = 0.8
@export var shake_daze: float = 1.8
## Breaking free: a radial flash of soft light in Nav's blue (gaussian), growing to
## release_glow_radius px and fading over release_glow_time s from release_glow_alpha.
@export var release_glow_color: Color = Color(0.62, 0.76, 1.0)
@export var release_glow_radius: float = 900.0
@export var release_glow_time: float = 1.0
@export_range(0.0, 1.0) var release_glow_alpha: float = 0.35
## ...and the whole screen flashes in it, from release_flash_alpha, over release_flash_time s.
@export_range(0.0, 1.0) var release_flash_alpha: float = 0.35
@export var release_flash_time: float = 0.45
## ...and brief sun rays burst from him (out to release_rays_radius px, from
## release_rays_alpha, over release_rays_time s), with a thin flare streak across them
## (release_streak_height px tall).
@export var release_rays_color: Color = Color(0.86, 0.92, 1.0)
@export var release_rays_radius: float = 460.0
@export var release_rays_time: float = 1.1
@export_range(0.0, 1.0) var release_rays_alpha: float = 0.09
## How fast the rays turn (rad/s at first, slowing to none), the way he flips.
@export var release_rays_turn: float = 2.6
@export var release_streak_height: float = 22.0
## ...and a spray of bokeh (soft discs of light) and motes (NavTrail.burst), this strong.
@export_range(0.0, 1.0) var release_bokeh_alpha: float = 0.1
## The bokeh drifts off with Nav's current (px/s², once its own push has died down).
@export var release_bokeh_current: float = 140.0
## His body in Nav gives off the same, steadily and fewer (amounts alive at once), drifting
## off with the current; and very faint rays (out to body_rays_radius px, two layers
## turning about body_rays_turn rad/s opposite ways, each wavering in strength and size).
@export var body_bokeh_count: int = 6
@export var body_motes_count: int = 18
@export_range(0.0, 1.0) var body_bokeh_alpha: float = 0.08
@export_range(0.0, 1.0) var body_motes_alpha: float = 0.55
@export_range(0.0, 1.0) var body_rays_alpha: float = 0.035
@export var body_rays_radius: float = 650.0
@export var body_rays_turn: float = 0.07
## Its rising specks are swept off by the current too (px/s², along it).
@export var body_mote_current: float = 70.0
## And a faint lens flare on it: a thin streak body_flare_length px wide and
## body_flare_height tall, a small bright star, and a few faint rings along the line from it
## through the middle of the screen; at body_flare_alpha, breathing with the body's pulse.
@export var body_flare_length: float = 760.0
@export var body_flare_height: float = 14.0
@export_range(0.0, 1.0) var body_flare_alpha: float = 0.15
@export_range(0.0, 1.0) var release_motes_alpha: float = 0.8
## Freed, he flips release_spin_turns times over release_spin_time s (slowing as they end).
@export var release_spin_turns: float = 2.0
@export var release_spin_time: float = 1.5
## ...starting curled up (fetal), easing back to his own limbs over release_curl_time s...
@export var release_curl_time: float = 2.2
## ...his body flashing white (release_white: how white) for release_white_time s, as a
## character hit in the world does.
@export_range(0.0, 1.0) var release_white: float = 0.9
@export var release_white_time: float = 0.3
## Freed below release_low_share of his flying range (0 top .. 1 bottom; dragged, he is
## usually past the bottom), he is eased back up to release_recenter_share of it at
## release_recenter_rate (1/s).
@export_range(0.0, 1.5) var release_low_share: float = 0.7
@export_range(0.0, 1.0) var release_recenter_share: float = 0.5
@export var release_recenter_rate: float = 1.2
## ...for at most this long (s); steering downward himself also ends it.
@export var release_recenter_max_time: float = 3.0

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
## How much the halo breathes and wavers (share of its size; twice this of its strength).
@export_range(0.0, 0.5) var halo_waver: float = 0.18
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
