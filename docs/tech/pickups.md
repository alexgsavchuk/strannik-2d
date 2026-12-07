# Tech — Pickups (gold coins)

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/progression.md` §2._

**Status (2026-12-02):** gold coins lie scattered over the test level and are collected by walking into them. No enemy drops, gems or loot tables yet.

**Try it:** run `scenes/levels/worldgen_test.tscn` (F6) and walk into a coin. The HUD's top line counts gold. N makes a new world with new coins.

## Pieces

| File | Role |
|---|---|
| `scripts/pickups/pickup_definition.gd` | `PickupDefinition` resource: id (`&"gold"`), amount, popup text and color, spin frames, glow, shimmer, sparks, collect burst, bounce |
| `resources/pickups/gold_coin.tres` | The gold coin |
| `resources/pickups/silver_coin.tres`, `assets/pickups/silver_coin_spin_0..7.png` | The silver coin (2026-12-07; worth 1, gold 5): the gold coin's frames recoloured to a cool silver (luminance^0.85 × 1.12, tinted (0.95, 0.97, 1.02)), `scale` 0.8, a cooler glow and light, its sound pitched 1.12–1.2; id `silver` |
| `assets/pickups/` | `coin_spin_0` … `coin_spin_7` (32×32, one spin, played in order), `spark_large.png`, `spark_small.png` (the twinkles on a coin) |
| `assets/effects/` | `bullet_impact.png` (the collect flash), `particle_spark_small.png` (the collect sparks) |
| `scripts/pickups/pickup.gd` | `Pickup` (`Node2D`): one pickup in the world. Builds its own children; driven by the manager's `tick()` |
| `scripts/pickups/pickup_manager.gd` | `PickupManager`: pools pickups, sparks and popups; collection; `collected(definition, amount)` signal. Node `Pickups` in the test level |

## A pickup

- The node sits at the resting point (`rest_height` 14 px above the surface). A child `body` holds everything that hops.
- **Spin:** an `AnimatedSprite2D` with the definition's frames at 10 fps; random start frame and speed (0.8–1.2×), so coins don't spin in sync. One `SpriteFrames` per definition, shared.
- **Glow:** a soft radial `GradientTexture2D` behind the coin, `glow_color` (gold, alpha 0.5), radius 26 px, pulsing by 35% at 2.2 rad/s with a random phase. Normal blending: additive washed out to white against the bright sky.
- **Light:** each coin carries a `PointLight2D` (`light_color` gold, `light_energy` 0.7, `light_radius` 80 px, soft gaussian falloff from `Pickup.gaussian_texture()`), pulsing with the glow. It lights the coin and its surroundings, which shows most at night when the world tint is dark. Off while the coin is pooled. Godot culls lights outside the view.
- **Shimmer:** at random intervals (1.5–6 s), a white diagonal band sweeps across the coin in 0.35 s. The band is a child of the sprite, clipped to its shape (`clip_children`), and clipping is switched on only while it sweeps, since it costs an extra pass.
- **Sparks:** at random intervals (1–4.5 s), one of the spark textures twinkles at a random point on the coin: grows and shrinks over 0.45 s, turning a little, at 0.35–0.7 scale.
- **Hops:** at random intervals (1.2–5 s), it hops at 110–260 px/s (gravity 1100 px/s²), rebounds once with 35% of the landing speed, and squashes briefly on landing.
- **Ground check:** whenever a pickup comes to rest (spawned, or landed from a hop or fall), `PickupManager` casts a ray down from its center (`GroundProbe.below`, the shared rule for everything dropped, also used by `Droppings`) on `ground_mask` (layer 1; one-way mesa tops count, the collector is excluded). If the ground is more than `ground_tolerance` (3 px) below its rest point (it was placed or hopped past an edge), `Pickup.drop_to()` moves the rest point down without moving the drawn coin, so it falls there with its hop gravity and rebound. It then draws at the new surface's `stand_z` + `surface_z_offset` (5). The first check waits `ground_check_delay` (0.2 s) after spawning, so a world built the same frame has its collision; with no hit (searching `max_drop` 4000 px) it stays put.

## Collecting

- `PickupManager` checks every physics tick whether a pickup's drawn center (including its hop) is inside the collector's box: `collect_offset` (0, −75) from the player's feet, half size `collect_extents` (34, 92), about the player's body.
- On collecting: the pickup goes back to the pool. A soft gold gaussian glow (`collect_glow_color`, alpha 0.75, radius 70 px) blooms and fades over `collect_glow_time` 0.3 s, with a pooled `PointLight2D` flash (`collect_light_energy` 1.4, radius 170 px) over the same time. A quick flash (`collect_flash`, the bullet impact, at 0.7 scale) starts at a random angle, spins at 4–9 rad/s either way, pops open and fades in 0.2 s. `collect_sparks` 6 little light sparks (`collect_spark`) fly out, mostly upward (50–140 px/s), arc and fall (`collect_spark_gravity` 650 px/s²), stretched a little along their flight, and fade over 0.35–0.6 s. `collected(definition, amount)` is emitted. A definition can also show a popup that rises and fades (`popup_text`, e.g. "+%d gold"); the gold coin has none (empty `popup_text`).
- Sparks and popups (if any) draw `effect_z_above` (200) above the pickup's z, so above the player.
- Everything is pooled: pickups, sparks, glows and flashes (`Sprite2D`), light flashes (`PointLight2D`) and popups (`Label`) are reused, never freed.

## Scattering (test level)

- `worldgen_test.gd` scatters coins on each world segment as it is added, seeded by that segment's seed: one cluster per `columns_per_coin_cluster` (7) columns, each 1 to `max_coin_cluster` (3) coins 30 px apart.
- Spots come from `GeneratedWorld.get_pickup_spots()`: the ground and the mesa tops that show above the ground in front, never on crate columns, one per column, and not within 2 columns of the spawn (segment 0).
- **Pool:** released pickups go on a free list that `spawn()` takes from (no search). **Far pickups:** `wake_near(x)` (every 20 ticks) hides pickups more than `awake_distance` (5000 px) from the player, and hidden ones aren't animated (their light goes off with them).
- A coin draws at its surface's `stand_z` + 5: just behind a character standing on the same surface, and hidden by nearer terrain like a character would be.
- The gold total lives in `worldgen_test.gd` (`_gold`) for now and is shown on the HUD's first line.

## Not built yet

Enemy drops (thrown out and landing), gems, a magnet or pickup range stat, where gold is spent. (Sounds: see `audio.md`. Item loot tables: `items.md`.)

## Coins from dead enemies

When an NPC dies, `NpcSpawner.npc_died` reaches `worldgen_test.gd` (`_on_npc_died`): with its definition's `coin_drop_chance` (bandits 0.5) it drops `coin_drop_count` (1–3) coins from its hips. Each is spawned and `Pickup.pop(speed, drift)`: thrown up at 380–520 px/s and sideways up to ±110 px/s (spread across the coins, so they burst out to both sides). It grows in from 20% size over 0.22 s, overshooting a little; while in the air it drifts sideways; each landing bounces it livelier than a normal hop (rebound at least 50%, so once or twice) and halves the drift.

**Walls:** coins never fly into a wall. Before spawning them, `_wall_distance` casts horizontal rays each way from the body's feet at 10, 45, 90 and 140 px up (a coin's flight height), up to `coin_wall_reach` 240 px, skipping one-way shapes (crates, mesa tops: the ray continues past them) and surfaces at another depth. The nearest wall each side, less `coin_room` 16 px, gives the x range the coins stay in: they spawn within it and `pop(speed, drift, limits)` keeps their drift within it, bouncing back off a limit at 35% of their sideways speed. With a wall closer than `coin_wall_clear` 150 px on one side only, every coin flies the other way. (A check with bandits killed against 16 step walls: 6 of 80 coins ended inside a wall before, none after.) `collectable` is false until it first touches the ground, and `PickupManager` doesn't collect it before then.

## Silver (2026-12-07)

The test level's `silver_share` (70%) of coins, scattered or dropped by dead NPCs, are silver (`_pick_coin()`; `silver_coin` defaults to `silver_coin.tres`). A coin's `amount` is its worth in gold: silver 1, gold 5 (`gold_coin.tres` `amount` 5, was 1). Both add to the one gold count (`_on_pickup_collected`); there is no separate silver count (a trial silver counter in the backpack band was removed the same day).
