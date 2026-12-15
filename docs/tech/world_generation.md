# Tech — World generation (proof of concept)

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/world.md`._

**Status (2026-12-04):** proof of concept. An endless surface world per seed, built in segments as the player nears either end, with gentle hills on the ground and mesa tops, and crates of varied size and shade. Far segments are never unloaded yet; no digging, caves, biomes or saved changes.

**Try it:** open `scenes/levels/worldgen_test.tscn` and press F6. You play the test character (controls in `characters.md`); N makes a new world, Page Up/Down zoom. On-screen panels set the wind and the time of day. Set `start_seed` on the root node to replay a seed (default 221224; 0 = random).

## Pieces

| File | Role |
|---|---|
| `scripts/world/world_gen_settings.gd` | `WorldGenSettings` resource: all tuning numbers. Test values: `resources/world/worldgen_test.tres` (all defaults) |
| `scripts/world/world_generator.gd` | `WorldGenerator`: seed + settings → `WorldLayout`. Deterministic, touches no nodes |
| `scripts/world/world_layout.gd` | `WorldLayout`: surface rows, crates, mesas, bushes and trees as plain data |
| `scripts/world/ground_probe.gd` | `GroundProbe.below()`: the surface straight under a point (and its `stand_z`); the rule for everything dropped (coins, droppings, later loot) |
| `scripts/world/generated_world.gd` | `GeneratedWorld`: builds a layout into nodes; `generate(seed)`, `generated` signal, `get_bounds()`, `get_surface_position(column)` (use for spawning), `get_pickup_spots(count, rng, skip_columns)` (random resting spots on the ground and on mesa tops that show, with their `stand_z`; skips crate columns), `backdrop_depth_at(point)` (the `stand_z` of the nearest mesa tier with a cell at a global point, undoing the hill lift; `NO_BACKDROP` if none: where blood splashes onto the scenery). `stain_surface(collider, point)` / `backdrop_surface(point)` / `stain_span(surface)` (what a blood stain is drawn on and clipped to: a chunk of warped tiles or a crate's sprite; see `gore.md`). Each segment is in the `generated_world` group. `WarpedTiles.chunk_at(point)` / `chunk_span(chunk)` find a chunk (16 columns) and its x range |
| `scripts/world/warped_tiles.gd` | `WarpedTiles`: draws a tile layer bent by the hills (see "Hills") |
| `scripts/world/ground_tiles.gd` | `GroundTiles`: maps "left edge, top" etc. to tile ids |
| `resources/world/ground_tileset.tres` | TileSet over `assets/world/tileset_test.png` |
| `scenes/world/generated_world.tscn`, `scenes/world/crate.tscn` | World layers; crate (`StaticBody2D`, a scene rather than a tile so it can become destructible). Its shape is one-way (`one_way_collision`): characters walk through crates like bushes, jump up through them, and land and stand on top. Its `Sprite` is hoverable and lootable (see `interaction.md`) |
| `scripts/world/wind.gd` | `Wind` node: amount, direction; drives the sway materials |
| `assets/shaders/foliage_sway.gdshader` | Rocks plants rigidly around their base; `resources/world/bush_sway.tres` and `tree_sway.tres` hold the numbers |
| `scenes/ui/wind_panel.tscn`, `scripts/world/wind_panel.gd` | Debug wind controls |
| `scripts/world/worldgen_test.gd` | Test level: spawns the player at column 4 and respawns them after a fall. `debug_fly_camera.gd` (free camera) is no longer used |

## Generation steps

Units are tiles (64 px); rows grow downward; ground collision top = `row * 64`.

1. **Surface:** left to right, pick a weighted feature (flat, step, cliff, gap), then a plateau of 4–10 columns. It starts at a given row (`start_row`, 0 for the first segment) and a flat safe zone of `safe_columns` (4) sits at both ends, where segments join; mesas keep 2 more columns clear of the ends. Gaps are pits with a floor, never bottomless: the rims differ by at most one row, and the floor sits `pit_depth_min`–`pit_depth_max` (1–2) rows below the lower rim, capped at `max_jump_rows` below the higher rim, so every pit can be jumped over or climbed out of either side. The surface array therefore has no `GAP` columns any more (the constant and `has_ground()` stay, for safety and future caves). `kill_y` respawning stays as a backstop.
2. **Cliff crates:** cliffs are 1–2 rows taller than `max_jump_rows`; crates at the foot make them climbable.
3. **Decorative crates** on plateaus of 6+ columns, away from edges and cliff crates.
4. **Mesas:** one-way platforms behind the ground, exactly `max_jump_rows` above the highest ground around them, with an optional second tier behind. Never over or next to a gap. Mesas of different tiers whose tops are at the same row keep at least `mesa_level_gap` (3) empty columns between them, so they never read as one continuous shelf (a second tier can reach past its base mesa over higher ground, where a later front mesa could otherwise land level with it).
5. **Hills** (`_build_hills`, its own random sequence from the seed, so the rest of a world is the same without it): see "Hills" below.
6. **Bushes, then trees:** scattered on the inner columns of plateaus and mesas, skipping crates. Random scale (bushes 0.6–0.9, trees 0.64–0.86; ranges in settings), **never mirrored**. No collision. Trees keep `tree_spacing` columns apart.

## Endless world (segments)

The world is segments side by side, each a `GeneratedWorld` of `settings.width` (240) columns (15360 px) at x = index × width; segment 0 is the level's own `GeneratedWorld` node, the others are instances of `generated_world.tscn` added beside it (`worldgen_test.gd`).

- **Joining:** a segment added on the right is generated starting at the row its left neighbor ends on; one on the left is generated starting at the row its right neighbor starts on, then mirrored (`WorldLayout.mirrored()`: surface, crates, mesas, plants and lifts flipped left to right), so it ends there. Both ends are flat safe zones, and hills fade to 0 at a segment's ends, so the ground runs straight across a join: no edge art, no step. Seeds: segment 0 uses the world seed, segment i `hash(Vector2i(seed, i))`.
- **Streaming (load and unload, since 2026-12-14):** each physics tick while nothing is building or unloading (`_building`), `_stream(player x)` does one thing:
  - unloads a loaded segment (never segment 0) whose span is farther than `stream_unload_distance` (16000 px) from the player; or
  - builds segment `here`, `here + 1` or `here − 1` (`here` = the player's segment) if it isn't loaded and he is within `stream_load_distance` (6000 px) of it.

  The gap between the two distances stops a segment loading and unloading over and over at a boundary. Usually two or three segments are loaded, plus segment 0 (the spawn point, and the materials the others share).
  - **Building:** over several frames (`GeneratedWorld.build_over_frames`: ground tiles, mesas, each layer's bent drawing, the ground's collision in four column ranges, each mesa tier's collision, crates, plants; each step ≤ ~16 ms). It then gets its coins one frame and its bandits one group a frame after that (`NpcSpawner.populate(..., spread)`). Bandits spawned far from the player start paused.
  - **Layouts are kept:** `_layouts` (index → `WorldLayout`) keeps every layout made. `_layout_for(index)` returns the kept one, or generates a new one joined to its neighbour toward segment 0 (making that one first if need be). A revisited segment is therefore rebuilt identically, and the minimap gets a segment's layout only the first time.
  - **Unloading** (`_unload_segment`):
    - The segment leaves `_segments` and is hidden and paused at once, and the camera bounds shrink.
    - `PlantWobble.remove_world` drops its bushes.
    - `PickupManager.take_between(left, right)` lifts every pickup lying in its span and returns the lasting ones (no `lifetime`: coins, not hearts) into `_saved_pickups[index]`.
    - `NpcSpawner.unload(index)` hides its NPCs, alive or dead, and frees `unload_per_frame` (3) a frame.
    - Its children (tile layers, holders, bodies) are then freed one a frame, each 0.2–2.6 ms. The whole unload in one frame measured about 30 ms; spread out, it added no slow frames in testing.
  - **Loading again** (`_on_segment_added`):
    - A segment with `_saved_pickups` gets those pickups back instead of a new coin scatter.
    - Its looted bushes and crates get their loot back (`_restore_loot`; loot is kept by position, see `hud.md`).
    - Its bandit camps come back as `NpcSpawner` remembered them (see `characters.md`).
  - N (new world) frees all but segment 0, clears the kept layouts and pickups, and rebuilds segment 0.
  - Tested with a carry out to segment 6 and back:
    - Nodes stayed about 5,600 and static memory about 142 MB. Before, segments were never freed: 32k nodes and 347 MB at 22 segments.
    - Collected coins stayed gone and a dropped coin stayed (67 of 67); a heart lying there was dropped.
    - A looted crate came back as a new node, still "(Empty)", with the same inventory.
    - An emptied camp stayed empty until the 90 s rule refilled it.
    - A camp with 1 of 3 killed came back as 2, at home and at full health.
- **Shared materials:** later segments use segment 0's per-tier hazed materials (`share_materials_from`), so the wind and the sky reach them all.
- **Per segment:** `PlantWobble.add_world()` adds its bushes; the camera limits and the player's `kill_y` cover the loaded segments (`_update_bounds`, on each load and unload).
- **Far things sleep:** every 20 ticks, NPCs (`NpcSpawner.wake_near`) more than `awake_distance` (5000 px) from the player are paused (`PROCESS_MODE_DISABLED`), and pickups that far are hidden and not animated (`PickupManager.wake_near`), so far segments cost almost nothing per frame.
- **Positions:** `get_surface_position()`, `get_pickup_spots()` and `get_bounds()` return global positions (they add the segment's position).
- **Spawn:** the player starts (and respawns) on the column nearest the middle of segment 0 that has ground and no crate.
- **Crate wall checks** use the ground's solid polygons indexed by column (`_solid_by_column`), not every shape.

## Hills

The ground's top rolls in gentle hills instead of lying flat, without changing any jump.

- **Data:** `WorldLayout.ground_lift` holds how far (px, + = up) the ground is lifted at each column corner (`width + 1` values; corner c = the left side of column c), and `mesa_lift[tier]` the same for mesa tops. `WorldLayout.lift_at(column, tier)` is linear between corners. A whole column moves together, so walls stay straight and cliffs keep their height.
- **Shape:** random control heights every `hill_period` (2.6) columns, smoothstepped between, scaled to `hill_height` (18 px) up and `hill_dip` (6 px) down. It fades to 0 within `hill_taper` (1.5) columns of every edge corner (where the surface height changes: cliffs, steps, pit rims) and at the world's ends, so every jump, pit and crate step the generator guarantees is unchanged. Crate columns are level (both corners get their average). Mesa tops only sag (up to `mesa_sag`, 10 px, fading out at their ends), so they stay in reach. All in `WorldGenSettings`, group Hills.
- **Drawing:** the tile layers (`Ground`, `CornerFill`, `Lips`, `MesasNear`, `MesasFar`) are filled as before but only hold the data: `GeneratedWorld` hides them and turns their collision off. A `WarpedTiles` sibling of each (`GroundWarped`, ...) takes its z_index and material and draws its tiles with `draw_primitive`, every vertex moved up by the lift at its x, using the tileset's runtime (padded) atlas and each tile's `texture_origin`. Tiles are split at column lines so the bend is exactly linear per column, like the collision. Drawn in chunks of 16 columns, so chunks off screen are culled.
- **Collision:** `GroundBody`, `MesasNearBody` and `MesasFarBody` (`StaticBody2D`s, layer 1; the mesa ones carry `stand_z`) get one `ConvexPolygonShape2D` per collision polygon of every exposed tile, bent the same way. Exposed: a 4-neighbor is empty or doesn't fill its cell (inset wall edges leave part of the cell beside or below them open; skipping those left a 26 px slot at the foot of steps that wedged characters); one-way polygons stay one-way, with the tile's one-way margin (1 px; shape owners default to 0, which let everything fall through mesa tops). Characters walk the slopes with the normal floor snapping (slopes stay well under 45°).
- **Placement:** `get_surface_position()`, `get_pickup_spots()`, plants (bushes, trees) and crates add the lift at their x, so everything stands on the hills. `get_bounds()` raises its bottom by `hill_height`, so the camera never shows below a lifted column.

## Crates

Built per column, bottom first, on the (level) ground. Each crate gets a random size (`crate_scale` 0.88–1.1, scaling the sprite and a copy of its collision box around its base; the next crate in a stack sits on top of it) and lightness (`crate_lightness` 0.78–1.06, the sprite's `self_modulate`; hover highlighting uses `modulate`, so the two don't clash). Seeded from the world seed. Sizes keep cliff crate steps within a jump (a two-crate stack loses at most 15 px). **Flush against walls:** a crate whose top is within `crate_wall_snap` (44 px) of a ground wall beside it is pushed against the wall (`_wall_snap`/`_wall_gap`: a horizontal segment 3 px above its top tested against the ground body's solid collision polygons, not a physics query, so it works while the world is being built). Wall edge art is inset about 32 px, so a crate centered in its column left a 25–38 px gap, narrower than a character (capsule 32 px), who then wedged on the crate's corner against the wall.

Draw order, back to front: far mesas (trees, tiles, bushes), near mesas (same), ground trees, crates, ground tiles, ground bushes. Each depth tier has its own `z_index` band (`FAR_MESA_Z` −600, `NEAR_MESA_Z` −400, `GROUND_Z` −200), and the mesa tile layers carry a `stand_z` metadata value. A character standing on a mesa takes its `stand_z`, so it draws above that mesa and behind everything nearer; on the ground (no `stand_z`) it draws at 0, in front of the world. Bushes are over the tiles; trunks are behind, sunk 28 px so the ground hides their round base.

## Wind and sway

- `Wind.amount` (0–1) and `Wind.direction` are the controls (Inspector, code, or the panel). The actual force moves smoothly toward them, through zero when the direction flips (`response`). Default: 0.35, right.
- `Wind.get_force()` is signed (-1 = gale left, 1 = gale right). Other systems (particles, smoke, cloth) should read it, or listen to `wind_changed`.
- The shader rotates the whole plant around its base, without distortion: a steady lean plus a sine rock, both growing with the wind. Still air means no movement. Each plant has a position-based phase, so gusts travel downwind.
- **Each plant's phase is computed once on the CPU** (`GeneratedWorld.sway_phase_color()`: world x × `gust_frequency` plus a small per-plant offset) and stored in the red channel of its `self_modulate`. The shader reads it, then restores the color. It used to come from `MODEL_MATRIX` in the shader. With Godot 4.4's 2D batching that didn't reliably give the plant's position, so phases jumped whenever the camera moved: trees "jittered" while the player walked.
- Sway speed rises with wind. Phase is accumulated on the CPU, so changing the wind never makes plants jump.
- Mesa plants use per-tier copies of the materials (see depth haze in `day_night.md`).
- To add a swaying thing: a `Sprite2D` offset so its base is at the node origin, a material with this shader, `self_modulate = GeneratedWorld.sway_phase_color(position, material)`, and that material in `Wind.materials`. Plants carry the meta `sway_phase_in_red`, so anything that changes their `modulate` (the hover highlight) knows to keep the red channel's product unchanged; `modulate` multiplies into the shader's `COLOR` too.
- **Bush wobble:** `scripts/world/plant_wobble.gd` (`PlantWobble`, node in the test level, `world` and `body` = the player; more segments via `add_world`, dropped again by `remove_world` when one unloads). Every bush (`GeneratedWorld.get_bushes()` of each world, refreshed on `generated`) is a damped spring shown as the sprite's `skew` around its base, on top of the wind sway. Pushers: the player and the awake NPCs (group `npcs`) within `active_distance` (2400 px) of him; bushes farther than that from the player (and at rest) are skipped. While a pusher's feet are within `touch_width` (38%) of the bush's drawn width and `touch_height` 60 px of its base, moving through pushes it along (`entry_kick` 0.016 rad/s per px/s on entering, `push` 0.025 per px/s per second inside). Spring: `stiffness` 140, `damping` 0.22 (a few wobbles), lean capped at `max_lean` 0.45 rad; a run-through peaks around 0.4 rad. Bushes at rest are skipped. **Sword:** on the player's `PlayerCombat.blade_swept`, bushes within 400 px whose box (80% of the sprite's width, 90% of its height above the base) holds the grip, the blade's middle, the tip or the tip's half-way point get the tip's sideways speed × `blade_push` (0.0035) added to their lean speed, at most `blade_max_kick` 3 rad/s a tick.
- **Interactable plants:** bushes are in the `interactable` group with meta `interact_name` = "Bush" (see `docs/tech/interaction.md`); trees aren't.

`max_jump_rows` (2) and `max_gap_columns` (3) fit the current player jump (158 px apex, about 250 px running jump; see `characters.md`). Edge art is inset, so the real opening of a gap is `columns * 64 + 58` px (up to 250 px).

## Tileset details

- All tiles are drawn 6 px higher (`texture_origin`), so characters stand in the grass and collision stays on the grid.
- Edge art is inset: left-edge dirt starts at x = 26 px, right-edge dirt ends at x = 32 px. Collision polygons match. There is no tile open on both sides, so ground is never one column wide.
- Sources: 0 main; 1 right edges (48 px wide, which skips stray pixels at the sheet's right border); 2 grass lips (18 px strips); 3 and 4 plain dirt cut for corners.
- **Inner corners** have no art of their own: `GroundTiles.place_corner()` layers a grass top (`Ground`), dirt under the wall (`CornerFill`) and a rounded grass end (`Lips`).
- Alternative tile 1 is the mesa version: one-way top, no collision below.
- The layers' own rendering and collision are switched off; see "Hills" for what draws them and collides.
- Everything solid is on physics layer 1 (default).

## Limits of the current art

No undersides, ceilings or inner corners, so floating islands, overhangs, caves and dug tunnels can't be drawn yet.
