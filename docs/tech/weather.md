# Tech — Weather

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/world.md` (weather is still marked TBD there)._

**Status (2026-12-06):** working in the test level. Five stages from clear to heavy rain, wandering on their own for testing. Rain and thunder sounds (`audio.md` "Weather"). No puddles, wet surfaces, lightning flashes, snow or fog yet.

| File | What |
|---|---|
| `scripts/world/weather_stage.gd` | `WeatherStage` (Resource): `display_name`, `cover` 0..1, `rain` 0..1, `duration` (min, max s) |
| `resources/world/weather/*.tres` | The stages (below) |
| `scripts/world/weather.gd` | `Weather` (node `Weather` in the test level): current stage, smoothed `get_cover()` / `get_rain()`, wandering |
| `scripts/world/rain.gd` | `Rain` (node `Rain`): falling drops in the world and streaks on screen |
| `scripts/audio/weather_audio.gd` | `WeatherAudio` (node `WeatherAudio`): rain loop and thunder (`audio.md`) |
| `scripts/world/sky_clouds.gd` | `SkyClouds`: background clouds and foreground clouds by cover (`day_night.md` "Clouds") |
| `scripts/world/atmosphere.gd`, `assets/shaders/sky_common.gdshaderinc`, `assets/shaders/color_filter.gdshader` | The sun, the sky and the world's colours under cover |

## Stages

| Stage | `cover` | `rain` | Lasts (s) |
|---|---|---|---|
| Clear | 0 | 0 | 20–40 |
| Partly cloudy | 0.35 | 0 | 15–35 |
| Mostly cloudy | 0.7 | 0 | 15–30 |
| Light rain | 0.88 | 0.35 | 15–30 |
| Heavy rain | 1.0 | 1.0 | 15–30 |

Durations are short for testing (since 2026-12-06; they were 30–110 s).

## Weather (`Weather`)

- **Blending:** cover moves toward the stage's at `cover_rate` 0.06/s (a full clear-to-overcast change takes about 17 s), rain at `rain_rate` 0.1/s (were 0.03 and 0.05). Rain waits until cover is within 0.1 of the stage's, so clouds come before the rain; clearing, rain stops as cover falls.
- **Wandering (testing):** with `wander` on, after the stage's duration it moves one stage up or down the list (`clearing_chance` 50% toward clear; at either end it turns back). It starts at `start_stage` 0 (clear). `set_stage(i)` jumps the target (still blended) and emits `stage_changed`.
- **T (testing):** the `debug_rain` action (T since 2026-12-09, was R; the test level's `_unhandled_input` calls `Weather.toggle_test_rain()`) heads gradually into heavy rain and holds it, wandering off (about 17 s of clouding over, then about 10 s for the rain to build). T again heads back to clear and wanders again if it did before.
- **Held** (since 2026-12-14, `set_held(on)`, `is_held()`; Nav uses it): reports no rain and a clear sky and stops changing until let go, so it resumes as it was. Whatever reads it and keeps state (`Rain`, both `SkyClouds`) is paused by the level meanwhile, so it doesn't drift toward the clear sky (see `nav.md`).
- **Debug:** the time panel shows "Weather: <stage> (cover %, rain %)" and a **Next** button (next stage, wrapping).

## What cover and rain change

- **Sun** (`Atmosphere`): its visibility (disk, glow, rays, flare and its light on the world) × lerp(1, `overcast_sun` 0.04, smoothstep(0.15, 0.8, cover)). Gone by mostly cloudy.
- **Overcast** = smoothstep(0.3, 1.0, cover), sent to every sky user as `overcast`:
  - **Sky** (`painted_sky` in `sky_common.gdshaderinc`, so the depth haze matches): mixed by overcast × 0.65 toward its own grey (× 0.9 + 0.03, a touch blue).
  - **World tint:** greyed toward its own brightness by `overcast_grey` 0.3 × overcast, darkened by `overcast_darken` 0.1 × overcast and by `rain_darken` 0.06 × rain (milder since 2026-12-06: were 0.5, 0.2, 0.12, and the sky 0.8).
  - **Colour:** the camera's colour filter gets `weather_saturation` = lerp(1, `overcast_saturation` 0.75, overcast) (was 0.55), multiplying its own `saturation` (the filter slider still works on top).
- **Background clouds** (`Background/Clouds`, `max_clouds` 16): `count_by_cover` 1 at cover 0 up to 16 at cover 1 (a fraction is a chance of one more); a cloud comes in only while fewer are out, sooner the further short. Opacity × `opacity_by_cover` 0.9–1.6; colour × (1 − `cover_darken` 0.3 × cover) × (1 − `rain_darken` 0.25 × rain), so rain clouds are grey.
- **Foreground clouds** (`WeatherFront/ForegroundClouds`, a second `SkyClouds` on `CanvasLayer` `WeatherFront`, layer 1: over the world and the flare, under the vignette, colour filter and HUD): `max_clouds` 10, `count_by_cover` 0.8–10 (when clear, about one), 2–4 at the start, a new one every 2.5–8 s while short (since 2026-12-08; was 7, 0.4–7, 1–3, 4–12 s); scale 1.3–2.4, opacity 0.05–0.11 (× day/night 1.7 / 0.8, × cover 0.75–1.25: up to about 0.23 by day in heavy rain), `blur` 9, speed 90–220 px/s at wind force 1 (faster than the sky's: nearer), parallax 25–40%, centres 5–75% of the screen height, `fade_time` 8 s. (Until later on 2026-12-06: 0–4, opacity 0.03–0.07, × 0.6–1.6.)

## Rain (`Rain`)

Two kinds of drop, both faint lines slanted by the wind: sideways speed = `Wind.get_force()` × `slant` 0.6 × fall speed (about 31° from upright in a gale, 12° at the default wind 0.35).
- **World drops** (drawn by the `Rain` node, z 250: over the world and characters, under the battle haze; tinted by the `CanvasModulate`): `world_rate` 1100/s × rain (at most `max_world_drops` 2000), starting `MARGIN` 120 px above the view, spread upwind so the slanted rain covers it. Each is raycast once when it starts (`GroundProbe.GROUND_MASK`, from its start along its whole fall); one starting inside terrain is skipped. It falls at `fall_speed` 2300–3000 px/s and, if the ray hit, stops there with a splash: two short lines kicked up either side (`splash_size` 7 px, `splash_time` 0.12 s, 80% of the drop's opacity). Length 40–95 px, opacity 0.26–0.55, `drop_width` 1.8 px. (Made faster and more prominent on 2026-12-06: were 1500–2000 px/s, 30–70 px, 0.16–0.4, 1.4 px, 750/s.)
- **Screen streaks** (on `screen_layer` `WeatherFront`, through a RenderingServer canvas item; tinted by the world tint by hand): `screen_rate` 460/s × rain (at most 900), across the whole screen and off the bottom without hitting anything, like rain nearer the camera. Faster and longer (3000–3900 px/s, 80–180 px), fainter (0.1–0.26), 2 px wide (were 2000–2800 px/s, 60–140 px, 0.06–0.17, 1.6 px, 320/s).
- Opacity × lerp(0.8, 1, rain), so light rain is a little fainter as well as sparser.
- Drops live in packed arrays (removed by swapping with the last); each layer draws all its lines in one multiline call per frame.
