# Tech — World generation (proof of concept)

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/world.md`._

**Status (2026-12-01):** proof of concept. One finite surface world per seed. No streaming, digging, caves, biomes or saved changes yet.

**Try it:** open `scenes/levels/worldgen_test.tscn` and press F6. You play the test character (controls in `characters.md`); N makes a new world, Page Up/Down zoom. On-screen panels set the wind and the time of day. Set `start_seed` on the root node to replay a seed (0 = random).

## Pieces

| File | Role |
|---|---|
| `scripts/world/world_gen_settings.gd` | `WorldGenSettings` resource: all tuning numbers. Test values: `resources/world/worldgen_test.tres` (all defaults) |
| `scripts/world/world_generator.gd` | `WorldGenerator`: seed + settings → `WorldLayout`. Deterministic, touches no nodes |
| `scripts/world/world_layout.gd` | `WorldLayout`: surface rows, crates, mesas, bushes and trees as plain data |
| `scripts/world/generated_world.gd` | `GeneratedWorld`: builds a layout into nodes; `generate(seed)`, `generated` signal, `get_bounds()`, `get_surface_position(column)` (use for spawning), `get_pickup_spots(count, rng, skip_columns)` (random resting spots on the ground and on mesa tops that show, with their `stand_z`; skips crate columns) |
| `scripts/world/ground_tiles.gd` | `GroundTiles`: maps "left edge, top" etc. to tile ids |
| `resources/world/ground_tileset.tres` | TileSet over `assets/world/tileset_test.png` |
| `scenes/world/generated_world.tscn`, `scenes/world/crate.tscn` | World layers; crate (`StaticBody2D`, a scene rather than a tile so it can become destructible) |
| `scripts/world/wind.gd` | `Wind` node: amount, direction; drives the sway materials |
| `assets/shaders/foliage_sway.gdshader` | Rocks plants rigidly around their base; `resources/world/bush_sway.tres` and `tree_sway.tres` hold the numbers |
| `scenes/ui/wind_panel.tscn`, `scripts/world/wind_panel.gd` | Debug wind controls |
| `scripts/world/worldgen_test.gd` | Test level: spawns the player at column 4 and respawns them after a fall. `debug_fly_camera.gd` (free camera) is no longer used |

## Generation steps

Units are tiles (64 px); rows grow downward; ground collision top = `row * 64`.

1. **Surface:** left to right, pick a weighted feature (flat, step, cliff, gap), then a plateau of 4–10 columns. A flat safe zone sits at both ends. Gaps are pits with a floor, never bottomless: the rims differ by at most one row, and the floor sits `pit_depth_min`–`pit_depth_max` (1–2) rows below the lower rim, capped at `max_jump_rows` below the higher rim, so every pit can be jumped over or climbed out of either side. The surface array therefore has no `GAP` columns any more (the constant and `has_ground()` stay, for safety and future caves). `kill_y` respawning stays as a backstop.
2. **Cliff crates:** cliffs are 1–2 rows taller than `max_jump_rows`; crates at the foot make them climbable.
3. **Decorative crates** on plateaus of 6+ columns, away from edges and cliff crates.
4. **Mesas:** one-way platforms behind the ground, exactly `max_jump_rows` above the highest ground around them, with an optional second tier behind. Never over or next to a gap.
5. **Bushes, then trees:** scattered on the inner columns of plateaus and mesas, skipping crates. Random scale (bushes 0.6–0.9, trees 0.64–0.86; ranges in settings), **never mirrored**. No collision. Trees keep `tree_spacing` columns apart.

Draw order, back to front: far mesas (trees, tiles, bushes), near mesas (same), ground trees, crates, ground tiles, ground bushes. Each depth tier has its own `z_index` band (`FAR_MESA_Z` −600, `NEAR_MESA_Z` −400, `GROUND_Z` −200), and the mesa tile layers carry a `stand_z` metadata value. A character standing on a mesa takes its `stand_z`, so it draws above that mesa and behind everything nearer; on the ground (no `stand_z`) it draws at 0, in front of the world. Bushes are over the tiles; trunks are behind, sunk 28 px so the ground hides their round base.

## Wind and sway

- `Wind.amount` (0–1) and `Wind.direction` are the controls (Inspector, code, or the panel). The actual force moves smoothly toward them, through zero when the direction flips (`response`). Default: 0.35, right.
- `Wind.get_force()` is signed (-1 = gale left, 1 = gale right). Other systems (particles, smoke, cloth) should read it, or listen to `wind_changed`.
- The shader rotates the whole plant around its base, without distortion: a steady lean plus a sine rock, both growing with the wind. Still air means no movement. Each plant has a position-based phase, so gusts travel downwind.
- **Each plant's phase is computed once on the CPU** (`GeneratedWorld.sway_phase_color()`: world x × `gust_frequency` plus a small per-plant offset) and stored in the red channel of its `self_modulate`. The shader reads it, then restores the color. It used to come from `MODEL_MATRIX` in the shader. With Godot 4.4's 2D batching that didn't reliably give the plant's position, so phases jumped whenever the camera moved: trees "jittered" while the player walked.
- Sway speed rises with wind. Phase is accumulated on the CPU, so changing the wind never makes plants jump.
- Mesa plants use per-tier copies of the materials (see depth haze in `day_night.md`).
- To add a swaying thing: a `Sprite2D` offset so its base is at the node origin, a material with this shader, `self_modulate = GeneratedWorld.sway_phase_color(position, material)`, and that material in `Wind.materials`. Plants carry the meta `sway_phase_in_red`, so anything that changes their `modulate` (the hover highlight) knows to keep the red channel's product unchanged; `modulate` multiplies into the shader's `COLOR` too.
- **Bush wobble:** `scripts/world/plant_wobble.gd` (`PlantWobble`, node in the test level, `world` and `body` = the player). Every bush (`GeneratedWorld.get_bushes()`, refreshed on `generated`) is a damped spring shown as the sprite's `skew` around its base, on top of the wind sway. While the body's feet are within `touch_width` (38%) of the bush's drawn width and `touch_height` 60 px of its base, moving through pushes it along (`entry_kick` 0.016 rad/s per px/s on entering, `push` 0.025 per px/s per second inside). Spring: `stiffness` 140, `damping` 0.22 (a few wobbles), lean capped at `max_lean` 0.45 rad; a run-through peaks around 0.4 rad. Bushes at rest are skipped.
- **Interactable plants:** bushes are in the `interactable` group with meta `interact_name` = "Bush" (see `docs/tech/interaction.md`); trees aren't.

`max_jump_rows` (2) and `max_gap_columns` (3) fit the current player jump (158 px apex, about 250 px running jump; see `characters.md`). Edge art is inset, so the real opening of a gap is `columns * 64 + 58` px (up to 250 px).

## Tileset details

- All tiles are drawn 6 px higher (`texture_origin`), so characters stand in the grass and collision stays on the grid.
- Edge art is inset: left-edge dirt starts at x = 26 px, right-edge dirt ends at x = 32 px. Collision polygons match. There is no tile open on both sides, so ground is never one column wide.
- Sources: 0 main; 1 right edges (48 px wide, which skips stray pixels at the sheet's right border); 2 grass lips (18 px strips); 3 and 4 plain dirt cut for corners.
- **Inner corners** have no art of their own: `GroundTiles.place_corner()` layers a grass top (`Ground`), dirt under the wall (`CornerFill`) and a rounded grass end (`Lips`).
- Alternative tile 1 is the mesa version: one-way top, no collision below.
- Everything solid is on physics layer 1 (default).

## Limits of the current art

No undersides, ceilings or inner corners, so floating islands, overhangs, caves and dug tunnels can't be drawn yet.
