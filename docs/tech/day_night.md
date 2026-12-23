# Tech — Day/night, sky and sun

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/world.md` §2._

**Status (2026-12-01):** working in `scenes/levels/worldgen_test.tscn`. Night changes lighting and ambience (stars) only; fireflies are built but currently not in the level.

| File | Role |
|---|---|
| `scripts/world/day_night.gd` | `DayNight`: the clock. `phase_changed(phase)`, `get_phase()`, `get_hour()`, `set_hour()`, `get_progress()`, `time_scale` (the test level's `DayNight` node sets it to 10 for testing since 2026-12-10; the time panel's speed buttons change it in play) |
| `scripts/world/day_night_settings.gd`, `resources/world/day_night_settings.tres` | Lengths: day 600 s, night 360 s, dawn and dusk 90 s each (placeholder), sunrise 05:00 |
| `scripts/world/atmosphere.gd` | `Atmosphere`: reads the clock, drives sky shader, `CanvasModulate` and sun light |
| `scripts/world/sky_cycle.gd`, `sky_keyframe.gd`, `resources/world/sky_cycle.tres` | Keyframes: background, world tint, sun color and energy, stars; plus the sun's path |
| `assets/shaders/sky.gdshader` | Blends two backgrounds, adds stars, sun and glow |
| `assets/shaders/sky_common.gdshaderinc` | Sky color at a screen point; shared by sky, haze and flare |
| `assets/shaders/depth_haze.gdshaderinc`, `depth_haze.gdshader` | Fades background layers into the sky |
| `scripts/world/mountain_backdrop.gd`, `assets/shaders/mountains.gdshader`, `assets/sky/mountains.png` | The far mountains backdrop (below) |
| `assets/shaders/lens_flare.gdshader` | Additive full-screen flare and bokeh |
| `scripts/world/fireflies.gd`, `firefly.gd`, `scenes/world/firefly.tscn` | Night fireflies (pooled, each with a `PointLight2D`) |
| `assets/sky/` | The four painted backgrounds |
| `scripts/world/sky_clouds.gd`, `assets/shaders/cloud_blur.gdshader`, `assets/sky/clouds/cloud_01..10.png` | `SkyClouds`: faint clouds drifting across the sky (white paintings, 1250–2300 px, from the user's `Documents/Strannik/Clouds`, 2026-12-06; imported with mipmaps) |
| `scenes/ui/time_panel.tscn`, `scripts/world/time_panel.gd` | Debug clock, slider, Pause / 1x / 10x / 60x |

- **Time:** 24 clock hours = 960 s, so an hour is 40 s. Sunrise 05:00, sunset 20:00. Dawn and dusk are the first and last 90 s *of the day*, so night is exactly 360 s.
- **Progress** runs 0 (sunrise) → 1 (sunset) → 2 (next sunrise). Keyframes use it, so they survive changes to the lengths. Two neighboring keyframes with the same background make a hold.
- **Not an autoload yet** (that needs a Project Settings change). Levels hold a `DayNight` node; nothing depends on its path, so it can become an autoload.
- Fast-forward changes only this clock, not physics or wind.
- **Sun glow:** `add_sun_glow()` in `sky_common.gdshaderinc` (shared with the depth haze, so distant layers match) adds a wide sky glow (falloff 420 px), a near glow (75 px, 0.6) and a bright halo hugging the disk (22 px, 0.42, half-way to white). The disk edge in `sky.gdshader` is feathered over about 17 px, so the sun has an aura instead of a crisp rim at every time of day, not just midday.
- **Sun:** screen-space, so it doesn't scroll with the camera. Cloud cover hides it (`weather.md`). Its light is a large additive `PointLight2D` kept at the sun's on-screen position. No shadows and no normal maps yet, so it brightens whatever is near the sun rather than shading by angle.
- **Hills** (since 2026-12-22): a second `MountainBackdrop` "Hills" (the test level's `_hills`), added on the `Background` layer just after the mountains, so in front of them and still behind the world and clouds: `hills_texture` `assets/sky/hills.png` (the user's art, 1920 × 1080, rolling green hills in its lower third, the rest transparent), `hills_parallax` (0.12, 0.08) (the mountains' is (0.05, 0.04): nearer, so they move more), `hills_top_share` 0.07 (0.02 earlier the same day; their tops about 74% down the screen at the start height: behind the ground there, so they only come into view as he climbs and the ground drops away below them; −0.2 at first the same day put them high in view everywhere, "way too high"), `hills_max_rise` 0.2, `hills_haze` 0.15, `hills_night_dim` 0.5 (at the mountains' 0.35 they went nearly black). Registered with `Atmosphere.add_sky_users` like the mountains (tint, night, sky haze) and reset with them on a respawn.
- **Moon** (since 2026-12-18; the user's sprite since the same day, replacing a procedural disk): drawn by `sky.gdshader` (`add_moon`, after the stars, so it hides those behind it): `moon_texture` (`assets/sky/moon.png`, 75 × 75 with alpha; set by `Atmosphere`'s export) drawn `moon_radius` × 2 = 68 px across (at 1080 high), × `moon_color` (Atmosphere's export, (0.88, 0.91, 1)) × `moon_brightness` 1.2, in a cool additive glow (`moon_glow` 0.28: a halo with falloff 30 px and one of 90 px from just inside its edge, plus a wide 340 px one). `Atmosphere` moves it along the sun's path by night (`night_progress`: 0 at sunset, 1 at sunrise; `SkyCycle.get_sun_position`), fading it below the horizon like the sun (`_sun_visibility`, `sun_fade`) and hiding it under clouds as much as the sun (`sun_shown`). Turned by `moon_angle` (set by `Atmosphere`: `moon_lean` 22° × (0.5 − its x) × 2, clamped to ±1), so its bottom leans toward the middle of the screen, most at the ends of its path, level overhead (tested: 15.7° at 21:00, 0 at 00:30, −15.8° at 04:00). Softened by `moon_blur` 2.2 of its own px (the middle and two rings of 8 taps). **Halo** (since 2026-12-18): at each sunset `Atmosphere._roll_halo` gives the night a ring halo with `moon_halo_chance` 60%, at strength 0.5–1 (`moon_halo_strength`; tested 20 of 40 rolls): `moon_halo` in the shader, a soft ring `moon_halo_radius` 135 px, `moon_halo_width` 11, warm (1, 0.88, 0.78) on its inner edge to cool (0.78, 0.86, 1) outside, with a faint fill inside (12%), at `moon_halo_brightness` 0.07, × the moon's visibility. (Smaller and fainter since 2026-12-22: it was 190 px, 16 wide, at 0.14; the shader's default had been lowered to 0.08 but the test level's sky material still set 0.14. Both now hold the new values.) **Diffused glow** (since 2026-12-18): `moon_diffuse` (set by `Atmosphere`, on its own visibility: the moon above the horizon only, not hidden by clouds) = lerp(`moon_diffuse_clear` 0.2, `moon_diffuse_cloudy` 1, smoothstep(0.2, 0.9, cover)) × (1 − 0.5 × rain): a wide additive glow round where the moon is (falloff `moon_diffuse_radius` 230 px, 70%, plus 92 px, 30%) at `moon_diffuse_brightness` 0.32, so under clouds a moonlit patch shows where the disk is hidden. No light of its own (the night tint does that). It isn't in the depth haze (`sky_common`), only the sky.
- **Stars:** one hashed grid in the shader. Each star has its own threshold, so more appear as `star_amount` rises; each flickers at its own rate. Since 2026-12-18 they are multiplied by `star_visibility` (set by `Atmosphere`: 1 − smoothstep(0.15, 0.7, cover), × 1 − smoothstep(0, 0.4, rain); so about 70% at partly cloudy 0.35, none from mostly cloudy 0.7 or in any rain), and fade out around the moon (none within 2 moon radii of its centre, rising to full at 6, × its visibility).
- The sky is on `CanvasLayer` -10, the flare on 1, the vignette on 2, the color filter on 3 and the HUD on 10, so none of them is tinted or lit.

## Depth haze

- Mesa tiles and plants mix with the sky color *at their own screen position* (glow included), instead of being darkened. Amount per tier: `GeneratedWorld.mesa_haze` (0.06 near, 0.13 far; deliberately subtle). Play-plane objects get 0.
- The haze share ignores `CanvasModulate` (divided out) and lights (custom `light()`), so it matches the sky exactly.
- `GeneratedWorld` copies the sway and haze materials per tier. The level script passes those copies to `Wind.materials` and `Atmosphere.add_sky_users()`. The copies are made at startup, so edit the originals.
- New background layers: use a material with this include and register it with `Atmosphere.add_sky_users()`.

## Mountains (since 2026-12-18)

`MountainBackdrop` (`scripts/world/mountain_backdrop.gd`, a full-screen `ColorRect` the test level makes in `_ready` on `Background`, right after `Sky`: in front of the sky, sun and moon, behind the clouds and the world) draws the user's `assets/sky/mountains.png` (1920 × 1080, transparent sky) with `assets/shaders/mountains.gdshader`:
- **Placement:** the picture `height_share` 1 × the screen high, its top at `top_share` 4% of the screen height (a lower, darker version of the painting since 2026-12-18), tiled sideways (`repeat_enable`, `fract`); below the picture its bottom row carries on (the world covers it).
- **Parallax:** it moves with `parallax` (0.05, 0.04) of the camera's movement in screen px, summed frame by frame at each frame's zoom (`_moved`), so a zoom change never rescales the whole distance and the mountains don't jump when the view zooms (`reset_parallax()` zeroes it on each respawn or new world). It runs at `process_priority` 100, after the camera has moved, up and down at most `max_rise` 15% of the screen height. Tested: walking right about 3 s moved it about 13 px.
- **Colour:** registered with `Atmosphere.add_sky_users`, so it gets `world_tint` (time of day, darkened and greyed by weather), `sky_a`/`sky_b`/`blend`, `overcast`, the sun and `screen_size`: its painted colour × the world tint^`tint_power` 1, × `night_dim` 0.35 at full night, eased by `night_amount` (set by Atmosphere for all sky users since 2026-12-21: 1 − the sun's below-horizon fade, clouds aside, so full once the sun has set; the sky's `star_amount` it used before was only 0.4–0.6 at 21–22 h and 3–4 h, leaving the mountains bright in an already dark world), mixed `haze` 25% toward the sky behind it (`painted_sky` + `add_sun_glow`). The region grade comes from the colour filter (layer 3) over the whole background layer. Tested at noon, dusk, night and in heavy rain. (A sun and moon glow on the mountains was tried on 2026-12-18 and removed.)

## Clouds

How many there are, how much they show and how grey they are depends on the weather (`weather.md`); the numbers below are for no `Weather`, or before cover is applied. The faint foreground clouds are a second `SkyClouds` (see `weather.md`). Nav (always day: the test level stops the clock at 12:00 while in Nav and puts back the time he died at on the way out; see `nav.md`) makes two more (thick, quick, steered by `calm_direction` / `calm_force`; see `nav.md`), `fill()` (since 2026-12-14) clears a `SkyClouds` and lays its `start_clouds` across the screen at once, and `follow_flow` (off by default) brings new clouds in from the side they are flowing in from on screen, counting the camera's movement, not just upwind.

Node `Background/Clouds` (`SkyClouds`), after `Sky` on the sky's `CanvasLayer` -10: in screen space, over the sky (sun and stars included) and behind the world. Each cloud gets a `nearness` 0..1 at random that sets its size, opacity, speed and parallax together, so bigger clouds read as nearer.
- **Coming and going:** a pool of `max_clouds` 9. `start_clouds` 3–5 are already on screen (part faded in) when the level starts; then a new one every `interval` 4–11 s (skipped while all 9 are out) comes in from the upwind edge, fades in over `fade_time` 5 s, crosses and fades out as its centre passes the far edge. One off either edge is reused. Never the same painting twice in a row; flipped at random. (Until 2026-12-06: 4 at most, every 10–32 s.)
- **Look:** scale `scale_range` 0.3–0.85 (×0.9–1.1, 0.9–1.15× wider), base opacity `opacity_range` 0.1–0.26 by nearness ± `opacity_jitter` 0.05 (the paintings are opaque white), times `day_opacity` 1.7 in daylight down to `night_opacity` 0.8 at night (by the `WorldTint` brightness: smoothstep 0.64–0.92; day about 0.17–0.44, night 0.08–0.21). Centre at `height_range` 6–42% of the screen height. Nearer ones draw over farther ones.
- **Blur:** all clouds share one material with `assets/shaders/cloud_blur.gdshader`: a 13-tap blur (centre, 4 at half radius, 8 at full) over `blur` 3 screen px (`fwidth(UV)`), times the modulate.
- **Motion:** speed follows the wind: `speed_range` 24–110 px/s by nearness at wind force 1, times the wind's force (`Wind.get_force()`, at least `calm_force` 0.06), the way it blows (`calm_direction` right in still air). So nearer clouds move faster than farther ones, and all of them speed up and slow down with the wind: at the default wind (0.35) about 8–38 px/s. A small per-cloud `speed_spread` 0.9–1.1 and a ±`speed_wobble` 12% swell over 12–40 s keep them from looking locked together. (Earlier on 2026-12-06: 12–32 px/s in still air, ×0.65–1.5 per cloud, ±50%, ×(1 + 2 × wind); before that 5–16 px/s.)
- **Parallax:** they shift against the camera's movement, sideways and up/down, by `parallax_range` 3–8% by nearness, while the sky and stars stay put (camera jumps over 400 screen px are ignored). (Was 1–4%, sideways only.)
- **Tint:** the `WorldTint` colour raised to `tint_power` 2 (the sky layer isn't tinted by the `CanvasModulate`), so they are white by day, warm and darker at dusk and dim blue at night.

## Lens flare

- Strength: `Atmosphere.flare_strength` (0.1; deliberately very low key) scales flare, bokeh and rays. Fades with the sun.
- Rays and the streak are part of `sky.gdshader`, drawn before the sun's disk and behind the world. The flare overlay never draws over the disk.
- The shader samples the screen at nine points on the sun's disk; anything darker in front hides the flare in proportion. It is a brightness test, so a very bright object over the sun would not count as cover.

## Vignette

`scenes/world/camera_vignette.tscn`, a `CanvasLayer` under the camera: two painted black overlays (`assets/vignettes/`) stretched to the screen, over the world and flare but under the HUD. Strength is each `TextureRect`'s modulate alpha (`Smoky` 0.65, `Edges` 0.6).

## Color filter

`scenes/world/camera_color_filter.tscn` (shader `assets/shaders/color_filter.gdshader`), a `CanvasLayer` under the camera. Desaturates everything drawn below it: sky, world, flare and vignette, but not the HUD. `saturation` on the `Filter` node's material is 0.8, i.e. 20% desaturated (1 = original, 0 = black and white). Since 2026-12-18 it also applies the region's colour grade (`region_tint`, `region_saturation`, `region_brightness`, set by the test level; see `hud.md`, "Region colour grade"): saturation × weather × region, then the shift toward the tint, then the brightness. It is multiplied by `weather_saturation`, which `Atmosphere` lowers under cloud cover (`weather.md`).

## Film grain

`scenes/world/camera_film_grain.tscn` (shader `assets/shaders/film_grain.gdshader`), a `CanvasLayer` (layer 5) under the camera, above the color filter (layer 3) and vignette (layer 2), under the HUD (layer 10). Adds fine, flickering noise to everything below it, strongest in the midtones (like film) and lighter in deep shadow and highlights. Material parameters: `strength` 0.03 (10% of the 0.3 maximum), `grain_size` 1.6 screen px, `frame_rate` 24 new patterns/s, `color_amount` 0.15 (0 = colorless grain).

## Filter sliders

`scenes/ui/filter_panel.tscn` (`FilterPanel`, `scripts/world/filter_panel.gd`) in the test level's HUD, under the time panel. Two sliders, 0 to 100%: **Desaturation** sets the color filter's `saturation` to 1 − value (100% = black and white), **Grain** sets the grain's `strength` to value × `max_grain_strength` 0.3 (the shader's upper limit). They start from the materials' values (desaturation 20%, grain 10%). Changes last until the level is reloaded.

## Fireflies (removed from the level for now)

To bring them back: add a `Node2D` with `fireflies.gd` to the level after `GeneratedWorld`, and assign its `day_night`, `world`, `wind` and `firefly_scene` (`scenes/world/firefly.tscn`).

- 16 pooled fireflies spread over a strip around the camera (at least 2600 px wide) and recycled out of view. They stay 24–300 px above the ground, are pushed a little by the wind, and each comes out and leaves at its own moment of the night, based on the clock (so fast-forward works). They blink: fully lit (0.7–2.2 s) or fully dark (0.8–3 s), never partly transparent. Their light switches with them. They look 128 px ahead to rise over cliffs.
- Godot lights each canvas item with at most 16 lights. World tile layers use `rendering_quadrant_size = 4` so a tile block rarely exceeds that; keep this in mind before adding many more lights.

## For the HUD (2026-12-08)

- `DayNight.get_period_name()`: Dawn, Dusk and Night are the phases; the day between is Morning (before 11:00), High Noon (to 13:00), Afternoon (to 15:00), Late Afternoon (to 16:30), Evening. `get_time_text()`: the clock as "2:05 PM" (12-hour; midnight 12:00 AM, noon 12:00 PM).
- `Atmosphere.get_sky_color()`: the sky's overall color now: the current two backgrounds' average colors (each worked out once from a 16 × 16 copy), blended by the keyframe weight, greyed by overcast × `overcast_grey` × 2 and darkened like the world under clouds and rain. `get_world_tint()`: the world tint's color. The minimap uses both (`hud.md`).
