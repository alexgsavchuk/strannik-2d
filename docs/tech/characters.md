# Tech — Characters: limb rig, animation, gear, player controller

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/characters.md`, `docs/design/combat.md`._

**Status (2026-12-02):** one test body on the shared rig with stand, walk, run, backtrack, crouch, crouch-walk, jump and land animations, mouse look, data-driven gear (a sash and a backpack worn by default), and a player controller in the world-generation test level. No aiming arms, ragdoll or enemies yet.

**Try it:** run `scenes/levels/worldgen_test.tscn` (F6). A/D or arrows walk, hold Shift to run, hold S to crouch, Space/W jumps (hold for full height), the mouse aims the look, N makes a new world, Page Up/Down zoom.

## Pieces

| File | Role |
|---|---|
| `scenes/characters/humanoid_rig.tscn` | The shared limb rig: `Skeleton2D` → `Bone2D` tree, one `Sprite2D` per body part, an `AnimationPlayer` holding the `humanoid` library, and an `Equipment` node |
| `scripts/characters/humanoid_rig.gd` | `HumanoidRig`: blends the animations by movement, turns to face the look target, mouse look |
| `resources/characters/humanoid_animations.tres` | `AnimationLibrary` "humanoid": `stand`, `walk`, `run`, `backtrack`, `crouch`, `crouch_walk`, `jump`, `land` |
| `tools/build_humanoid_animations.gd` | Bakes that library from tuning numbers (see "Animations") |
| `scripts/gear/gear_definition.gd`, `gear_piece.gd` | `GearDefinition` (an item: slot + pieces) and `GearPiece` (one sprite on one bone) resources |
| `scripts/gear/equipment.gd` | `Equipment`: `equip()`, `unequip(slot)`, `get_item(slot)`, `starting_gear` |
| `resources/gear/`, `assets/gear/` | Gear items and their art: `belt_sash_green` (slot `waist`), `backpack_small` (slot `back`) |
| `scenes/characters/player.tscn`, `scripts/characters/player_controller.gd` | `PlayerController` (`CharacterBody2D`): movement, crouch, jumping, feeds the rig; wears the sash and backpack |
| `scripts/core/input_defaults.gd` | `InputDefaults.ensure()`: default keys for the game's input actions |
| `scripts/world/follow_camera.gd` | `FollowCamera`: follows the player with a little look-ahead toward the cursor |
| `assets/characters/test_body/` | Test limb sprites (from the old 2020 art: `Artwork/Slav/images`) |

## The rig

- Origin at the feet (y = 0 is the ground), facing +x. About 173 px tall (2.7 tiles); the soles sit 11 px below the ankles.
- Bones: `Hip` → `Torso` → `Head`, `UpperArm*` → `Forearm*` → `Hand*`; `Hip` → `Thigh*` → `Shin*` → `Foot*`. `*Back` is the far side, `*Front` the near side.
- Layout comes from the old Spine rig (`Artwork/Slav/clothes_adjusted.json`), straightened to a neutral rest pose: torso and head point up, limbs hang straight down, feet point forward. The hip and shoulder joints were then moved for a side view: the near hip sits 12.5 px behind the far one, and the near shoulder 20 px behind the far one, so the near limbs don't push forward.
- **Draw order** (`z_index`, multiples of 10 so gear fits between): far hand 10, far forearm 20, far upper arm 30, far foot 40, far shin 50, far thigh 60, pelvis 70, near foot 80, near shin 90, near thigh 100, torso 110, head 120, near hand 130, near forearm 140, near upper arm 150. Far-side sprites are tinted darker (`self_modulate` 0.74) for depth. All values are positive, so the character draws above world layers at z 0.
- The same arm, leg and foot sprites are used on both sides for now.
- **Turning:** facing flips the rig's `scale.x` instantly.
- **Landing bounce:** a damped spring squashes the whole rig from the feet on landing (up to `bounce_squash` 12% of its height on the hardest landing, scaled by impact), then overshoots into a slight stretch and settles in about 0.3 s (`bounce_stiffness` 420, `bounce_damping` 0.35). It plays on top of the `land` crouch.

## Gear

- A `GearDefinition` has a `slot` (one item per slot) and `pieces`. Each `GearPiece` names a `bone`, a `texture`, a `position` and `rotation_degrees` in that bone's space, a `z_index` from the table above, `far_side` (darken like far limbs), and a `hide_mode`.
- **Hide modes:** `NONE` draws over or under the body sprite; `PARTIAL` swaps the body sprite on that bone to `body_replacement`; `FULL` hides it. When several worn pieces share a bone, the strongest mode wins. Body sprites are only hidden or swapped, never removed, so unequipping reveals them.
- `Equipment` adds a `Sprite2D` per piece as a child of its bone, so gear follows the animation with no extra work.
- Test items, placed where the old Spine rig had them, both on `Torso`:

| Item | Slot | Position | z |
|---|---|---|---|
| Green Sash | `waist` | (19.7, 2.5) | 115 (over the torso, under the head) |
| Small Backpack | `back` | (22.9, −19.0) | 65 (behind the torso and near leg, over the far arm) |

- The player sets `Rig/Equipment.starting_gear` in `player.tscn`.

## Animations

- All tracks are bone `rotation` values plus `Hip:position`, keyed in the rig's local space.
- The library is **baked by a script**, not keyed by hand: `godot --headless --path . -s res://tools/build_humanoid_animations.gd`. Re-running it overwrites hand edits made in the Animation panel. Tune the constants at the top (`WALK`, `RUN`, `BACKTRACK`, `CROUCH_WALK`) and the pose functions. It prints any leg overreach (should be about 0).
- Legs use **two-bone IK** in the baker. During a step, the planted foot moves back at exactly the ground speed, rolling heel-to-toe (toe-first for backtrack). The swing foot follows an arc. Measured slip of a planted foot: under 0.3 px per frame.
- In the air, a stepping foot eases toward a relaxed angle relative to its shin (`SWING_FOOT_RELAXED` 0.35 rad, `SWING_FOOT_RELAX` 55% mid-swing) instead of keeping a ground angle, then back before touch-down.
- Arms swing against the legs; the forearm and hand trail the upper arm (`elbow_lag`) for follow-through.
- Cycles store `stride` (px per cycle) and `speed` (px/s) as animation metadata. Clip lengths equal stride / speed, so they preview at real speed in the editor.

| Clip | Stride | Speed | Notes |
|---|---|---|---|
| `stand` | — | — | 3.6 s breathing loop; relaxed arms with soft elbows, each drifting on its own beat |
| `walk` | 110 px | 180 px/s | upright, heel strike and toe-off, arm swing with follow-through |
| `run` | 200 px | 380 px/s | flight phase, low foot path (lift 22 px, peaking mid-swing), 15° lean, elbows bent ~70°, hands chest-high |
| `backtrack` | 84 px | 145 px/s | toe-first steps, arms held forward, slight lean back |
| `crouch` | — | — | 3 s loop, hips 18 px lower, leaning forward, arms ready |
| `crouch_walk` | 76 px | 120 px/s | crouched steps; played in reverse when backtracking |
| `jump` | — | — | not timed: 0 = take-off, 0.5 = apex, 1 = falling fast |
| `land` | — | — | a single crouch pose |

## Blending (`HumanoidRig`)

The rig doesn't play clips with the `AnimationPlayer`. It samples them itself every physics tick (`Animation.value_track_interpolate`) and blends the results. Every switch fades by a weight; nothing cuts.

1. **Ground:** the cycle phase advances by distance moved ÷ stride of the blended cycle, so cadence follows speed and feet don't slide. The stand/move and walk/run weights ease toward their targets (`move_blend_sharpness` 9/s). Moving fully into the walk takes 70 px/s (`stand_blend_speed`); walk and run blend between 180 and 380 px/s. Moving away from the look target fades to `backtrack` (`direction_blend_rate` 6/s).
2. **Crouch:** `crouching` fades the whole ground layer to `crouch` / `crouch_walk` (`crouch_blend_rate` 6/s).
3. **Air:** after `air_grace` (0.08 s) off the floor, or at once when rising, it fades to `jump` (9/s in, 10/s out), sampled by vertical speed (−900 … +900 px/s).
   - **Footsteps:** while on the floor and moving (move weight above 0.35), the rig emits `footstep(at, strength, draw_z)` when the cycle phase passes 0 (near foot down) or 0.5 (far foot down). `at` is under that foot on the ground; `strength` is about 0.4 walking and 1 running (less crouched). `notify_landed()` emits `landed(at, strength, draw_z)`. `draw_z` is the character's draw depth. The test level's `DustPuffs` (below) turns both into dust.
   - **Falling arms:** after `air_grace`, both arms rise as he falls, from a downward speed of `fall_arms_start_speed` 120 px/s to fully up at `fall_arms_full_speed` 650 (raise 4/s, drop 9/s on landing). Front arm up and forward (`fall_arms_front` shoulder 1.7, elbow 0.95), back arm up and behind (`fall_arms_back` 3.4, 0.5), flailing ±0.12 rad at 9 rad/s. Same for jumps and ledge drops. Combat arm overrides sit on top, so a held sword or shield keeps only its `carry_arm_swing` share of the raise.
4. **Landing:** `notify_landed(impact_speed)` blends in `land` for 0.34 s, deeper for harder landings (full at 1300 px/s), while the air pose fades out.
5. **Mouse look:** the look angle (clamped by the joint limits) goes 30% to the chest (−0.2 … +0.25 rad) and the rest to the head (±0.9 rad). The head keeps 35% of its animated motion.

The rig poses on `_physics_process`, right after its parent body moves, so planted feet stay locked at any frame rate. The owner sets `velocity`, `on_floor`, `crouching` and `look_target` each tick.

## Player controller

| Setting | Value |
|---|---|
| Walk / run (hold Shift) / backtrack / crouch (hold S) | 180 / 380 / 145 / 120 px/s |
| Ground acceleration / friction; air acceleration | 2200 / 2600; 1500 px/s² |
| Gravity; jump speed | 2400 px/s²; 890 px/s → apex about 158 px (2.5 tiles), 0.73 s in the air |
| Short hop (release early) | rising speed cut to 45% → about 70 px |
| Coyote time; jump buffer | 0.1 s; 0.12 s |
| Wall bounce | hitting a wall at ≥ 300 px/s: pushed back at 130 px/s with a 110 px/s hop (on the floor), input ignored for 0.14 s |
| Collision | capsule 32 × 150 px (125 px crouched); physics layer 2 (characters), mask 1 (world) |

- Facing always follows the cursor (`turn_dead_zone`, 6 px). Moving away from the cursor is backtracking, always at the slow speed.
- **Draw depth:** after each landing, the player takes the `stand_z` metadata of the surface underfoot as its `z_index` (0 if none), and keeps it while airborne. Standing on a background mesa he draws behind everything nearer (see `world_generation.md`, "Draw order"); on the ground he draws in front.
- **Wall bounce:** `_check_wall_bounce()` runs after `move_and_slide()`. If the speed before the move was at least `wall_bounce_min_speed` (300, so running, not walking) and the body hit a wall it was moving into, `velocity.x` flips to `wall_bounce_speed` away from it, a small hop `wall_bounce_hop` is added when on the floor, and steering is ignored for `wall_bounce_lock` (0.14 s). `HumanoidRig.notify_bumped(strength)` adds a small squash (35% of a landing's at full speed).
- **Crouch:** only on the floor. The capsule shrinks to `crouch_height` (its bottom stays at the feet). Standing up waits for headroom (`test_move` upward, so one-way mesas overhead don't block it). Run is ignored while crouched.
- `get_look_point()` returns the mouse; AI or tests can override it.
- `fell_out_of_world` fires below `kill_y`; the test level respawns the player at `spawn_column` (4). `spawn_at()` resets physics interpolation, so a respawn doesn't glide across the map.
- The generator's `max_jump_rows` (2 rows, 128 px) and `max_gap_columns` fit these numbers: a 158 px apex clears two rows, and a running jump covers about 280 px. Gaps that wide need a running jump; a walking jump covers about 130 px.

## Input actions

`InputDefaults.ensure()` adds any of these actions that Project Settings > Input Map doesn't define. Actions defined there are left untouched, so defining them in Project Settings replaces these defaults.

| Action | Default keys |
|---|---|
| `move_left` / `move_right` | A, Left / D, Right |
| `jump` | Space, W, Up |
| `run` | Shift |
| `crouch` | S, Down |
| `debug_new_world` | N |
| `toggle_hud` | Esc (test level: hides or shows the HUD panels and info; world tooltips stay) |
| `quick_slot_1` … `quick_slot_10`, `attack`, `block` | 1–9, 0; left mouse; right mouse (see `combat.md`) |

## Camera and smooth motion

- **Movement zoom:** one continuous curve from the target's speed: `still_zoom` 1.65 at a standstill, `walk_zoom` 1.38 at the target's `walk_speed`, `run_zoom` 1.22 at its `run_speed`. The speed is smoothed (`speed_sharpness` 3/s) so a brief stop barely zooms in. The zoom moves on a critically damped spring that carries its speed into each new goal, so changing between still, walk and run never pauses or jerks it: about `zoom_in_time` 2.2 s to ease closer, `zoom_out_time` 0.6 s to pull back. Page Up/Down multiply this.
- **Combat zoom** (multiplied on top): while the target winds up a swing (its `get_windup()`, 0..1; `PlayerController` forwards `PlayerCombat.get_windup()`), the view eases out by up to `windup_zoom_out` 8% (`windup_out_sharpness` 1.6/s, back at 3/s). `zoom_pop(strength)` pops it in by `pop_zoom` 7% × strength, peaking at 0.07 s and back by `pop_time` 0.5 s. The test level connects `PlayerCombat.swing_started` to it: a heavy swing pops at full strength, a quick one at `pop_quick_share` 0.4.
- `FollowCamera` eases toward the player's chest (`follow_sharpness` 7) plus a look-ahead of 20% of the cursor's distance from the screen center, capped at 320 × 180 px. It uses screen space, so moving the camera doesn't move the look-ahead point. Page Up/Down zoom (in `_process`).
- Physics runs at 60 Hz, slower than many screens. The player draws his rig between ticks: `_process` offsets `Rig` to `get_visual_position()`, the body's position interpolated by `Engine.get_physics_interpolation_fraction()`. The camera follows that same point every frame, so the player and the world both glide.
- If Godot's own physics interpolation is turned on (Project Settings > Physics > Common), the offset switches off and the camera follows on physics ticks instead, letting Godot smooth both. Either way works.
- Measured from 144 fps recordings while walking, both modes: player wobble on screen about 0.3 px per frame, world scroll steady (1–2 px per frame with no stutter). Before this, the player wobbled about 1.4 px per frame (blur), or the world stepped at 60 Hz, which made swaying trees look jittery.
- `scripts/world/debug_fly_camera.gd` is no longer used by the test level.

## Not built yet

Arms aiming a gun at the cursor (swords and shields do, see `combat.md`), ragdoll and dismemberment, enemies on the rig, dropping through one-way mesas, a crosshair cursor, gear from loot (items are only set in the scene for now).

## Dust puffs

`scripts/effects/dust_puffs.gd` (`DustPuffs`, node `Dust` in the test level; `worldgen_test.gd` calls `watch(player.rig)`), with the five puffs in `assets/effects/smoke_puff_0` … `4`. Pooled `Sprite2D`s in a neutral gray tint (0.62, 0.62, 0.61).

- **Footsteps:** walking makes 0–1 puffs per step, running 1–3. Opacity 0.15 → 0.28 and scale 0.36 → 0.52 from walking to running.
- **Landing:** 3–7 puffs by impact, spreading left and right (up to 80 px/s), opacity 0.18–0.32, scale 0.4–0.62.
- **Randomness:** each puff gets opacity × 0.5–1.25, size × 0.7–1.35, a random texture, flip and slight tilt, a width/height ratio of 1.2–1.8 (flattened, hugging the ground), and up to 14 px of sideways scatter.
- **Motion:** only `ground_offset` 12% of a puff's height sits above the ground line; it barely rises (up to 6 px/s), drifts sideways a little, grows to 1.5× and fades out over 0.5–1.1 s.
- **Draw order:** 70% draw just behind the character's legs, 30% in front at 60% opacity, so they don't veil the legs.
