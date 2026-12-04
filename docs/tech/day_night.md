# Tech — Day/night, sky and sun

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/world.md` §2._

**Status (2026-12-01):** working in `scenes/levels/worldgen_test.tscn`. Night changes lighting and ambience (stars) only; fireflies are built but currently not in the level.

| File | Role |
|---|---|
| `scripts/world/day_night.gd` | `DayNight`: the clock. `phase_changed(phase)`, `get_phase()`, `get_hour()`, `set_hour()`, `get_progress()`, `time_scale` |
| `scripts/world/day_night_settings.gd`, `resources/world/day_night_settings.tres` | Lengths: day 600 s, night 360 s, dawn and dusk 90 s each (placeholder), sunrise 05:00 |
| `scripts/world/atmosphere.gd` | `Atmosphere`: reads the clock, drives sky shader, `CanvasModulate` and sun light |
| `scripts/world/sky_cycle.gd`, `sky_keyframe.gd`, `resources/world/sky_cycle.tres` | Keyframes: background, world tint, sun color and energy, stars; plus the sun's path |
| `assets/shaders/sky.gdshader` | Blends two backgrounds, adds stars, sun and glow |
| `assets/shaders/sky_common.gdshaderinc` | Sky color at a screen point; shared by sky, haze and flare |
| `assets/shaders/depth_haze.gdshaderinc`, `depth_haze.gdshader` | Fades background layers into the sky |
| `assets/shaders/lens_flare.gdshader` | Additive full-screen flare and bokeh |
| `scripts/world/fireflies.gd`, `firefly.gd`, `scenes/world/firefly.tscn` | Night fireflies (pooled, each with a `PointLight2D`) |
| `assets/sky/` | The four painted backgrounds |
| `scenes/ui/time_panel.tscn`, `scripts/world/time_panel.gd` | Debug clock, slider, Pause / 1x / 10x / 60x |

- **Time:** 24 clock hours = 960 s, so an hour is 40 s. Sunrise 05:00, sunset 20:00. Dawn and dusk are the first and last 90 s *of the day*, so night is exactly 360 s.
- **Progress** runs 0 (sunrise) → 1 (sunset) → 2 (next sunrise). Keyframes use it, so they survive changes to the lengths. Two neighboring keyframes with the same background make a hold.
- **Not an autoload yet** (that needs a Project Settings change). Levels hold a `DayNight` node; nothing depends on its path, so it can become an autoload.
- Fast-forward changes only this clock, not physics or wind.
- **Sun glow:** `add_sun_glow()` in `sky_common.gdshaderinc` (shared with the depth haze, so distant layers match) adds a wide sky glow (falloff 420 px), a near glow (75 px, 0.6) and a bright halo hugging the disk (22 px, 0.42, half-way to white). The disk edge in `sky.gdshader` is feathered over about 17 px, so the sun has an aura instead of a crisp rim at every time of day, not just midday.
- **Sun:** screen-space, so it doesn't scroll with the camera. Its light is a large additive `PointLight2D` kept at the sun's on-screen position. No shadows and no normal maps yet, so it brightens whatever is near the sun rather than shading by angle.
- **Stars:** one hashed grid in the shader. Each star has its own threshold, so more appear as `star_amount` rises; each flickers at its own rate.
- The sky is on `CanvasLayer` -10, the flare on 1, the vignette on 2, the color filter on 3 and the HUD on 10, so none of them is tinted or lit.

## Depth haze

- Mesa tiles and plants mix with the sky color *at their own screen position* (glow included), instead of being darkened. Amount per tier: `GeneratedWorld.mesa_haze` (0.06 near, 0.13 far; deliberately subtle). Play-plane objects get 0.
- The haze share ignores `CanvasModulate` (divided out) and lights (custom `light()`), so it matches the sky exactly.
- `GeneratedWorld` copies the sway and haze materials per tier. The level script passes those copies to `Wind.materials` and `Atmosphere.add_sky_users()`. The copies are made at startup, so edit the originals.
- New background layers: use a material with this include and register it with `Atmosphere.add_sky_users()`.

## Lens flare

- Strength: `Atmosphere.flare_strength` (0.1; deliberately very low key) scales flare, bokeh and rays. Fades with the sun.
- Rays and the streak are part of `sky.gdshader`, drawn before the sun's disk and behind the world. The flare overlay never draws over the disk.
- The shader samples the screen at nine points on the sun's disk; anything darker in front hides the flare in proportion. It is a brightness test, so a very bright object over the sun would not count as cover.

## Vignette

`scenes/world/camera_vignette.tscn`, a `CanvasLayer` under the camera: two painted black overlays (`assets/vignettes/`) stretched to the screen, over the world and flare but under the HUD. Strength is each `TextureRect`'s modulate alpha (`Smoky` 0.65, `Edges` 0.6).

## Color filter

`scenes/world/camera_color_filter.tscn` (shader `assets/shaders/color_filter.gdshader`), a `CanvasLayer` under the camera. Desaturates everything drawn below it: sky, world, flare and vignette, but not the HUD. `saturation` on the `Filter` node's material is 0.8, i.e. 20% desaturated (1 = original, 0 = black and white).

## Film grain

`scenes/world/camera_film_grain.tscn` (shader `assets/shaders/film_grain.gdshader`), a `CanvasLayer` (layer 5) under the camera, above the color filter (layer 3) and vignette (layer 2), under the HUD (layer 10). Adds fine, flickering noise to everything below it, strongest in the midtones (like film) and lighter in deep shadow and highlights. Material parameters: `strength` 0.03 (10% of the 0.3 maximum), `grain_size` 1.6 screen px, `frame_rate` 24 new patterns/s, `color_amount` 0.15 (0 = colorless grain).

## Filter sliders

`scenes/ui/filter_panel.tscn` (`FilterPanel`, `scripts/world/filter_panel.gd`) in the test level's HUD, under the time panel. Two sliders, 0 to 100%: **Desaturation** sets the color filter's `saturation` to 1 − value (100% = black and white), **Grain** sets the grain's `strength` to value × `max_grain_strength` 0.3 (the shader's upper limit). They start from the materials' values (desaturation 20%, grain 10%). Changes last until the level is reloaded.

## Fireflies (removed from the level for now)

To bring them back: add a `Node2D` with `fireflies.gd` to the level after `GeneratedWorld`, and assign its `day_night`, `world`, `wind` and `firefly_scene` (`scenes/world/firefly.tscn`).

- 16 pooled fireflies spread over a strip around the camera (at least 2600 px wide) and recycled out of view. They stay 24–300 px above the ground, are pushed a little by the wind, and each comes out and leaves at its own moment of the night, based on the clock (so fast-forward works). They blink: fully lit (0.7–2.2 s) or fully dark (0.8–3 s), never partly transparent. Their light switches with them. They look 128 px ahead to rise over cliffs.
- Godot lights each canvas item with at most 16 lights. World tile layers use `rendering_quadrant_size = 4` so a tile block rarely exceeds that; keep this in mind before adding many more lights.
