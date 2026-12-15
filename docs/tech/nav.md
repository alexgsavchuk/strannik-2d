# Tech — Nav (the death crossing)

Since 2026-12-14. When the player dies, his soul wakes at the start of the region he died in, in Nav, a ghostly version of the world. He flies back to his body. The souls of the enemies he killed since his last crossing wait near where they died and try to hold him until his life drains. If he reaches the body, he gets up where he fell with full health and keeps his level, XP and items. If they hold him until his life runs out, the run is lost and a new world starts.

## Files

| File | What |
|---|---|
| `scripts/nav/nav_realm.gd` | `NavRealm` (Node, made by the test level): the player's soul, the souls of the slain, the Nav look, and the `merging` / `returned` / `lost` signals |
| `scripts/nav/nav_settings.gd` | `NavSettings` (Resource): every number below |
| `resources/nav/nav_settings.tres` | The settings in use (all defaults) |
| `scripts/nav/nav_pointer.gd` | `NavPointer` (Control): a small white arrow at the screen edge and the distance ("115 m") while the body is off screen, the timed hint under it, and the words over the body |
| `assets/shaders/nav_world.gdshader` | The full-screen Nav look |
| `assets/shaders/nav_body.gdshader` | The player's body glowing in Nav (on a `CanvasGroup` of copies of its sprites) |
| `assets/shaders/nav_grip.gdshader` | The screen darkening while souls hold on |
| `assets/shaders/nav_living.gdshader` | The living as still, soft, misty shapes of Nav's hue |
| `assets/shaders/nav_return_tint.gdshader` | Coming back: the world in Nav's blue, fading to its own colours |
| `assets/audio/music/spectral_ritual.mp3` | Nav's soundtrack ("Spectral Ritual", the user's, 2026-12-14) |
| `scripts/nav/nav_motes.gd` | `NavMotes`: the faint specks streaming with the clouds |
| `scripts/effects/ghost_body.gd` | `GhostBody`: a see-through, posable copy of a rig, shared with the death ghosts (see `gore.md`) |

## Flow (test level, `worldgen_test.gd`)

- **Killing:** `_on_npc_died` captures the NPC's `GhostBody.capture(rig)` snapshot and appends `{snapshot, at}` (its hip) to `_slain`, as well as spawning its death ghost.
- **Dying:** `_on_player_died` captures the player's own snapshot while he still stands. After `death_wait` it fades to black and, if he is still dead, calls `_enter_nav(soul)`:
  - The region the body lies in is found from its x (`_region_start`). The soul starts at that region's start x, except in the first region (around the spawn), where it starts at the spawn point (since 2026-12-14).
  - `_nav_start`, when set, overrides the start (the test start below).
  - `NavRealm.enter(soul, start, body_at, _slain)` is called.
  - `_set_living_shown(false)` hides the NPCs and pickups and disables their processing.
  - **The living as silhouettes** (since 2026-12-14): every NPC still alive shows in Nav as a still, dark, colourless shape of how it stood (no weapons): `NavRealm.living` is the level's `Npcs` node; twice a second `_sync_silhouettes` copies the body sprites (`GhostBody.body_parts`: no held items or blood) of each living NPC not yet copied, once (so they never move), into the `Living` CanvasGroup on the souls' layer (under the souls, over the look and its clouds). The group draws them through `nav_living.gdshader` (since 2026-12-14; first they were near-black, `living_color` (0.06, 0.06, 0.08) at 0.6, far darker than the landscape): one flat fill of `living_color` black at `living_alpha` 0.16, very faint (since 2026-12-14; it was Nav's hue × 0.82 at 0.5 earlier the same day, grey-blue); the edges soft (a 5-tap blur, 2.5 world px) and wavering by `living_waver` 3 world px, the inside mottled by `living_mottle` 0.35, the noise pinned to the world (the camera's `scale` and `origin` are set each frame). One group, so overlaps don't darken. **Flicker** (since 2026-12-14): every silhouette flickers all the time: its `modulate.a` dips by up to `living_flicker` 60% on an uneven wave of three sines (9, 23 and 41 rad/s × `living_flicker_speed` 0.7, about 1–4.6 Hz; its own phase; since 2026-12-15, were 35% and 0.45) (`_flicker_silhouettes`; each `_silhouettes` entry is {shape, rect, touch, seed}). Earlier the same day it flickered only while the soul overlapped one, by up to 70% at full speed. NPCs streamed in later get theirs at the next check; those freed or dead lose theirs; `leave()` clears them all. Tested: 31 living, 31 silhouettes.
  - The camera follows `get_camera_target()` (see "Being held"). The level waits (up to 1200 ticks) for the start segment to stream in, then places the soul `start_height` 190 px above the surface there and snaps the camera.
  - As the screen fades back in, the middle of the screen announces "Nav" / "Realm of wandering souls" (`GameHud.announce`; `_nav_region` holds the words). The subtitle is in `nav_text_color` (0.74, 0.83, 0.92), a neutral light blue, not the usual gold (`RegionTitle.announce`'s new `subtext_color`, since 2026-12-14). "Lost in Nav" / "The dead dragged your soul into the dark." uses the same colour.
  - While in Nav there is no region title at the top (`show_region(null)`, since 2026-12-14). On the way out the real region comes back and is announced as usual.
- **Streaming and the map** follow `_focus()`: the soul's position while in Nav, else the player's. This covers streaming, waking NPCs, the minimap and the region title.
- **Height limits:** each tick `top_limit` is set to the world bounds' top + `fly_top_margin` 450 and `bottom_limit` to the bottom − `fly_bottom_margin` 950 (`NavSettings`, since 2026-12-15; 650 and 1150 on 2026-12-14, and 160 and 120 before that, which let him fly about 1450 px above the ground and 1200 below it). In the test world that is about 1150 px above the ground and 370 below it. The soul flies through all terrain but stays between these. **Eased** (since 2026-12-15; it stopped dead at them): its speed toward a limit is at most `fly_edge_ease` 2.5 × its distance from it (px/s per px), so it slows smoothly from about 250 px out at a sprint and creeps up to the limit (tested: 640 px/s at 344 px, 240 at 92, 32 at 12, 0 at 0, both ways). Still a hard clamp at the top as a safety; below the bottom (bounds changing) it is eased back up at 400 px/s.
- **Runs on drawn frames** (since 2026-12-14): `NavRealm` steps the soul, the souls of the slain and the checks in `_process` (`_step`), not `_physics_process`. The camera follows the soul's anchor every drawn frame, so moving it on physics ticks made the soul judder against the view (most visibly flying fast sideways) whenever the refresh rate wasn't the tick rate. Nav has no collisions, so nothing needs ticks.
- **Going back into the body** (since 2026-12-14; it was a plain touch within `body_reach` 70 px): once the soul's middle is within `merge_reach` 240 px of the body's middle, `_start_merge` takes over. Control is gone, any souls holding on let go (`DAZED`), and it faces the body's way. Over `merge_time` 2.4 s (`_merge_step`):
  - the soul drifts onto the body (its hip from where it was to the ragdoll's middle, smoothstep);
  - its turn and swimming bends ease out (3/s);
  - each of its sprites turns into the matching body sprite as the ragdoll lies (`GhostBody.merge` 0..1, reaching 1 at 85% of the time; `merge_targets` are the body sprites' global transforms from `GhostBody.body_parts`, in the same order; skipped if the counts differ);
  - a white screen (`NavWhite`, layer 25, under the level's fade) rises to `merge_white` 1 (time^1.6).
  Then `returned` fires. Tested: 0.4 merged and 0.2 white 1.2 s in.
- **Returned** (`_on_nav_returned`, since 2026-12-14; was a 0.35 s fade to black and a plain revive): the level's fade (`DeathFade`) turns white at once and takes over from Nav's white, the music stays silent (Nav's faded out over the merge: `merging` → `MusicDirector.set_silent(true, merge_time)`), `_leave_nav()`, `_slain` is cleared, and `revive(ground under the body, get_depth(), get_up_time)` gets him up where he fell, on the plane he lay on, with full health (the ground is a ray down from 30 px above the body's middle, up to 500 px, against his collision mask). Any announcement still up (Nav's name) is cleared (`RegionTitle.clear_banner`). The white fades away over `return_flash` 0.5 s (sine in-out; the fade goes back to black, clear) while he gets up over `get_up_time` 0.55 s (since 2026-12-14; were 0.12 s and 1.1 s, so he got up after the flash), then draws what he held (see `characters.md`). Under it, the world starts in Nav's blue and fades to its own colours over `return_tint_time` 1.6 s: `ReturnTint` (CanvasLayer 6: over the world and the screen filters, under the reticle and the HUDs; made on first use), a `nav_return_tint.gdshader` rect that mixes the view toward `return_tint` (0.62, 0.72, 0.92) × (0.4 + 1.2 × its brightness) by `strength` 1 → 0. NPCs leave him alone while he gets up and for `return_spare` 1 s after (`PlayerController.spare_time`, see `characters.md`). The world's music fades in over `return_music_fade` 1.6 s (since 2026-12-15; it came back 0.6 s after the last heartbeat) while his heart beats `return_beats` 4 times, `return_beat_gap` 0.85 s apart (`heartbeat.wav`, non-positional, from `return_beat_db` +2 dB, `return_beat_fade` 4 dB quieter each). The region title at the top comes back without "Entering ..." (`_quiet_region`). Level, XP, gold and items are untouched.
- **No weather** (since 2026-12-14): `_set_living_shown(false)` holds the `Weather` (`set_held(true)`: `get_rain()` and `get_cover()` report 0, and it stops changing), and hides and pauses `Rain` and the `WeatherFront` layer (screen streaks, foreground clouds). `Rain`'s screen streaks are a RenderingServer item on the layer's canvas, not hidden with the layer, so `rain.gd` hides and clears it on its own visibility change. The fighting's marks are hidden and paused too: `BloodEffects` (blood on the ground and walls), `ScreenBlood`, the low-health pulse, the bloodlust tint and `FallingGear` (weapons knocked flying). Nav's own clouds never read the weather. Showing the living again lets it go on as it was. Tested: the heaviest stage set while in Nav showed no rain.
- **Always day** (since 2026-12-14): `_set_living_shown(false)` saves the clock (`_hour_before_nav`), sets it to `nav_hour` 12 and stops `DayNight`; showing the living again puts the saved hour back and starts it. So he comes back at the time he died (also when lost: the new world then sets its own).
- **Lost** (`_on_nav_lost`): the HUD announces "Lost in Nav" and the screen fades out over 1.2 + 1.6 s. Then:
  - `_leave_nav()` and `_slain` cleared;
  - level 1, XP, gold and skill points 0, `max_health` back to its starting value;
  - `PlayerInventory.reset_to_start()` (`items.md`);
  - the HUD is updated and `_start_world(new seed)` starts a new world.
- `_start_world` also calls `_leave_nav()` and clears `_slain`, so a new world (N) mid-crossing ends it.
- **His real body** is hidden in Nav (`_player.visible`, since 2026-12-14), so the weapons in its hands don't show. Nav's glowing copy stands in for it, and leaves held items out: `PlayerCombat._show_sprite` marks each held-item sprite with meta `held_item`, and `GhostBody.body_parts` skips those (the `Held_` name alone was not enough: a clash with a sprite still being freed renames it, and a weapon showed in Nav). Tested: none copied with a sword in hand.
- **Music:** `_set_living_shown` calls `MusicDirector.set_nav`, so only Nav's soundtrack plays while in Nav (`audio.md`). Dying, the world's music fades out with the fade to black and Nav's starts once Nav is up (since 2026-12-15, `set_silent`; `audio.md`).
- **Health bars:** NPC health bars draw on their own CanvasLayer, so they don't hide with `_npcs`. `HealthBar` hides its canvas when it is no longer visible in the tree (`characters.md`).

## Test start (`debug_start_in_nav`, off since 2026-12-14)

For testing, the run starts dead in Nav (`_debug_nav_start`, deferred from `_ready`; the screen stays black meanwhile):
- It waits for the bandits around the spawn and captures their looks.
- The player is carried, paused, `debug_nav_body_meters` 40 m into region 1 (about 115 m from the spawn). Once that segment is built he is put on the ground there.
- `debug_nav_souls` 10 entries go into `_slain`, spread from 900 px past the spawn to 700 px short of the body, 60–220 px above the ground, in the bandits' looks.
- `_nav_start` is set to the spawn point and a lethal blow with no knockback kills him. `_on_player_died` then waits only 0.2 s.

Turn `debug_start_in_nav` on (Testing group in the inspector) to start a run in Nav; it is off by default (normal play: the run starts in the world).

## The player's soul

- **Look** (since 2026-12-14; was a warm gold tint): a `GhostBody` of his snapshot, tinted with Nav's hue as the souls of the slain are (see below), and as bright (`soul_brightness` 1.25 like theirs, at `soul_alpha` 0.65; it was 1.55 and 0.8 earlier the same day), its ghostly waver and fraying much calmer than a dead enemy's ghost (since 2026-12-14: `soul_waver` 1–4 px instead of 2–10, fraying from `soul_fray_start` 0.55 instead of 0.4, `soul_raggedness` 0.5 instead of 0.8; briefly 0.4–1.5, 0.75 and 0.25 the same day, too plain; via `GhostBody.set_waver`; the waver and noise also no longer change with the camera's zoom or the soul's place on screen, see `gore.md`), thinning as it speeds up (since 2026-12-14: from 30% of `fly_speed` to `sprint_speed` its strength falls to `fast_alpha` 55% of `soul_alpha`, and flickers down by up to `fast_flicker` 25% more on an uneven wave of three sines, 3–13 rad/s; tested: 0.65 still, 0.31–0.40 sprinting), with a faint soft aura (`soul_aura` 0.25, `soul_aura_radius` 14 px, `soul_aura_color` (0.75, 1, 0.95)). No soul in Nav has a wisp (`wisp_alpha` 0 for all since 2026-12-14; it was 0.1, and his 0.18 before that).
- **Flying:** `move_left` / `move_right` and `fly_up` / `fly_down` (new input actions: W, Up, Space / S, Down) at up to `fly_speed` 380 px/s, or `sprint_speed` 640 px/s while `run` (Shift) is held, reaching it at `fly_accel` 2600 px/s². Let go, it slows only at `drift_decel` 900 px/s² (since 2026-12-14; was `fly_accel`), so it drifts on a little: about 80 px from full speed (60 px measured in 0.6 s). Diagonals are normalized.
- **Dash:** pressing one of the four directions twice within `double_tap_window` 0.26 s dashes that way at `dash_speed` 1150 px/s for `dash_time` 0.17 s, then waits `dash_cooldown` 0.45 s. Souls can't grab him while he dashes. Each dash throws off one soul: the one holding on longest is flung away at `shake_speed` 560 px/s and is `DAZED` for `shake_daze` 1.4 s.
- **Swimming toward the mouse** (`_swim`, since 2026-12-14; was leaning into his motion, upright):
  - He faces the cursor's side once it is `face_margin` 40 px to that side and more than `aim_dead_zone` 90 px from his middle (since 2026-12-15; was a 12 px dead zone). The cursor's direction is taken from his middle as if upright (the rotated middle moved as he turned, which turned him again: a jitter with the cursor close). How much he turns toward it at all grows smoothly from 0 at `aim_dead_zone` to full at `aim_full` 220 px (`_swim`'s `aim_pull`). Tested: the cursor wiggling 25 px around his middle for 3 s: no flips, tilt only the idle rocking (±0.07 rad).
  - The body turns so its head points at the cursor while moving. It turns at `body_turn` 6/s. Stopped, it floats back upright (since 2026-12-14; it used to keep `idle_tilt` 0.5 of the cursor's angle), turning only `upright_turn` 1.2/s once still (the rate blends from `body_turn` by speed). Tested: from 1.75 rad, 0.94 after 0.5 s, 0.28 after 1.5 s, 0.09 after 3 s. The souls of the slain still keep `idle_tilt` (`_swim(..., upright_when_still)`).
  - **Treading water** (since 2026-12-14): floating still (fading out by 35% of `fly_speed`), it rocks: its rotation sways by `rock_angle` 0.07 rad at `rock_rate` 0.3 cycles/s, the thighs sway after it by `fishtail` 0.16 rad (1.2 rad of the wave behind) and the knees by 60% of that (2 rad behind), like a fishtail; no other limb motion. Only the player's soul (`_swim(..., upright_when_still)`; the wave is the swim state's `rock`).
  - The legs follow the turn at `legs_follow` 3/s and the arms at `arms_follow` 6/s (since 2026-12-14; was 2.2/s), so they trail it (`thigh_bend` and `arm_swing`, at most 0.9 and 1.2 rad).
  - The chest and head lead what is left of the turn (`chest_lead` 0.35, `head_lead` 0.5, up to 0.8 rad). Moving, the head lifts 0.3 rad to look where he goes.
  - Moving, his chest and head sway gently (`undulation` 0.06 rad at full speed, `stroke_rate` 1 cycle/s at full speed, more when sprinting, up to 1.6×). The legs only trail: no kicking or knee bend (removed 2026-12-14; they kicked and waved before).
  - The mouse is read from the world viewport (`_cursor`). WASD still steers; the cursor only sets where he points.
- **Reaching the body:** his middle within `body_reach` 70 px of the body's middle. The body is marked by a pulsing additive glow (`BodyGlow`).
- **The body** (since 2026-12-14; `enter`'s `body_rig`, the level passes the player's rig):
  - **Glowing copy:** `_show_body` copies the sprites its `RigPainter` draws (`GhostBody.body_parts`) into a `CanvasGroup` on the souls layer, over the look. Each frame they take their source's global transform (`_follow_body`).
  - `nav_body.gdshader` washes its colours `body_whiten` 55% toward a pale glow and brightens them (`body_brightness` 1.3). It pulses every `body_pulse` 2.4 s, with a soft glow around its shape (`body_aura` 0.6, `body_aura_radius` 16 px).
  - **Rising specks:** `BodyMotes`, a `CPUParticles2D` like a heart's rising dots (`Pickup.dot_texture`, additive). `body_motes` 16 at once, each living `body_mote_life` 2.2 s, rise at `body_mote_speed` 15–45 px/s (gravity −20), sized `body_mote_size` 0.25–0.5 of 16 px, from a 140×56 px box over it.
  - **Halo:** `BodyHalo`, a very large (`halo_radius` 1100 px), very faint additive glow with a near-gaussian falloff. Its strength is `halo_alpha` 0.16 × nearness², where nearness runs from 0 at `halo_reach` 2600 px to 1 at the body. It pulses a little.
  - **No words over it** (since 2026-12-15; "Enter your body" floated 120 px above it, `body_text`, now gone). `NavPointer.label_at` remains but nothing calls it.
  - The old small `BodyGlow` still pulses (white now).
- **Pointer** (`NavPointer`, restyled 2026-12-14): while the body is wholly off screen (since 2026-12-14 judged by its bounds, `_body_screen_rect`: its glowing copies' rects on screen, passed to `point_at`; before, only its middle counted, so the arrow showed while half the body was in view; tested: hidden from the moment its edge entered the screen), a small triangle (`arrow_size` 18×16 px, no outline since 2026-12-14) sits `margin` 48 px in from the screen's edge on the line from the middle to the body, in `color` (0.74, 0.83, 0.92, 0.9), the light blue of Nav's subtitles. Beside it, toward the middle (level with it at the sides), always reads "Return to your body" (`hint_text`, from `NavSettings.hint_text`; white, `hint_color`) followed by the distance in parentheses ("(115 m)", since 2026-12-14) in the same light blue, 18 px, with a faint dark outline. (Earlier the same day the distance was white and the words showed only for 6 s after the intro, under it.) It measures against the viewport rect: its own `size` stays 0 on the layer, which hid it until 2026-12-14.

## The souls of the slain

One `GhostBody` per `_slain` entry (pooled), at `shade_alpha` 0.6, each a little fainter or not (0.72–1×: `setup(..., vary = true, vary_hue = false)`). Unlike the overworld's death ghosts, they don't vary in hue.
- **Nav's hue** (since 2026-12-14; was a fixed teal `shade_tint`): every frame each soul, the player's included, is tinted (`GhostBody.set_tint`) by `_soul_tint(at)`:
  - Nav's current mood (`_hue`), graded by the soul's height on screen as the look grades the screen;
  - brightened to full, then mixed with white by `soul_pale` 0.35.

  So they shift with the screen between neutral, bluish and purplish. The player's aura is the same tint, paler still.
- **Off for now** (since 2026-12-14, `shades_enabled` false, so the place itself can be tuned): `enter` makes no souls of the slain at all. Turn it on to bring them back; everything below applies then.
- They have no wisp (`wisp_alpha` 0). Each is placed around where it died, up to `hover_radius` 60 px sideways and 24–96 px above. They are only shown and moved within `active_distance` 2600 px of the soul (sideways), and fade in over 0.8 s when they come into range.

States:

| State | What it does | Leaves when |
|---|---|---|
| `HOVER` | Drifts slowly around its home (`hover_radius`) | The soul is within `notice_distance` 2200 px → `NOTICE` on screen; off screen straight to `CHASE`, already at full speed toward him |
| `NOTICE` | Stops, for 0–`notice_delay` 0.25 s, so they don't all start together | → `CHASE` |
| `CHASE` | Flies at the soul at its own speed (`chase_speed` 230 ± `chase_spread` 15%, `chase_accel` 650), weaving a little, turning at most `chase_turn` 2.4 rad/s | Within `lunge_range` 230 → `LUNGE`; beyond `give_up_distance` 2900 → `RETURN` |
| `LUNGE` | Shoots at the soul at `lunge_speed` 600 for `lunge_time` 0.32 s | → `REST` |
| `REST` | Slows to a stop for `lunge_rest` 0.8 s (the window to slip past) | → `CHASE` |
| `GRAB` | Hangs on to his feet, trailing behind him (see Grip) | Shaken off by a dash → `DAZED` |
| `DAZED` | Coasts to a stop for `shake_daze` | → `CHASE` |
| `RETURN` | Like `HOVER`: drifts back home | Notices him again |

- **Already coming** (since 2026-12-14; was 650 / 0.45 s / 1300, then 1500 / 0.25 / 2200): noticing starts well beyond the screen's edge. A soul that notices him while off screen (`_on_screen`, 60 px margin) skips `NOTICE` and starts chasing at once at full speed, so it comes into view swimming at him. In testing, souls came into view in `CHASE` at 240–250 px/s.
- **Juking** (since 2026-12-14; was steering straight at him at `chase_accel`): a chasing soul turns at most `chase_turn` 2.4 rad/s. Turning more than about 90° slows it toward `pivot_slow` 45% of its speed, so it pivots in a tighter arc. Dodged, it carries on past and swings round, about a 100 px wide arc at full speed. After a lunge it coasts on (`REST`) before turning back.
- **Grabbing:** a chasing or lunging soul within `grab_radius` 46 px of his middle grabs, unless he is dashing.
- **Spacing:** souls not holding on push away from each other within `spacing` 55 px.
- **Look:** once it has noticed him, a soul looks at him and reaches its arms toward him as it gets close (fully while holding on). It bobs gently.
- **Swimming** (since 2026-12-14; was upright, leaning into its sideways speed): every soul swims as the player's does (`_swim`, each with its own state). Its head points along its motion (`idle_tilt` of the way when slow), the chest and head lead, the legs and arms trail. Holding on, its head points at his feet and it keeps stroking at full swimming speed, facing his way. Moving faster than 120 px/s sideways it faces its way (belly down); slower, it faces him.

## Being held

Since 2026-12-14 (later the same day) holding souls drain his life; they no longer drag him down. Earlier that day they pulled him down (`pull_per_soul` 120 px/s each) while the camera held still, and he was lost once wholly below the bottom of the screen; before that, once he had moved 420 px down while held. The blur and stutter went with the drag.
- **Hanging on** (since 2026-12-14; was clinging 34 px from his middle, slowly circling): a soul holding on hangs from his feet (`bottom` × 0.92, along his trailing legs' angle), its hips `top` × 0.85 farther out along the line from his hips to his feet, so it trails behind him like a tail, its hands reaching for the feet. Each holder has a slot (in list order): the first trails straight on, the others swing out by `grip_fan` 0.5 rad more each, alternating sides (±0.5, ±1.0...), with a ±0.12 rad sway. It eases to its place (the angle at 4/s, the position at 12/s), from wherever it grabbed.
- **Slowed:** each soul holding on slows him by `slow_per_soul` 35% (to at least `min_speed_share` 15%).
- **Life** (`_life` 0..1, `get_life()`): while any soul holds on it drains, empty after `grip_life_time` 6 s, at one rate however many hold on (more only means more dashes to shake them all off; each dash throws off one). Free, it refills at `grip_life_recover` 20%/s. Empty: **lost** (`lost`). Reset to full on `enter`. Tested: two holders drained 0.34 in 2 s, then one drained at the same rate; lost when it ran out; the soul didn't move down.
- **The life ring** (`NavPointer.ring_at`, on the pointer's layer 12, so neither the darkening nor the filters touch it): while held, a faint circle around his middle (`ring_radius` 180 world px × zoom; fill white 2%), its arc white 32% for the life left (clockwise from the top) and 8% for the life lost (since 2026-12-14; was 120 px, 4%, 60% and 14%), `ring_width` 2.5 px, like the gun reticle's ring. Above it, "Shake them off!" (`grip_text`, `grip_text_size` 15 world px × zoom, white with a dark outline). It fades in and out at `ring_fade` 6/s.
- **The camera** follows `get_camera_target()`, an anchor easing onto the soul (5/s), always (it held still while held during the drag).
- **Height limits:** he stays within `top_limit` and `bottom_limit`.
- **The screen** (`NavGrip`, layer 6: over the souls, the look and the screen filters, under the HUD and the pointer; `nav_grip.gdshader`): darkens with the life lost (`_grip_effect`, eased 4/s toward 1 − life): `grip_dim` 60% overall at empty, and up to `grip_edge` 85% more toward the edges, the dark closing in from them as it grows. Free, it lightens as the life refills. No blur or stutter.

## The Nav look (`nav_world.gdshader`, reworked 2026-12-14)

- **Layers, back to front:**
  - **`NavBackdrop`** (layer −9): a plain `backdrop` (0.8, 0.82, 0.84) rect over the real sky and its clouds (layer −10). The look tints it into the sky's gradient.
  - **`NavCloudsBack`** (layer −8): `BackClouds`, the overworld's `SkyClouds`, behind the world.
  - The world (layer 0).
  - **`NavLook`** (layer 1), in tree order:
    - `FrontClouds` (`SkyClouds`) over the world;
    - the full-screen look `ColorRect` (this shader, reading the screen with mipmaps), which tints everything under it, clouds included;
    - `Motes` (`NavMotes`), white, over the look.
  - **`NavSouls`** (layer 2, follows the viewport): the souls and the body's glow.
  - **`NavPointer`** (layer 12, over the screen filters at 3–5 and the HUD at 11), so the arrow and distance stay pure white. Until 2026-12-14 it sat on the look layer, under the filters, and came out grey.
- **Tint:**
  - The mood is worked out in `NavRealm._update_hue` (since 2026-12-14, so the souls can match it) and passed as `mood`. The colours and speeds are `NavSettings` `hue_neutral`, `hue_blue`, `hue_purple`, `hue_shift`, `hue_speed` and `hue_gradient`, with the same values as below.
  - The screen is fully desaturated (`desaturate` 1), its contrast lowered to 0.6, and its darks lifted toward the tint (`lift` 0.3). So the land is only about two-thirds as bright as the sky and takes the same hue. (Earlier the same day it was 0.88 / 0.75 / no lift, and the land was much darker.)
  - The tint drifts slowly between `neutral_tint` (0.6, 0.66, 0.68), `blue_tint` (0.48, 0.63, 0.84) and `purple_tint` (0.62, 0.53, 0.8). Two slow waves at `shift_speed` 0.035 cycles/s (and 0.71× that) weigh blue and purple in, scaled by `shift` 0.7.
  - That is mixed (`gradient` 0.55) with a top-to-bottom grade from blue to purple, so the sky reads as bluish above and a little purple lower down.
- **Waver:** 3 px.
- **Blur:** now and then the view goes softly out of focus. Two slow waves, sin(0.29 t) × sin(0.137 t + 1.7); where their product passes 0.5 (`blur_rarity` 0.5), the screen is read from a blurrier mip level, up to `blur` 1.6.
- **Clouds** (the overworld's `SkyClouds`, since 2026-12-14; replaced the shader's noise fog). `NavRealm._make_clouds` builds two sets from the level's cloud paintings (`cloud_textures`, taken from `Background/Clouds`). Both have no wind, weather or world tint (`day_opacity` and `night_opacity` 1); their opacity varies from cloud to cloud.
  - **Back:** `back_cloud_count` 14, scale 0.55–1.3, opacity `back_cloud_opacity` 0.15–0.5 (± `cloud_opacity_jitter` 0.1), blur 5, at `back_cloud_speed` 110–210 screen px/s, parallax 0.08–0.2.
  - **Front:** `front_cloud_count` 8, scale 1.3–2.4, opacity `front_cloud_opacity` 0.06–0.32 (± 0.1), blur 9, at `front_cloud_speed` 200–340 px/s, parallax 0.3–0.45.
  - **Kept coming** (since 2026-12-14): `SkyClouds.follow_flow` (new, on for Nav) brings new clouds in from the side they are flowing in from on screen, counting the camera. That is their drift minus their parallax shift, smoothed. Before, new ones came in upwind and were culled at once whenever the soul flew against the drift, so after the first few no more showed. They fade in over 1.2 s (front) and 1.5 s (back). In testing, 10–14 back and 4–8 front clouds stayed visible over 20 s flying either way.
  - Both cover the whole screen's height and start full (`SkyClouds.fill()`, new: clears them and lays `start_clouds` across the screen).
  - **Steering** (`_steer_drift`): they stream away from the body, against the way to go. `calm_direction` is the way and `calm_force` the speed share. Once the body is passed, the share runs down to 0 and back up the other way at `cloud_turn` 0.8/s, so they slow, stop and turn.
  - They process only while in Nav.
- **Motes** (`NavMotes`, since 2026-12-14; replaced a world-space `GPUParticles2D`): `mote_count` 420 small soft white dots drawn in screen space, additive.
  - Size `mote_size` 2.5–5 px, opacity `mote_alpha` 0.1–0.3.
  - They move with the clouds: the same way and speed share, at `mote_speed` 110–340 screen px/s, shifting against the camera by `mote_parallax` 0.3. Each wanders up and down (`mote_wander` 26 px/s, its own slow wave).
  - **Stirred** (since 2026-12-14): the soul swimming through them (`NavMotes.stir`, called every frame alongside the pointer's update) carries those within `stir_radius` 130 screen px of its middle along its motion (`stir_share` 60% of its screen speed, more the nearer) and pushes them out of its way (35% of its speed), as an extra speed per mote that settles back into the flow at `stir_settle` 1.5/s. Only the motes behind it (its plane and the background).
  - **Near motes** (`FrontMotes`, since 2026-12-14): `front_mote_count` 70 more, in front of the soul: `front_mote_speed` 1.8× as fast, `front_mote_size` 2× as large (5–10 px), wandering 1.5× as much, shifting with the camera by `front_mote_parallax` 0.7. They live on the souls' layer (`NavSouls`, z 100, so over the souls and under the grip's effect); that layer follows the camera, so their transform is set to the inverse canvas transform each frame to keep them in screen space. Not stirred.
  - Leaving one side, a mote comes back in on the other at a new height.
- **Vignette:** 0.75.
- `strength` blends from the living view to Nav.
- `leave()` hides the layers, stops the clouds and motes, puts the souls back in the pool and clears the soul's wisp.

## No UI in Nav (since 2026-12-14)

While in Nav, only the region title (and its banner) shows:
- `_set_living_shown(false)` calls `GameHud.set_only_title(true)`. This hides every HUD part but `region_title` (remembering which were shown), drops a held item and ignores the window keys.
- It also hides the test HUD (`Hud`), the gun reticle layer and `WorldUi` (the world tooltip), and pauses `InteractionHover`.
- On the way out all of it comes back as it was.
- The body pointer is Nav's own, on `NavPointer`.

## Not built yet

- Sound (whispers, a heartbeat while held).
- Any cost for a successful crossing beyond the danger itself.
- Gamepad double-tap: dashes use the same actions, so a stick flicked twice will work, but it is untested.
