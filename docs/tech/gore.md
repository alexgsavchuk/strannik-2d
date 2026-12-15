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
| `scripts/effects/death_ghosts.gd` | `DeathGhosts` (made by the test level): a killed enemy's ghost rising into the sky (pooled) |
| `scripts/effects/ghost_body.gd` | `GhostBody`: a see-through, posable copy of a rig (snapshot, bone-tree mirror, pose, wisp), shared by the death ghosts and Nav (`nav.md`) |
| `assets/shaders/ghost.gdshader` | The ghost's look, on a `CanvasGroup` of its body sprites |

The blood sprites are painted light red; everything draws them multiplied by a darker colour. They came from the user's `Documents/Strannik` art folder (2026-12-05; renamed: `blood_N` → `drop_N`, `blood_splat_N` → `splat_N`, `blood_soak_1/3/4` → `soak_1/3/4`, `blook_soak_2` → `soak_2`, `blood_soak` → `soak_5`, `blood_overlay_test` → `blood_overlay`).

## When a blow lands

`worldgen_test.gd` `_on_hit_landed` calls, for every hit on a body:
- `BloodEffects.bleed(point, direction, strength, draw_z, depth)`: `draw_z` is the target's z plus its rig's, `depth` its `z_index` (the `stand_z` of the surface it stands on);
- `BattleHaze.add_blow(point, strength)`;
- `BloodStains.add_blow(strength)` (the player's blood) for his blows on enemies, but only when the hit lands within `spatter_reach` 260 px of his chest (his position − 90 px; since 2026-12-10, so gun hits from afar don't bloody him; sword hits land about 110–120 px away); for an enemy's blow on him `BloodStains.add_hurt(strength)` instead (and `ScreenBlood.flash`, see `combat.md`).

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
- **Tint** (since 2026-12-09): `tint` (default white) colours the sprites; the gun smoke haze (`SmokeHaze`, see `combat.md`) is a second `BattleHaze` with a white copy of the texture tinted grey.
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
  - **Fading:** after `fade_delay` 12 s (25 until 2026-12-10) with no blow (or swing while in combat), it fades at `max_amount` ÷ `fade_time` 60 s per s (150 until 2026-12-10), the hurt blood likewise at 1 ÷ 60 s. Since 2026-12-10 the test level's `_regenerate` also calls `keep()` while he is in combat by the regeneration's measure (an enemy after him, a hit taken, fighting), so the fade starts 12 s after he is out of combat. Tested: hurt blood 0.28 held for 10 s after combat, 0.16 at 20 s.
  - **Props:** the sword and shield are drawn by the same painter, so they get blotches too.

## Decapitation

- **When:** a killing melee blow on an NPC (`NpcController._die`, physics ragdoll path) cuts the head off with `NpcDefinition.decapitation_chance` (bandits 25%; default 0). A killing shot (`MeleeHit.shot`, set by `PlayerCombat._make_shot_hit`; since 2026-12-14) rolls it only when it struck the head: its point above the neck (the rig's `Head` bone, taken before the ragdoll starts). Tested with the chance at 100%: chest, belly and neck shots never behead; face and head-top shots and melee kills always do. (The ragdoll's `nearest_part` won't do for this: beside the head the torso's thicker capsule is nearer.)
- **Head:** `PhysicsRagdoll.sever(&"Head")` frees the head part from the torso, and `launch(&"Head", velocity, spin)` throws it: `head_lift` 420–640 px/s up, `head_push` 90–280 px/s along the blow (or away from the way the body faces), spin up to ±`head_spin` 9 rad/s. `make_loose(&"Head", ...)` gives it its own feel (all on `NpcDefinition`): `head_gravity_scale` 1.5 × gravity (heavier), `head_bounce` 0.45 (bounces only off impacts over 120 px/s, `LOOSE_BOUNCE_MIN_SPEED`, so it doesn't jitter at rest; for a loose part the contact solver lifts the bounce to its target instead of only capping it), and on the ground `head_ground_slide_damp` 6 and `head_ground_spin_damp` 14 /s, rising to 30 and 40 /s below `head_stop_speed` 70 px/s (rolling resistance: a round part would otherwise roll down the gentlest slope). Tested over ten kills: 2–4 bounces (the first about 60 px high), at rest 0.6–1.9 s after the cut (until 2026-12-06's tuning it could roll for 6 s). The painter keeps drawing it with the body. **Impacts:** a loose part has its own impact check (`PhysicsRagdoll`, `LOOSE_IMPACT_*`): from 140 px/s into the ground (bodies: 280), its own 0.12 s cooldown, not held back by the body's `impact_gap`, strength 0.35–1 (not scaled down by its small mass). Each goes out as the rig's `impacted`, so the head's bounces kick up dust and play `ground_impact.wav` like a body's (on screen).
- **Wound:** `HumanoidRig.show_decapitation(color)` adds `Stump` sprites, marked as painter overlays (`RigPainter.OVERLAY_META`, see `characters.md` "Draw order"): clipped to the body's outline like the blood texture (since 2026-12-06; they used to spill past the neck), drawn with the same blood shader, under any part in front of them, colour (0.5, 0.06, 0.06) or that darkened 30%, each turned, flipped and stretched at random:
  - Torso: 3 wide, faint splats (`splat_N`, 80–115 px, opacity 0.3–0.5, z 123) 10–26 px down from the neck, up to ±14 px sideways; 4 mid splats (50–75 px, 0.55–0.85, z 124) around the neck; 2 soaks (`soak_1/2/3/5`, 28–34 px at 0.95 and 20–26 px dark at 0.7) with their flat top edge on the cut, dripping down the chest (z 125–126); 2 small dark opaque splats (34–48 px) on the cut (z 126).
  - Head: 2 splats (30–42 px, 0.35–0.55) at its base, a soak (20–26 px) dripping onto the head from the cut, and a small dark splat (24–32 px), kept near the cut so the face still shows.
  - A splat's solid middle is only about a third of its width (the rest is spray), hence the sizes.
- **Spurts:** `decapitated(npc)` (after `died`, relayed by `NpcSpawner.npc_decapitated`) makes the test level call `BloodEffects.bleed` from the neck (`NpcController.get_neck()`: the torso bone's end and direction) `decapitation_spurts` 6 times, `decapitation_spurt_gap` 0.12 s apart, strength 1 down to 0.25, aimed so most drops spray out along the neck.

## Death ghosts (`DeathGhosts`, since 2026-12-14)

When an enemy dies, a see-through, wispy copy of it rises out of the corpse and floats into the sky along a curving path, facing the player and looking at him, then is taken away once well out of view.

- **When:** the test level's `_on_npc_died`, right after `_drop_held`, captures `GhostBody.capture(rig)` and calls `DeathGhosts.spawn(snapshot, died_at, draw_z, corpse_at)`. The same snapshot goes into the level's `_slain` list for Nav. That is before the ragdoll moves anything or a beheading, so the copy has the whole body, head included. Since 2026-12-14 the snapshot's bone positions are the rig's as set up (`HumanoidRig._rest_positions`, saved in its setup), not the bones' current ones: a ragdoll moves the bones themselves, and the player's soul (captured once his ragdoll had started) sometimes came out bent over, lying sideways while upright. `corpse_at` returns the ragdoll's middle (`PhysicsRagdoll.get_center()`), or null once the NPC is gone. `look_target` is the player.
- **The copy:** the rig draws through its `RigPainter` with its Skeleton hidden, so `GhostBody.capture` follows the painter's rules (the snapshot holds each part's texture, region, flips, colour, bone and transform, plus the bone tree, rest pose, size and facing):
  - takes every `Sprite2D` under the Skeleton: limbs, head and worn gear;
  - skips overlays (`RigPainter.OVERLAY_META`), anything hidden below the Skeleton, and held items (`Held_*`, which `release_held` has only queued for freeing that frame);
  - multiplies the modulates together and orders the parts by z within the rig, then by tree order.

  Each part keeps its transform relative to its nearest bone.
- **Pose** (in `GhostBody`, since 2026-12-14 shared with Nav, which also uses its `reach` to stretch the arms toward a point, and its swim bends `torso_bend`, `head_bend`, `thigh_bend`, `knee_bend` and `kick`, rig-space radians added to the pose): each ghost has a small copy of the bone tree (plain `Node2D`s: Body → Skeleton → the 15 bones, with the rig's bone positions and `HumanoidRig._rest` rotations). Every frame `_pose` does the following, and the sprites, in a `CanvasGroup`, follow their bones:
  - **Stance:** it stands in the rest pose, the hip kept at the ghost's origin.
  - **Facing:** it faces the player (the rig's own flip, `turn_dead_zone` 40 px).
  - **Looking:** it looks at his head as `HumanoidRig._apply_look` does: the chest takes `chest_share` 0.3 (−0.2 to 0.25 rad), and the head the rest up to `head_max` 0.9; it follows at `look_sharpness` 4/s.
  - **Arms:** they hang at its sides relative to its body (rig-space shoulder angles: front `front_shoulder` 0.12 rad forward, back `back_shoulder` −0.06), elbows bent `elbow` 0.15, trailing its sideways motion a little (0.002 rad per px/s, at most 0.2). Since the whole ghost leans as it weaves, so do its arms.
- **Look (`ghost.gdshader`, on the group, unshaded):**
  - The `CanvasGroup` makes the body see-through as one shape, so overlapping limbs don't add up.
  - The body is pale, tinted `tint` (0.72, 0.86, 1.0), keeping 55% of its own shading.
  - **Each ghost varies slightly** (since 2026-12-14; also Nav's souls of the slain): `GhostBody.setup(..., vary = true)` nudges its tint one of three ways at random (`GhostBody.varied_tint`), by 30–100% of the nudge:
    - a little bluer: toward red × 0.86, green × 0.97, blue × 1.08 + 0.04, by up to 60%;
    - greyer: toward its own grey (luminance × 1.04), by up to 40%;
    - a little more purple: toward red × 1.12 + 0.05, green × 0.88, blue × 1.06 + 0.03, by up to 60%.

    Its strength, wisp included, is scaled by 0.72–1, so some ghosts are fainter than others. With `vary_hue` false only the strength varies (Nav's souls, which take Nav's hue through `set_tint`).
  - `GhostBody.body_parts(rig)` (since 2026-12-14) lists the sprites the painter draws as the body; it leaves out sprites with meta `held_item` (set by `PlayerCombat._show_sprite`, since 2026-12-14). `capture` uses it, and so does Nav's glowing body.
  - Its outline wavers with scrolling noise: 2 px at the head, up to 10 px at the feet (world px: × `scale`, the camera's zoom, set each frame since 2026-12-14). The noise is in the body's own frame (since 2026-12-14; it was in screen space, so the pattern shifted with the ghost's place on screen and grew finer as the camera zoomed in). `GhostBody.set_waver(top, bottom, fray_start, raggedness)` changes the four (Nav's soul is much calmer, see `nav.md`).
  - From 40% of its height down, noise streaks stretched upward fray it into wisps and eat it away toward the feet.
  - The legs also fade smoothly to nothing (since 2026-12-14): its alpha × (1 − smoothstep(`fade_start` 0.55, `fade_end` 1.0, the share of the way from head to feet)), so the feet are gone. Every ghost: death ghosts, Nav's souls and the player's soul.
  - It has no outer glow (removed the same day). The shader has an optional soft aura (`aura` strength, `aura_radius`, `aura_color`: a blur of the body's shape from two rings of 12 taps; `GhostBody.set_aura`), off for these ghosts and used by Nav's player soul. `GhostBody.set_brightness` sets the shader's brightness.
  - `axis` (the body's head and feet on screen; was `span`, their y only, until 2026-12-14) is set each frame, so the fraying runs from head to feet along the body however it is turned (Nav's soul swims lying flat), and a per-ghost `seed` keeps ghosts from wavering in step.
  - The noise is a shared 256 px seamless `NoiseTexture2D`.
- **Motion:**
  - **Timing:** it appears `start_delay` 0.45 s after the kill at the corpse's middle and fades in over `fade_in` 1.1 s to `alpha` 0.55.
  - **Fainter at night** (since 2026-12-14): the ghost and its wisp are scaled by `_night_share()`, from the sky's brightness (`Atmosphere.get_sky_color()`, luminance about 0.83 by day and 0.19 at night). It is full strength above `night_sky.y` 0.65 and `night_alpha` 0.45 below `night_sky.x` 0.25, eased between, so dusk, dawn and heavy overcast thin it gradually.
  - **Rising** (faster since 2026-12-14; was 35 px/s, +32 px/s², at most 170): it rises at `rise_speed` 60 px/s, speeding up by `rise_accel` 75 px/s² to at most `max_rise_speed` 320 px/s. In testing it was gone about 4.5 s after the kill (was about 10 s).
  - **Weave** (calmer since 2026-12-14; was 25–70 px and ±18 px/s): it moves sideways along two sine waves per ghost: 12–32 px with a 2.2–4.5 s period, plus one 45% of that size and 1.7× as fast, with random phases. A drift of up to ±10 px/s is added, and the weave grows in over 1.2 s. It strayed at most about 30–55 px sideways in testing.
  - **Lean and size:** it leans into its sideways speed (0.004 rad per px/s, at most 0.35) and swells from 0.95 to 1.12 over 5 s.
  - **Depth:** it is drawn `z_above` 300 over the corpse's depth.
- **Wisp** (`GhostBody`; since 2026-12-14 the death ghosts set `wisp_alpha` 0, so none trails them, and Nav's souls have none either; it replaced a trail of small smoke puffs, then was made shorter and fainter, earlier the same day): one faint thread of mist trails from where the frayed body visibly ends (`wisp_start` 0.82 of the way from head to feet). It is a `Line2D` in global coordinates, drawn behind the body.
  - **Path:** its points are where that spot has been for the last `wisp_length` 0.6 s, newest first. The newest point follows the body and is left behind once 6 px from the one before.
  - **Curl:** as a point ages it drifts down 6 px and sideways in a wave, up to `wisp_curl` 10 px (two sines of the point's time).
  - **Shape:** at most `wisp_width` 9 px wide (× the ghost's scale), full width where it leaves the body and tapering to nothing. The texture across it is soft at both edges.
  - **Strength:** its alpha starts at 60%, is full at 12% of its length and fades out to the end. At most `wisp_alpha` 0.12 × how much of the ghost shows, tinted, unshaded.
- **Gone:** it is released once `gone_margin` 160 px above the top of the screen, off a side for `side_grace` 2.5 s, or after `max_life` 25 s.
- **Pooling:** ghosts are reused, with their bone tree, group, sprites, wisp and material; sprites are added only when a body needs more. `clear()` is called on a new world. Each visible ghost costs one screen copy for its `CanvasGroup`.
