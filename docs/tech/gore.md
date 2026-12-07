# Gore (blood)

How blood works today. Design intent: `docs/design/combat.md` §7 (Gore).

Built: blood drops, splats and stains on the landscape from melee hits, a red battle haze, and blood on the bodies of enemies and the player. Also decapitation (below). Not built yet: gibs, other dismemberment, blood on the ground under corpses, a gore toggle.

## Files

| File | What |
|---|---|
| `scripts/gore/blood_effects.gd` | `BloodEffects` (node `Blood` in the test level): drops, splats, soaks (pooled) |
| `scripts/gore/battle_haze.gd` | `BattleHaze` (node `BattleHaze`): red haze over places with a lot of fighting |
| `scripts/gore/blood_stains.gd` | `BloodStains` (node `PlayerBlood`): blood building up on the player and fading out of combat |
| `assets/shaders/blood_decal.gdshader` | Stains: multiplies the surface under them, feathered edges |
| `assets/shaders/hit_flash.gdshader` | The rig's shader: reddening and blood blotches (and the white hit flash) |
| `assets/effects/blood/` | `drop_1..4` (32 px), `splat_1..5` (400 px), `soak_1..5` (72 px; `soak_5` is 59×33), `blood_overlay.png` (256 px, tiles) |
| `assets/effects/haze_red.png` | The haze (581×404) |

The blood sprites are painted light red; everything draws them multiplied by a darker colour. They came from the user's `Documents/Strannik` art folder (2026-12-05; renamed: `blood_N` → `drop_N`, `blood_splat_N` → `splat_N`, `blood_soak_1/3/4` → `soak_1/3/4`, `blook_soak_2` → `soak_2`, `blood_soak` → `soak_5`, `blood_overlay_test` → `blood_overlay`).

## When a blow lands

`worldgen_test.gd` `_on_hit_landed` calls, for every hit on a body:
- `BloodEffects.bleed(point, direction, strength, draw_z, depth)`: `draw_z` is the target's z plus its rig's, `depth` its `z_index` (the `stand_z` of the surface it stands on);
- `BattleHaze.add_blow(point, strength)`;
- `BloodStains.add_blow(strength)` (the player's blood) for his blows on enemies; for an enemy's blow on him `BloodStains.add_hurt(strength)` instead (and `ScreenBlood.flash`, see `combat.md`).

The enemy's own blood comes from its health (`NpcController.take_hit`, below). A swing while in combat (`MusicDirector.is_in_combat()`) calls `BloodStains.keep()`. A new world (`_start_world`) clears the blood and the haze.

## Drops, splats, soaks (`BloodEffects`)

- **Drops:** per blow, up to `drops` 6–24 by strength (a random count from 60% of that up to it), at most `max_drops` 120 alive. `drop_toward_share` 70% fly back toward the attacker, the rest on along the blow, each spread ±0.75 rad, at `drop_speed` 100–330 px/s × 0.5–1 by strength, plus `drop_lift` 200–440 px/s up (a short, high arc; since 2026-12-06, was 160–560 and 60–260); gravity 1500 px/s², light drag. Scale 0.35–1.2, mostly larger (a random 0..1 raised to `drop_size_bias` 0.75; was 0.16–0.95 favouring small), opacity 0.45–1, stretched along its motion by 1 + speed × 0.0016, turned to face it. Drawn at `draw_z` + `z_front` 176 (in front of the body). Each physics tick a ray from its last position to the next looks for terrain (`GroundProbe.GROUND_MASK`) at the body's depth: surfaces with another `stand_z` are skipped, one-way surfaces count only when falling onto their top. A drop that hits something is gone, maybe leaving a soak; one that never lands thins out and goes after `drop_life` 2.5 s.
- **Backdrop splashes** (blood on the scenery behind): `backdrop_chance` 30% of drops, `backdrop_time` 0.03–0.18 s after flying out, check whether they are in front of a mesa deeper than the body (`GeneratedWorld.backdrop_depth_at`, over every node in the `generated_world` group). The mesa's cells must cover the whole splash plus `backdrop_margin` (8, 6) px, and the splash must sit within one chunk of the mesa's tiles. If so, the drop is gone and splashes onto the mesa's face: a random `splat_N` at scale 0.05–0.15 (favouring small), turned at random, flipped, a clipped child of that chunk (`GeneratedWorld.backdrop_surface`). At most `backdrop_per_blow` 3 per blow. It is a stain like a soak (below).
- **Splat:** one per blow at the hit point, one z above the drops: a random `splat_N`, random turn and flip (both ways), scale 0.22–0.4 by strength (±15%). Since 2026-12-07 a blow sometimes throws more: a second with `splat_extra_chance` 45%, a third with 45% of that again (about 20%); each `splat_extra_scale` 55–85% the size, 35–100% of `splat_extra_offset` 26 px from the hit, within ±1.1 rad of the blow's direction. It shows at `splat_alpha` 0.65 and grows to 1.35× while fading out over 0.14–0.24 s, turning at up to `splat_spin` 1.2 rad/s either way.
- **Soaks** (stains on the landscape), left by landing drops. Soaks and backdrop splashes share one pool and `blood_decal.gdshader` (`render_mode blend_mul, unshaded`, one shared material). It multiplies what is already drawn by the stain's colour, by the texture's alpha only, so the ground's texture, grass and light show through.
  - **Clipped to the surface** (since 2026-12-06): a stain is a child of what it lies on, which has `clip_children` = `CLIP_CHILDREN_AND_DRAW` (set when it gets its first stain), so it shows only over that surface's own pixels: never over the sky past a ledge, a crate's top or a mesa's edge. `GeneratedWorld.stain_surface(collider, point)` gives it from the ray's collider: the ground body → the chunk of the `Ground` tiles there (`WarpedTiles.chunk_at`; the grass lips and corner fills draw over it), a mesa body → its tier's chunk, a crate → its `Sprite`. A stain is kept within its chunk's columns (`stain_span`), so a chunk edge never cuts it. Chunks are freed when a segment is rebuilt or dropped, taking their stains with them; the pool forgets freed ones (`_prune_stains`). The shape is blurred over about 1.6 screen px (5 taps, `fwidth(UV)`), so edges are feathered. It is unshaded so the world tint isn't applied twice: the ground under it is already tinted, and a tinted multiply would darken the whole sprite rectangle at night. Soak and splat textures have mipmaps and stains draw with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (small splashes stay smooth).
  - **When:** chance `soak_chance` 0.3 per landing drop, at most `soaks_per_blow` 2 per blow. None where `soak_crowd` 2 already lie within 34 px, and none on ceilings.
  - **On the ground** (normal pointing up): the sprite hangs from its top middle, the top `soak_lift` 2 px above the surface line, so it drips down the ground's face. Scale 0.28–1.05, favouring smaller ones (`soak_size_bias` 1.4), 0.85–1.25× wider, turned ±0.06 rad. Two short rays at ±⅓ of its width check there is ground under both sides: with one side over a ledge it moves in, with both it is dropped.
  - **On a wall** (since 2026-12-06): no soak (its flat top reads as a platform's top, so soaks lie on tops only) but a small round splatter: a random `splat_N` at `wall_splash_scale` 0.05–0.14 (favouring small), turned at random, its centre a quarter of its width inside the wall's face, clipped to the wall's chunk like a soak. It counts toward `soaks_per_blow`.
  - **Draw order:** with its surface, just over it (a child draws after its parent), so under the characters and, on the ground, under the grass lips.
  - **Colour:** opacity (how strongly it multiplies) 0.35–0.95; multiplies by `soak_color` (0.74, 0.22, 0.2) when fresh, drying to `dry_color` (0.58, 0.3, 0.27) over `dry_time` 40 s.
  - **Lifetime:** each lasts `soak_life` 120 s, fading over the last `soak_fade` 25 s. At `max_soaks` 220 the oldest is reused. Only drying or fading soaks are updated each frame.
- **Colour:** `color` (0.62, 0.15, 0.15) multiplies the light-red drops and splats.

## Battle haze (`BattleHaze`)

- **Heat:** a list of clouds, each with a centre and heat. A blow adds `heat_per_blow` 0.6 × (1 + strength) to the nearest cloud within `merge_distance` 520 px, or starts a new cloud there. It pulls the centre toward the blow by half its share of the new heat. Heat is capped at `max_heat` 16.
- **Opacity:** `max_alpha` 0.14 × smoothstep(`heat_threshold` 3, `heat_full` 12, heat), so the haze shows after about 3–5 blows in one place and is full after about 10–15. The opacity follows at 0.5 × max_alpha per s.
- **Lingering:** heat holds for `linger` 45 s after the cloud's last blow, then cools at `cool_rate` 0.35 per s. A cloud at zero heat and opacity is freed.
- **Look:** each cloud is two sprites (the second flipped, at 60% opacity), scale 1.3–1.8, hanging `height` 50 px above the blows. They sway slowly (±60 px sideways, ±14 px up and down, ~0.07 rad/s) and tilt ±0.05 rad.
- **Draw order:** z 300, over the characters at ground depth. It is tinted by the world tint like everything else, so it is darker at night.

## Blood on bodies (`hit_flash.gdshader`, `HumanoidRig.set_blood`)

- **Shader:** the rig's painter draws body, gear and held items through `hit_flash.gdshader`.
  - `blood_tint` (0..1) multiplies the colour toward `tint_color` (1, 0.5, 0.46), making it redder.
  - `blood_amount` (0..1) mixes in blotches, at most `blood_opacity` 0.95. A blotch colorizes rather than paints over: it is `blood_color` (0.92, 0.12, 0.1) × the part's own brightness, darkened by up to `blood_darken` 0.3 by the overlay's alpha at another scale, so the painted light and shade show through in red.
  - The blotches come from `blood_overlay.png`, which tiles, in three layers: the second turned and 1.37× smaller, the third turned the other way and 0.83×. Layer *k* comes in as `blood_amount` × 3 goes from *k* to *k* + 1, so more blood means more layers.
  - The overlay is placed in each part's own pixels (`VERTEX` × `blood_scale` 0.9 / 256 + a random `blood_seed` per rig), so it sticks to the limb as it moves.
  - The white flash is mixed in last, over the blood.
- **Swing trail:** the painter also draws the swing trail, which must not bleed. Only what is drawn at about full opacity gets blood (vertex alpha ÷ `fade` ≥ 0.9; the trail is 0.34 alpha). `HumanoidRig` sets `fade` to its own and its parents' modulate alpha while it has any blood, so a fading corpse keeps its blood. The depth cross-fade's ghost (`DepthFade`, `characters.md`) carries a copy of the material with its own `fade`, so blood stays on through a change of plane.
- **`HumanoidRig.set_blood(tint, amount)`** sets both, and `get_blood_amount()` reads the amount back. The overlay texture and seed are set in `_ready`.
- **Enemies:** `NpcController._update_blood()` runs on each hit and on `kill_with`. With `lost` = (health lost ÷ max health) ^ `NpcDefinition.blood_curve` 0.7, it sets tint `lost` × `blood_tint` 0.4 and amount `lost` × `blood_amount` 1. A first bandit hit (5% of its health) shows a few blotches; a dead bandit is fully bloody. The ragdoll is the same rig, so the blood stays on the corpse.
- **Player (`BloodStains`):**
  - **Build-up:** each blow he lands adds `per_blow` 0.03 × (1 + strength), up to `max_amount` 0.85, which is about 15–25 blows. `max_tint` is 0, so no reddening, only blotches.
  - **Hurt (since 2026-12-07):** each blow he takes adds `per_hurt` 0.07 × (1 + strength) to a separate hurt amount (up to 1, about 7–14 blows): the blotches show his own and the hurt amounts together (up to 1), and he reddens by `hurt_max_tint` 0.4 × the hurt amount, like a hurt enemy. It fades like the rest (to nothing over `fade_time` from full), until the player has health to drive it.
  - **Fading:** after `fade_delay` 25 s with no blow (or swing while in combat), it fades at `max_amount` ÷ `fade_time` 150 s per s.
  - **Props:** the sword and shield are drawn by the same painter, so they get blotches too.

## Decapitation

- **When:** a killing melee blow on an NPC (`NpcController._die`, physics ragdoll path) cuts the head off with `NpcDefinition.decapitation_chance` (bandits 25%; default 0).
- **Head:** `PhysicsRagdoll.sever(&"Head")` frees the head part from the torso, and `launch(&"Head", velocity, spin)` throws it: `head_lift` 420–640 px/s up, `head_push` 90–280 px/s along the blow (or away from the way the body faces), spin up to ±`head_spin` 9 rad/s. `make_loose(&"Head", ...)` gives it its own feel (all on `NpcDefinition`): `head_gravity_scale` 1.5 × gravity (heavier), `head_bounce` 0.45 (bounces only off impacts over 120 px/s, `LOOSE_BOUNCE_MIN_SPEED`, so it doesn't jitter at rest; for a loose part the contact solver lifts the bounce to its target instead of only capping it), and on the ground `head_ground_slide_damp` 6 and `head_ground_spin_damp` 14 /s, rising to 30 and 40 /s below `head_stop_speed` 70 px/s (rolling resistance: a round part would otherwise roll down the gentlest slope). Tested over ten kills: 2–4 bounces (the first about 60 px high), at rest 0.6–1.9 s after the cut (until 2026-12-06's tuning it could roll for 6 s). The painter keeps drawing it with the body. **Impacts:** a loose part has its own impact check (`PhysicsRagdoll`, `LOOSE_IMPACT_*`): from 140 px/s into the ground (bodies: 280), its own 0.12 s cooldown, not held back by the body's `impact_gap`, strength 0.35–1 (not scaled down by its small mass). Each goes out as the rig's `impacted`, so the head's bounces kick up dust and play `ground_impact.wav` like a body's (on screen).
- **Wound:** `HumanoidRig.show_decapitation(color)` adds `Stump` sprites, marked as painter overlays (`RigPainter.OVERLAY_META`, see `characters.md` "Draw order"): clipped to the body's outline like the blood texture (since 2026-12-06; they used to spill past the neck), drawn with the same blood shader, under any part in front of them, colour (0.5, 0.06, 0.06) or that darkened 30%, each turned, flipped and stretched at random:
  - Torso: 3 wide, faint splats (`splat_N`, 80–115 px, opacity 0.3–0.5, z 123) 10–26 px down from the neck, up to ±14 px sideways; 4 mid splats (50–75 px, 0.55–0.85, z 124) around the neck; 2 soaks (`soak_1/2/3/5`, 28–34 px at 0.95 and 20–26 px dark at 0.7) with their flat top edge on the cut, dripping down the chest (z 125–126); 2 small dark opaque splats (34–48 px) on the cut (z 126).
  - Head: 2 splats (30–42 px, 0.35–0.55) at its base, a soak (20–26 px) dripping onto the head from the cut, and a small dark splat (24–32 px), kept near the cut so the face still shows.
  - A splat's solid middle is only about a third of its width (the rest is spray), hence the sizes.
- **Spurts:** `decapitated(npc)` (after `died`, relayed by `NpcSpawner.npc_decapitated`) makes the test level call `BloodEffects.bleed` from the neck (`NpcController.get_neck()`: the torso bone's end and direction) `decapitation_spurts` 6 times, `decapitation_spurt_gap` 0.12 s apart, strength 1 down to 0.25, aimed so most drops spray out along the neck.
