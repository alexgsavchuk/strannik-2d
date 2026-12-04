# Tech — Characters: limb rig, animation, gear, player controller

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/characters.md`, `docs/design/combat.md`._

**Status (2026-12-03):** one test body on the shared rig with stand, walk, run, backtrack, crouch, crouch-walk, jump and land animations, mouse look, data-driven gear (a sash and a backpack worn by default), and a player controller in the world-generation test level. Bandit NPCs on the same rig and controller wander the test level in groups of 1–3 (see "NPCs"). No aiming arms, ragdoll or combat AI yet.

**Try it:** run `scenes/levels/worldgen_test.tscn` (F6). A/D or arrows walk, hold Shift to run, hold S to crouch, Space/W jumps (hold for full height), the mouse aims the look, N makes a new world, Page Up/Down zoom.

## Pieces

| File | Role |
|---|---|
| `scenes/characters/humanoid_rig.tscn` | The shared limb rig: `Skeleton2D` → `Bone2D` tree, one `Sprite2D` per body part, an `AnimationPlayer` holding the `humanoid` library, and an `Equipment` node |
| `scripts/characters/humanoid_rig.gd` | `HumanoidRig`: blends the animations by movement, turns to face the look target, mouse look |
| `scripts/characters/rig_painter.gd` | `RigPainter`: draws a rig as one canvas item (see "Draw order") |
| `scripts/characters/depth_fade.gd` | `DepthFade`: cross-fades a character between draw depths (see "Draw depth") |
| `resources/characters/humanoid_animations.tres` | `AnimationLibrary` "humanoid": `stand`, `walk`, `run`, `backtrack`, `crouch`, `crouch_walk`, `jump`, `land` |
| `tools/build_humanoid_animations.gd` | Bakes that library from tuning numbers (see "Animations") |
| `scripts/gear/gear_definition.gd`, `gear_piece.gd` | `GearDefinition` (an item: slot + pieces) and `GearPiece` (one sprite on one bone) resources |
| `scripts/gear/equipment.gd` | `Equipment`: `equip()`, `unequip(slot)`, `get_item(slot)`, `starting_gear` |
| `resources/gear/`, `assets/gear/` | Gear items and their art: `belt_sash_green` (slot `waist`), `backpack_small` (slot `back`) |
| `scenes/characters/player.tscn`, `scripts/characters/player_controller.gd` | `PlayerController` (`CharacterBody2D`): movement, crouch, jumping, feeds the rig; wears the sash and backpack |
| `scenes/characters/npc.tscn`, `scripts/characters/npc_controller.gd` | `NpcController` (extends `PlayerController`): an AI character on the shared rig (see "NPCs") |
| `scripts/characters/npc_definition.gd`, `resources/characters/bandit.tres` | `NpcDefinition`: a kind of NPC (name, heads, head offset, gear, group size, wander radius); `bandit` is the first |
| `scripts/characters/npc_spawner.gd` | `NpcSpawner` (node `Npcs` in the test level): puts groups into each new world |
| `scripts/effects/droppings.gd`, `assets/effects/poop.png` | `Droppings` (node in the test level): pooled poops dropped by squatting NPCs |
| `scripts/characters/ragdoll.gd` | `Ragdoll`: death animations, then a Verlet ragdoll that drives the bones (see "Death and ragdoll") |
| `resources/items/poop.tres`, `assets/items/icons/poop.png` | The poop item (taken from droppings) |
| `assets/characters/heads/` | Alternative heads (`head_bandit_bald`, `head_bandit_mohawk`) |
| `scripts/core/input_defaults.gd` | `InputDefaults.ensure()`: default keys for the game's input actions |
| `scripts/world/follow_camera.gd` | `FollowCamera`: follows the player with a little look-ahead toward the cursor |
| `assets/characters/test_body/` | Test limb sprites (from the old 2020 art: `Artwork/Slav/images`) |

## The rig

- Origin at the feet (y = 0 is the ground), facing +x. About 173 px tall (2.7 tiles); the soles sit 11 px below the ankles.
- Bones: `Hip` → `Torso` → `Head`, `UpperArm*` → `Forearm*` → `Hand*`; `Hip` → `Thigh*` → `Shin*` → `Foot*`. `*Back` is the far side, `*Front` the near side.
- Layout comes from the old Spine rig (`Artwork/Slav/clothes_adjusted.json`), straightened to a neutral rest pose: torso and head point up, limbs hang straight down, feet point forward. The hip and shoulder joints were then moved for a side view: the near hip sits 12.5 px behind the far one, and the near shoulder 26 px behind the far one (near `UpperArmFront` at torso y −20, far at +6), so the near limbs don't push forward.
- **Draw order** (`z_index`, multiples of 10 so gear fits between): far hand 10, far forearm 20, far upper arm 30, far foot 40, far shin 50, far thigh 60, pelvis 70, near foot 80, near shin 90, near thigh 100, torso 110, head 120, near hand 130, near forearm 140, near upper arm 150. Far-side sprites are tinted darker (`self_modulate` 0.74) for depth.
- **One canvas item per character:** the rig hides its `Skeleton` and a `RigPainter` child (`Painter`, z `RigPainter.RIG_Z` 100 within the rig) draws every part itself: each `Sprite2D` under the Skeleton (body, gear, held items) and anything under the rig with a `paint(canvas)` method (the swing trail), sorted by z within the rig (ties: tree order), each at its bone's global transform, with its texture, region, offset, flips and modulate. Gear hiding (`visible`) and swaps (`texture`) work as before. Without it, two characters at the same depth sorted their limbs together, so limbs of one showed between limbs of the other; now each character takes one place in the draw order (same depth: tree order, so the player, added after the `Npcs` node, draws in front of NPCs). The parts list is rebuilt when nodes are added under or removed from the rig. Effects placed relative to the character keep their sides: dust 5 (behind) / 175 (front), coins and poops 5 (behind), pickup effects 200 (front).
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

- The player's gear comes from its `Inventory` node (`PlayerInventory`, see `items.md`): worn items with a `gear` are equipped on `Rig/Equipment`. The player leaves `starting_gear` empty.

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
3. **Air:** after `air_grace` (0.08 s) off the floor, or at once when rising, it fades to `jump` (9/s in, 10/s out), sampled by vertical speed (−900 … +900 px/s). The arms never take the jump animation's pose: they keep the ground pose (by his sides), and the falling arms raise them.
   - **Footsteps:** while on the floor and moving (move weight above 0.35), the rig emits `footstep(at, strength, draw_z)` when the cycle phase passes 0 (near foot down) or 0.5 (far foot down). `at` is under that foot on the ground; `strength` is about 0.4 walking and 1 running (less crouched). `notify_landed()` emits `landed(at, strength, draw_z)`. `draw_z` is the character's draw depth. The test level's `DustPuffs` (below) turns both into dust.
   - **Falling arms:** in the air the arms go up overhead, each eased (exponential follow, 12/s dropping on landing) so there are no fixed-speed starts or stops. Same for jumps and ledge drops (airborne = off the floor past `air_grace`, or rising faster than 50 px/s). An **empty arm** (no arm override from combat) goes up as soon as he is airborne (`fall_arms_empty_in_rate` 12/s). An arm **holding** something rises with the falling speed: a smoothstep from `fall_arms_start_speed` (−150 px/s, just before the apex) to `fall_arms_full_speed` (650 px/s down), followed at 8/s. Raised pose: both up with elbows bent, hands near the head (`fall_arms_front` shoulder 2.6, elbow 1.3; `fall_arms_back` 2.85, 1.15, slightly apart so they don't overlap exactly), flailing ±0.07 rad at 9 rad/s. `get_fall_arms(side)` gives an arm's raise (0..1). Upper arms blend in shoulder space through the front (`_lerp_upper_arm`, also used by arm overrides), so an arm hanging behind him swings forward and up, never back over his head. Combat arm overrides sit on top; a carried sword or shield gives up `carry_fall_release` (80%) of its carry pose at full raise (see `combat.md`). Not while knocked back by a hit: the knocked-back pose replaces them (see "Hit reactions").
4. **Landing:** `notify_landed(impact_speed)` blends in `land` for 0.34 s, deeper for harder landings (full at 1300 px/s), while the air pose fades out.
5. **Mouse look:** the look angle (clamped by the joint limits) goes 30% to the chest (−0.2 … +0.25 rad) and the rest to the head (±0.9 rad). The head keeps 35% of its animated motion.

The rig poses on `_physics_process`, right after its parent body moves, so planted feet stay locked at any frame rate. The owner sets `velocity`, `on_floor`, `crouching` and `look_target` each tick.

## Player controller

`PlayerController` moves any character on the rig: the player, and NPCs through the `NpcController` subclass. Each physics tick starts with `_read_intent()`, which fills the intent variables: `move_input` (−1..1; its size scales the speed, so NPCs can amble), `wants_run`, `wants_crouch`, `jump_pressed` (this tick) and `jump_held`. The player's version reads the input actions; nothing else in the controller reads `Input`.

| Setting | Value |
|---|---|
| Walk / run (hold Shift) / backtrack / crouch (hold S) | 180 / 380 / 145 / 120 px/s |
| Ground acceleration / friction; air acceleration | 2200 / 2600; 1500 px/s² |
| Gravity; jump speed | 2400 px/s²; 890 px/s → apex about 158 px (2.5 tiles), 0.73 s in the air |
| Short hop (release early) | rising speed cut to 45% → about 70 px |
| Coyote time; jump buffer | 0.1 s; 0.12 s |
| Wall bounce (off for now) | hitting a wall at ≥ 300 px/s: pushed back at 130 px/s with a 110 px/s hop (on the floor), input ignored for 0.14 s |
| Collision | capsule 32 × 150 px (125 px crouched); physics layer 2 (characters), mask 1 (world) |

- Facing always follows the cursor (`turn_dead_zone`, 6 px). Moving away from the cursor is backtracking, always at the slow speed.
- **Size:** `set_body_size(size)` scales the rig (`HumanoidRig.size`, multiplied into its scale; the walk cycle's stride scales too, so planted feet don't slide) and the collision capsule (radius, standing and crouched height). The player is 1; NPCs vary (see "NPCs").
- **Draw depth:** after each landing, the player takes the `stand_z` metadata of the surface underfoot as its `z_index` (0 if none), and keeps it while airborne. Standing on a background mesa he draws behind everything nearer (see `world_generation.md`, "Draw order"); on the ground he draws in front. Changes cross-fade over `fade_time` (0.3 s) instead of popping (`scripts/characters/depth_fade.gd`, `DepthFade`, a child the controller adds to itself): he is drawn at the farther of the two depths, and a ghost (`DepthGhost`, a `Node2D` holding a script-less `duplicate(0)` of the rig, posed from it every frame: transforms, visibility, colors, z, textures) at the nearer one fades in (coming forward; he switches depth when it ends) or out (going back). So trees and bushes between the depths cover or uncover him gradually. The ghost (`DepthGhost`) is a `CanvasGroup` holding a second `RigPainter` of the same rig (so it always matches his pose), at absolute z = depth + `RIG_Z`; the group's `modulate` fades it as one picture, so limbs don't show through each other. Built per fade (depth changes are rare) and freed after. (Before the painter, limbs carried their own `z_index`, which escaped a CanvasGroup, so the ghost was a posed copy of the rig faded per limb.)
- **Wall bounce** (off for now: `wall_bounce_enabled` false, set aside 2026-12-04 as it got in the way of platforming; knocked-back characters still bounce): `_check_wall_bounce()` runs after `move_and_slide()`. If the speed before the move was at least `wall_bounce_min_speed` (300, so running, not walking) and the body hit a wall it was moving into, `velocity.x` flips to `wall_bounce_speed` away from it, a small hop `wall_bounce_hop` is added when on the floor, and steering is ignored for `wall_bounce_lock` (0.14 s). `HumanoidRig.notify_bumped(strength)` adds a small squash (35% of a landing's at full speed).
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
| `toggle_hud` | Esc (test level: hides or shows the debug panels and info when no HUD window is open; world tooltips stay) |
| `toggle_equipment` / `toggle_backpack` | E / B (see `hud.md`) |
| `close_panels` | Esc: closes the open HUD windows |
| `interact` | F (test level: opens the loot panel for the hovered thing) |
| `quick_slot_1` … `quick_slot_10`, `attack`, `block` | 1–9, 0; left mouse; right mouse (see `combat.md`) |

## Camera and smooth motion

- **Movement zoom:** one continuous curve from the target's speed: `still_zoom` 1.65 at a standstill, `walk_zoom` 1.38 at the target's `walk_speed`, `run_zoom` 1.22 at its `run_speed`. The speed is smoothed (`speed_sharpness` 3/s) so a brief stop barely zooms in. The zoom moves on a critically damped spring that carries its speed into each new goal, so changing between still, walk and run never pauses or jerks it: about `zoom_in_time` 2.2 s to ease closer, `zoom_out_time` 0.6 s to pull back. Page Up/Down multiply this.
- **Combat zoom** (multiplied on top): while the target winds up a swing (its `get_windup()`, 0..1; `PlayerController` forwards `PlayerCombat.get_windup()`), the view eases out by up to `windup_zoom_out` 8% (`windup_out_sharpness` 1.6/s, back at 3/s). `zoom_pop(strength)` pops it in by `pop_zoom` 7% × strength, peaking at 0.07 s and back by `pop_time` 0.5 s. The test level connects `PlayerCombat.swing_started` to it: a heavy swing pops at full strength, a quick one at `pop_quick_share` 0.4.
- `FollowCamera` eases toward the player's chest (`follow_sharpness` 7) plus a look-ahead of 20% of the cursor's distance from the screen center, capped at 320 × 180 px. It uses screen space, so moving the camera doesn't move the look-ahead point. Page Up/Down zoom (in `_process`).
- Physics runs at 60 Hz, slower than many screens. The player draws his rig between ticks: `_process` offsets `Rig` to `get_visual_position()`, the body's position interpolated by `Engine.get_physics_interpolation_fraction()`. The camera follows that same point every frame, so the player and the world both glide.
- If Godot's own physics interpolation is turned on (Project Settings > Physics > Common), the offset switches off and the camera follows on physics ticks instead, letting Godot smooth both. Either way works.
- Measured from 144 fps recordings while walking, both modes: player wobble on screen about 0.3 px per frame, world scroll steady (1–2 px per frame with no stutter). Before this, the player wobbled about 1.4 px per frame (blur), or the world stepped at 60 Hz, which made swaying trees look jittery.
- `scripts/world/debug_fly_camera.gd` is no longer used by the test level.

## NPCs

AI characters use the same scene setup as the player (`CharacterBody2D` + `Body` capsule + `Rig`, layer 2, mask 1) and the same controller (`NpcController` extends `PlayerController`), so they walk, jump, crouch, blend animations, leave dust and change draw depth exactly like him. They don't collide with each other or the player. They have no inventory or combat node, and nothing targets them yet.

- **Look (`NpcDefinition`):** `setup()` picks one of `heads` at random for the rig's `HeadSprite`, shifted by `head_offset` (sprite px; the bandit heads are 56 px tall against the player's 65, so they sit 4.5 px higher: `(0, -4.5)`), and equips `gear` on the rig's `Equipment`. Bandits wear no gear (no backpack). Each member's size is random within `size_range` (bandits 0.84–1.0; the player is 1), applied with `set_body_size`; its eye height for looking scales with it.
- **Spawning (`NpcSpawner.populate(world, layout, clear_column)`):** called by `worldgen_test.gd` after each generation. One group per `columns_per_group` (30) columns, at `GeneratedWorld.get_pickup_spots` (ground or mesa tops, never crate columns), none within `keep_clear` (8) columns of the player's start. Each group picks a definition at random and has `min_group_size`..`max_group_size` (1–3) members, started 12 px apart on the same spot (they spread out as they wander). Seeded from the world seed. `clear()` removes them; one that falls below the world is freed. Dust comes from the level's `DustPuffs`; footsteps from its `FootstepAudio`, on screen only (see `audio.md`).
- **Brain (`NpcController._read_intent`):** acts alternate with pauses (`IDLE`, `pause_time` 1–3.2 s, looking ahead). After a pause it picks by relative chance:

| Act | Chance | What it does |
|---|---|---|
| `WALK` | 5 | to a random x within `wander_radius` (320 px) of its group's home, at least `min_walk` (70 px) away and `personal_space` (46 px) from mates and their walk targets; speed `amble` 55–85% of walk speed; looks ahead; gives up after `max_walk_time` (8 s) |
| `LOOK_AROUND` | 2 | 2–4 glances of 0.7–1.6 s: up, down, ahead or behind (it turns) |
| `FIDGET` | 2.2 | 1.8–3.2 s of arm overrides eased in and out: scratch head (hand on the back of the scalp), stretch (arms up, leaning back), hands on hips, loosen arms (swinging); check belt (hands at the waist, looking down) is off behind `check_belt_enabled` |
| `HOP` | 0.7 | 1–3 short hops (jump released after 0.05–0.14 s) |
| — | — | **`HURT`** (from `take_hit`, not picked): see "Hit reactions" below |
| `SQUAT` | 0.7 | crouches 1.4–3.2 s, looking at the ground ahead; at `poop_at` (55%) of it, emits `pooped(from, ground, draw_z)`: from under the hips, landing `poop_back` (38 px × size) behind the feet |
| `CHAT` | 1.6 (needs a pausing mate within `chat_distance` 280 px, on the same level) | 2.5–5 s facing each other; the talker gestures with its near arm in bursts, the other (`LISTEN`) watches |

- **Hit (`take_hit(hit)`, `HURT`):** ends any chat, loses `hit.damage` health, knocks it back (`knock_back_by(hit.knockback_distance / size, hit.knockback_lift, 0.2–0.45 s by strength, strength)`: smaller bandits fly further), `rig.react_to_hit(...)`, `rig.flash()`. It keeps its look for 0.15 s, then turns to look at the attacker (pushed away from him, its legs backtrack: a stagger). After 1.2–2.2 s (by strength) and once the stun is over it pauses (0.6–1.4 s), still watching him, then goes back to its acts.
- **Terrain:** while walking it checks for ground a step ahead with a raycast down to `step_down` (72 px) (`test_move` from a shifted transform misses one-way mesa tops; `hit_from_inside` makes a step up count as ground). Into a wall it hops (full jump) if it can rise `step_up` (80 px) and get past; otherwise it stops. Where it was stopped is remembered as a limit (`_limits`), and later walk targets stay inside.
- `get_look_point()` returns the brain's look point, so facing and mouse look work as for the player.
- **Personal space:** NPCs are in the group `npcs`. Every 0.4 s, an idle NPC on the floor checks the nearest awake, living NPC on the same surface (within 24 px of height); closer than `crowd_distance` (30 px × size), it walks `step_aside` 40–70 px away from it (slowly; not past an edge it knows, in which case the other one moves).
- **Health and death:** `NpcDefinition.max_health` (bandits: 60). A `HealthBar` child (made in `setup`) floats (EYE_HEIGHT + 38) px × size over the feet, following the rig, at z `RIG_Z` + 60 relative to the NPC; hidden at full health, shown on each hit and faded out 4 s after the last one (0.5 s fade). 58×7 px, dark backing, red fill with a lighter top edge; lost health shows as a pale chip that drains to the new value after 0.35 s. Above it the NPC's name (13 px): one of `NpcDefinition.name_variants` picked per member (bandits: "Sad Bandit", "Glad Bandit", "Mad Bandit", "Bandit"), else `display_name`; under it its health as "49/60" (10 px). At 0 health the act becomes `DEAD`: `died(npc)` is emitted, its collision layer is cleared (no more hits), the bar fades out after 0.6 s. It goes limp at once as a ragdoll, carrying its knockback velocity (death animations are set aside: `death_animations_enabled` false, code kept). With them on, a heavy killing hit (`throw_on_heavy_kill`) still ragdolls it at once; otherwise, once the knockback is over and it is on the floor, it probes for walls (rays at chest height, `death_wall_distance` 90 px × size, solid ground at its depth) and picks a death from `Ragdoll.allowed(wall_behind, wall_ahead)` (see "Death and ragdoll"). Once the ragdoll rests it lies `corpse_time` 8 s, fades over 1.5 s and is freed. A chat partner of a dead NPC ends the chat.
- **Droppings:** `NpcSpawner` connects each NPC's `pooped` to the level's `Droppings` (`droppings.gd`) and clears it with the NPCs. A pool of `max_count` (30) sprites, made up front; when all are in use the oldest is reused. Each falls from the hips (`gravity` 1800 px/s²) onto the surface under its own center (`GroundProbe.below` from 6 px above the dropper's feet, or from the hips if that start is inside a step up; like coins, so past an edge it falls to the ground below, or onto a crate), drawn at that surface's `stand_z`, lands with a squash (`land_squash` 30%, settling over 0.18 s), random size 0.8–1.05 and flip, sunk 3 px into the ground, drawn at the dropper's depth + 5 (behind characters). After `lifetime` (120 s) it fades out over 3 s. **Steam:** for `steam_time` (25 s) after landing, while on screen, a poop gives off one faint steam puff (`DustPuffs.puff_steam`, the level's `Dust` node as `steam`) every 0.35–0.8 s from near its top, drawn just over it, weakening over the last half.

## Hit reactions

- **Knockback (`PlayerController.knock_back(push, stun_time)`):** velocity becomes the push (y < 0 lifts it off the floor; floor snapping doesn't apply while rising). While stunned it isn't steered: in the air it keeps its momentum, on the ground (and not still rising) it slides to a stop at `knockback_friction` (45%) of the ground friction, and the stun only counts down on the ground. `knock_back_by(distance, lift, stun_time, strength)` gives the knockback as a distance instead: it solves the launch speed (bisection) from the flight (gravity), the stunned slide and the normal slide after it, so on flat ground it lands within a few px of the distance.
- **Knocked-back pose:** while stunned and airborne after `knock_back_by`, the controller sets `rig.knocked` (the hit's strength) and `rig.knock_direction`. The rig eases into a pose (in 16/s, out 7/s) that replaces the raised fall arms: torso bent with the push (back when pushed away from where it faces) by `knock_lean` 0.1–0.3 rad, head by `knock_head` 0.06–0.2, both arms reaching out in front (`knock_front_arm` 1.1–1.45, `knock_back_arm` 0.9–1.3 rad, elbows `knock_elbow` 0.15–0.3), all by strength. The hit-reaction springs move the arms only 10% as much while in it. Knocked into a wall it recoils (`_check_knockback_wall`, separate from the switched-off sprint bounce): faster than `knockback_wall_min_speed` 60 px/s, it bounces back at `knockback_wall_recoil` 70% of its speed, hops up to 140 px/s if on the ground, and its body jolts (`react_to_hit` away from the wall, strength by the impact). `is_stunned()`.
- **White flash (`HumanoidRig.flash()`):** the rig's painter draws with `assets/shaders/hit_flash.gdshader` (its own `ShaderMaterial`), which mixes every part toward `flash_color` by `flash`: 85% (`flash_amount`), held a moment, faded over `flash_time` (0.15 s).
- **Body (`HumanoidRig.react_to_hit(direction, strength, point)`):** six damped springs add to the bones after everything else (`_apply_reactions`): torso and head (+ = forward), upper arms (+ = swung forward) and forearms (+ = elbow bent). Stiffness / damping ratio: torso 170 / 0.4, head 240 / 0.3 (whippy), arms 110 / 0.28, forearms 150 / 0.3; clamped (torso ±0.8, head ±1.1, arms ±2.2, forearms −0.3..1.6 rad). A hit kicks them by strength: the torso goes with the push (7 rad/s, plus a forward fold for a downward slash), the head snaps the same way (5 rad/s for a low hit up to 17 for a head-height one), the arms fling the other way (8–14), the elbows bend (5–12), and the knees give (`notify_bumped`).
- **Reacting to the environment:** for `react_time` (1.6 s, fading) after a hit, the springs also feel the body's acceleration (velocity change per tick, gravity removed while airborne so free fall isn't felt, capped at 12000 px/s²; the knockback's own tick is skipped): speeding up one way leaves the upper body and arms behind, stopping a fall or being thrown up folds the torso and nods the head. So sliding to a stop, slamming into a wall, getting airborne (the falling arms go up too) and landing all show in the body. Gains (rad/s² per px/s², forward / vertical): torso 0.018 / 0.010, head 0.026 / 0.016, arms 0.03 / 0.012.

## Death and ragdoll

`scripts/characters/ragdoll.gd` (`Ragdoll`, a `Node` added under the dying character's rig; `die(death, throw)`).

- **Deaths (`Ragdoll.Death`, set aside: bandits now ragdoll at once, see "Health and death"):** `COLLAPSE` (ragdoll at once, the knees nudged forward 70 px/s so the legs fold the right way); `FALL_BACK` / `FALL_FORWARD` (arms go limp, the rig tips around its feet the chosen way, `topple_angle` 0.4 rad × t² over `topple_time` 0.24 s, then the ragdoll carries on); `SWAY_BACK` / `SWAY_FORWARD` (limp arms, the rig rocks ±0.06 rad growing over 0.9–1.5 s with the head lolling and chest wobbling, then topples); `KNEES_FORWARD` / `KNEES_BACK` (drops to its knees over 0.28 s: thighs straight down, shins and feet back along the ground, chest a little forward, head down, the rig lowered via `rig_offset` so the lower knee touches the ground; kneels 0.35–0.7 s, then topples). The animation runs after the rig poses each tick (`HumanoidRig.posed`), on the bones' local rotations, the rig's rotation and the arm overrides. `Ragdoll.allowed(wall_behind, wall_ahead)` drops the falls (and kneeling topples) toward a wall within reach; collapse is always allowed.
- **Ragdoll:** Verlet points at each bone's origin and end (30 points). **The torso is rigid:** its 8 points (hip and chest bones' origins and ends, and the arms' and legs' attachment points; the head is a limb, hanging from the neck) are fitted back to their starting shape every pass (2D shape matching: the best rotation about their center), so it moves, tumbles and lands as one piece. **Limbs hang from it, one way:** sticks keep each limb bone's length and place on its parent (child origin to the parent's origin and end); where one end is a torso point only the limb point moves, so limbs follow the torso and the ground but never push it (no jitter or pops from a folded leg against the ground). Solved `iterations` (16) passes a tick (fit, sticks, limits). Joint limits, as the child's rotation in its parent's frame (rig space, facing right; mirrored for facing left): spine −2.1..−0.25 (folds forward), neck −0.6..0.8, hips −1.2..PI/2 + 0.26 (forward freely; back at most ~15° past parallel with the torso), knees −0.05..2.8 (bend back only), ankles −2.5..−0.4, elbows −2.6..0.05 (bend forward only), wrists ±0.7; shoulders `PI − 2.6`..`PI + 1.0` (down is PI: forward to ~30° short of overhead, back ~57°; a range is checked around its middle, so it may cross ±PI); the spine is inside the rigid torso, so not limited; a violated joint turns back to the nearer end of its range (around the circle), at most `limit_step` 0.06 rad per pass, the child's end and the parent's point farther from the joint turning half each (the child the whole way where that parent point is part of the torso). Gravity 2200 px/s², damping 0.996, points move at most 30 px per tick. **Limp limbs:** each tick a limb (or head) point keeps only `limb_keep` 82% of its own swing relative to the torso's average motion, so arms, legs and head get pulled down by gravity instead of wheeling round. Its starting motion is the bones' motion over the last tick of the animation, keeping only `topple_travel` 25% of the torso's sideways speed (toppling pivots on the feet; the spin stays), or the throw (the upper body 15% faster than the legs, so it tumbles).
- **Collision:** each point is a circle (6 px × size; the head's top 11, the head's origin 8.8) that moves by a ray from where it was to where it went (plus its radius): solid ground and walls, one-way shapes (crates, mesa tops) only from above, and only surfaces at the character's depth (a collider with `stand_z` metadata must match the body's z; the ground and crates have none). Hitting a surface drops the speed into it and keeps 15% (`friction`) of the slide. A point resting on the ground (a short probe down) that would slide less than `stick_slip` 1.5 px stays put (static friction, so bodies at rest don't creep). A point pushed into another solid at a corner goes back to where it was. At the start, points inside the ground (a heel the topple dipped into it) are lifted out one by one, the torso as a whole by its deepest point, so the body doesn't pop up. After each tick's collisions the torso is fitted again; a torso point it leaves in the ground lifts the torso by that much (up to 12 px, else the torso stays where it was that tick), and a torso point it leaves inside a wall keeps the torso where it was (unless the torso was already in the wall at the start of the tick: then it is free to move out). While a torso point touches the ground, the torso keeps `torso_ground_keep` 70% of its sideways speed per tick (ground friction for the piece as a whole). **Lying flat:** while touching the ground, the torso turns toward level (its hip-to-chest line horizontal, whichever way is nearer) by `flat_turn` 8% of the angle a tick, at most `flat_turn_max` 0.035 rad, about its lowest point; a turn that would leave a torso point inside something solid or dig one into the ground is undone, so a body slumped against a wall or in a corner stays slumped; if the nearer way is blocked while not slumping (sitting on crates against a cliff), it gets a spin `other_way_spin` 0.06 rad/tick and lies down the other way (that target is kept, so it doesn't flip back passing upright). It isn't at rest while still turning (more than ~3° to go), up to `max_time`. Crate tops (one-way) only count for points that were above them: a body in or on crates isn't held upright by the crate it is inside, and isn't lifted out of it. **Against a wall:** if, once on the ground, the torso is still tilted more than `slump_min_tilt` (0.6 rad) from flat and solid ground at its depth is within `slump_wall_reach` (50 px × size) of its hips on one side, and no crates (one-way shapes) are within that reach (in or on crates it lies flat across them), it turns toward leaning back against that wall instead (hip-to-chest line `slump_lean` 0.5 rad from upright, chest toward the wall), stopping where the wall stops it: it ends up sitting slumped against it. That happens after landing, so any knockback and bounce off the wall plays out first.
- **Bones:** every tick each bone (parents first) is only turned (its local rotation, mirrored like the rig), so its x axis points from where it is drawn (on its parent) to its simulated end point; only the root (`Hip`) is moved, to its origin point. So the joints always stay where the rig has them, and hands, feet and head follow the points that collide. Turns are smoothed: small ones (under ~0.02 rad, the points shivering on the ground) follow at 12% a tick, big ones at `bone_follow` 60%; the hip's move likewise. The rig is `frozen` (no posing) and the body's physics stops.
- **Calming:** once it has touched the ground for `calm_after` 0.7 s, the damping strengthens over `calm_time` 1 s from 0.996 to `calm_damping` 0.75 a tick, so its motion dies away.
- **Rest:** when no point moves more than `rest_speed` 0.8 px for `rest_ticks` 20 ticks, or 1.4 s after first touching the ground with the hips moving under 1.5 px a tick, or 2.5 s after touching it (`rest_after_landing`), or after `max_time` 4 s, it stops simulating and emits `settled`.

## Not built yet

Arms aiming a gun at the cursor (swords and shields do, see `combat.md`), dismemberment, NPC combat (hostility, being hit, fighting back), dropping through one-way mesas, a crosshair cursor, gear from loot (items are only set in the scene for now).

## Dust puffs

`scripts/effects/dust_puffs.gd` (`DustPuffs`, node `Dust` in the test level; `worldgen_test.gd` calls `watch(player.rig)`), with the five puffs in `assets/effects/smoke_puff_0` … `4`. Pooled `Sprite2D`s in a neutral gray tint (0.62, 0.62, 0.61).

- **Footsteps:** walking makes 0–1 puffs per step, running 1–3. Opacity 0.15 → 0.28 and scale 0.36 → 0.52 from walking to running.
- **Landing:** 3–7 puffs by impact, spreading left and right (up to 80 px/s), opacity 0.18–0.32, scale 0.4–0.62.
- **Randomness:** each puff gets opacity × 0.5–1.25, size × 0.7–1.35, a random texture, flip and slight tilt, a width/height ratio of 1.2–1.8 (flattened, hugging the ground), and up to 14 px of sideways scatter.
- **Steam (`puff_steam(at, z, strength)`):** the same puffs as faint steam: pale cool tint (0.86, 0.88, 0.9), opacity 0.18–0.3 × strength, scale 0.13–0.2, narrow (width/height 0.55–0.85), never in front of the character, rising 16–30 px/s (slowing a little) with a ±7 px/s sway, growing to 2.6× and fading over 1.3–2.3 s.
- **Motion:** only `ground_offset` 12% of a puff's height sits above the ground line; it barely rises (up to 6 px/s), drifts sideways a little, grows to 1.5× and fades out over 0.5–1.1 s.
- **Draw order:** 70% draw just behind the character's legs, 30% in front at 60% opacity, so they don't veil the legs.
