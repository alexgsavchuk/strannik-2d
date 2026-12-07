# Tech — Combat: quick belt, melee swings, blocking

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/combat.md`._

**Status (2026-12-04):** prototype. The player draws a sword and a buckler from the backpack, swings (quick or heavy) and blocks. Swings hit characters (bandits): damage, knockback, hit reactions, impact burst, damage numbers; bandits have health bars and die (placeholder death, see `characters.md`).

**Try it:** run `scenes/levels/worldgen_test.tscn` (F6). 1 draws or puts away the sword, 2 the shield. Click the left mouse button for a quick swing; hold it to wind up, and release for a heavy swing. Hold the right mouse button to block.

## Pieces

| File | Role |
|---|---|
| `scripts/combat/hand_item.gd` | `HandItem` resource: anything carried in a hand and kept on the quick belt. `hand` (MAIN = right, OFF = left), sprite placement on the hand bone, carry pose, `carry_arm_swing` |
| `scripts/combat/melee_weapon.gd` | `MeleeWeapon` (a `HandItem`): wind-up and strike poses, timings, base damage and its multipliers, hit strength and knockback for quick and heavy swings |
| `scripts/combat/shield.gd` | `Shield` (a `HandItem`): block texture and placement, block pose |
| `resources/combat/sword_test.tres`, `buckler.tres` | The test sword (main hand) and buckler (off hand) |
| `assets/weapons/` | `blade_test.png`, `buckler_hold.png` (inside, carried), `buckler_use.png` (face, blocking), from the old 2020 art |
| `scripts/combat/melee_hit.gd` | `MeleeHit`: one hit (point, direction, strength 0..1, knockback distance and lift, heavy, damage, attacker; `blocked`, set by the target) |
| `scripts/effects/damage_numbers.gd` | `DamageNumbers` (node `DamageNumbers` in the test level): red floating damage numbers, light blue XP popups |
| `scripts/ui/health_bar.gd` | `HealthBar`: the small bar over a hurt NPC's head |
| `scripts/effects/impact_effects.gd`, `assets/effects/bullet_impact.png`, `impact_streak.png` | `ImpactEffects` (node `Impacts` in the test level): the burst where a hit lands |
| `scripts/combat/swing_trail.gd` | `SwingTrail`: the fading trail behind a swung blade, built along its real path. Node `SwingTrail` under the rig, made by `PlayerCombat` |
| `assets/effects/swing_trail.png`, `swing_trail_arc.png` | Trail strip (256×64: head → tail, inner → outer edge), unwrapped from the painted arc `swing_trail_arc.png` (a 137° ring, radii 70–147 px) |
| `scripts/combat/player_combat.gd` | `PlayerCombat`: quick belt, drawing and stowing, swings, blocking. Node `Combat` in `player.tscn` and `npc.tscn` (there driven by the NPC's brain, see "Enemy fighting") |

## Quick belt

- `PlayerCombat.quick_belt`: index 0 is key 1 … index 9 is key 0. Since 2026-12-07 the player's is set by `PlayerInventory` from its quick belt items (4 slots, empty at the start: the sword and buckler start in the backpack and are drawn when put on the belt; shown on the HUD's quick bar, see `hud.md`), not in the scene. `use_slot(i)` does what the key does (the quick bar's clicks); `is_held(item)`.
- Pressing a slot draws its item into its hand. Pressing it again puts it away. Pressing a different item for a hand that's busy puts the current one away, then draws the new one.
- A main-hand item and an off-hand item can be out at the same time (sword and shield).
- The hand is busy while drawing or stowing, and the main hand can't swap mid-swing.

## Drawing and stowing

- Over `draw_time` (0.5 s), the arm sweeps forward and up over the head, reaching back into the top of the backpack (`reach_pose` (3.5, 0.9, 0.3)), then comes forward over the head to the item's carry pose. An empty hand starts from, and stowing ends at, `hang_pose`, so the arm always travels over the head, never down behind the back.
- The item appears, or vanishes, at `reach_share` (45%), while the hand is in the pack. While near the pack, it draws at z 62, behind the backpack (z 65), so it looks pulled out of it.
- Signals: `item_drawn`, `item_stowed`, and `item_swapped(item, drawn)` at the moment the hand reaches the pack in a draw or stow (the item appears or vanishes). The test level plays the HUD's item sound on it (`GameHud.play_item_sound()`, see `audio.md` "Items").

## Arm poses

- `PlayerCombat` poses arms through `HumanoidRig.set_arm_override(side, shoulder, elbow, wrist, weight)`. Main hand → the rig's `Front` arm, off hand → `Back`.
- Poses are `Vector3(shoulder, elbow, wrist)` in radians.
  - **Shoulder:** 0 = hanging down, + swung forward. "Relative to the aim" means added to PI/2 − aim, which points the arm at the cursor.
  - **Elbow:** + bends the forearm forward and up.
  - **Wrist:** + tips the blade back, − rolls it forward and down.
- The rig applies overrides after the animation and mouse look, so they sit on top of walking, running and jumping. `HumanoidRig.torso_offset` adds chest lean.
- **Carrying:** the item's `carry_pose`, tilted 30% toward the aim. The sword hangs at his side, hand a little behind the hip, arm pulled back with the elbow bent, blade angled down and forward (−0.65, 0.95, −0.95). Moving adds `carry_move_offset` (half walking, all running; from `HumanoidRig.get_motion()`): the sword's (−0.3, 0.25, 0) pulls the arm further back and bends it more, keeping the blade's angle; the buckler is held low in front (0.35, 1.0, 0), at 1.25× scale. It's blended over the animated arm with weight 1 − `carry_arm_swing`: the sword keeps 30% of the arm swing, the buckler 35%.
- **Falling while carrying:** the carry override's weight drops by `PlayerCombat.carry_fall_release` (0.8) × `HumanoidRig.get_fall_arms(side)`, so the carrying arm rises as he falls (an empty arm is already up from take-off).
- `Combat` sits before `Rig` in the player scene, so its poses apply on the same physics tick.

## Swings (`MeleeWeapon`)

| Phase | Quick (click) | Heavy (hold past `hold_threshold` 0.18 s) |
|---|---|---|
| Wind-up | while held, the arm rises continuously toward `heavy_windup_pose` (2.3, 0.8, −0.5: arm high and back, blade angled back and down behind the head), reaching it at `heavy_charge_time` 0.55 s, easing out at the top; the chest leans back with it, up to −0.14 | same wind-up, held past `hold_threshold` |
| Release | `quick_prep_time` 0.06 s to `quick_windup_pose` (1.3, 1.0, 0.5), then strike | strike straight from wherever the wind-up got to |
| Strike | to `quick_strike_pose` (−1.05, 0.2, −1.0) in 0.11 s; lean 0.1 | to `heavy_strike_pose` (−1.3, 0.15, −1.0) in 0.17 s; lean 0.3 |
| Recover | back to carry in 0.2 s | 0.35 s |

- **Underhand quick swings** (since 2026-12-07): a quick swing released within `chain_window` 0.5 s of the last quick swing ending is underhand with `underhand_chance` 50%, never two in a row (`PlayerCombat._underhand`, decided on release; `_last_quick_end`, `_last_underhand`): prep to `underhand_windup_pose` (−1.9, 0.4, −2.1: arm low and back, the blade trailing down behind), strike up to `underhand_strike_pose` (1.0, 0.3, 0.8: ending high over the shoulder). Timing, damage, trail and hits are a quick swing's. NPCs get it too when they chain (rarely, with their attack gaps). Tested: mashing quick attacks every 0.3 s for 10 s gave 12 underhand of 34.
- The wind-up starts on press and is one continuous motion (no plateau between quick and heavy). Strikes start at full speed and ease into the follow-through (ease-out cubic), so they snap.
- Arcs are centered on the aim, so swings follow the cursor up and down. Releasing emits `swing_started(weapon, heavy)`; the test level uses it for the camera's zoom pop, the swing sound (`CombatAudio.play_swing`, see `audio.md`) and to keep the combat music going. `get_windup()` (0..1 while winding up) drives the camera's slow ease-out.
- **Trail:** during a swing, `PlayerCombat` samples the blade after each pose (`posed`): pivot = the front upper-arm bone, grip = the hand bone, tip = the end of the held sprite's long axis farther from the grip, all in rig space. `SwingTrail` keeps the last `trail_time` (0.1 s) of samples and draws a strip of quads (`draw_primitive`) between them, joined along arcs around the pivot (0.05 rad steps; swings move up to ~1 rad a tick), from `trail_inner` (30% from hand to tip) out to the tip. Texture x = age share (0 = the blade now, bright; 1 = tail), y = inner to outer. So it fits any swing's reach and arc (quick ~110°, heavy ~170°). Per swing, width, reach and strength vary randomly by `trail_jitter` (15%). `trail_color` white at alpha 0.34. When the swing ends it stops sampling and the tail catches up with the head over 0.1 s. It sits at the weapon's z − 1 inside the rig (moves and flips with him); the rig's `RigPainter` draws it in that place among the limbs, through `SwingTrail.paint(canvas)`, so the trail doesn't draw itself. All in `MeleeWeapon`'s Trail group; no texture = no trail.
- An attack pressed up to 0.25 s early (`attack_buffer_time`) still happens, so fast clicking chains swings. A new swing can start once 35% of the recovery has passed.

## Hits

- **Detection:** while a swing is in its `SWING` phase, each tick after the rig poses (`_sweep_hits`, beside the trail sampling) `PlayerCombat` takes the area the blade swept since the last tick (convex hull of the grip and tip then and now, global) and queries it (`intersect_shape`, `hit_mask` = layer 2, characters; the owner excluded). Bodies there with a `take_hit(hit)` method are hit, each once per swing. A hit only counts where the blade meets the target in front of the attacker (so the start of the arc, over his head, doesn't hit someone standing behind or inside him).
- **The hit (`_make_hit`):** `point` = where the blade passes nearest the target's middle line (feet −20 to −150 px, scaled by its size), moved out to its surface (16 px × size). Direction: away from the attacker (his facing, for a target within 20 px of him), tilted by the blade's motion (±0.8). Strength: `quick_hit_strength` 0.4; heavy `heavy_hit_strength` 0.7–1.0 by the wind-up reached. Knockback is a distance on flat ground (flight plus slide, for a target of the player's size): `quick_knockback` 0.5 tiles, `heavy_knockback` 1.2–2.0 tiles by the wind-up (`TILE_SIZE` 64 px), launched upward at `knockback_lift` 0.45 of the sideways speed; a downward slash lifts up to 40% less. All in `MeleeWeapon`'s Hits group.
- **Damage (`MeleeWeapon` Damage group):** `base_damage` (the test sword: 10) × `quick_damage_scale` 1.0, or × `heavy_damage_scale` 1.6–2.5 by the wind-up; varied randomly by ±`damage_variance` (10%) and rounded to whole points (at least 1). So the sword deals 9–11 quick and up to 23–28 fully wound up.
- `target.take_hit(hit)` is called, then `hit_landed(target, hit)` is emitted. The test level spawns the impact burst, a cloud of dust off the body (`DustPuffs.puff_hit`, see `characters.md` "Dust puffs"), blood (drops, a splat, stains where it lands, the battle haze and blood on the player; see `gore.md`), a splat (`CombatAudio.play_hit`) and a damage number (10 px above the point) on it, starts or keeps up the combat music (`MusicDirector.notify_hit`, see `audio.md`), and pops the camera on every hit like a swing does (`zoom_pop(pop_quick_share)` for a quick hit, `zoom_pop(strength)` for a heavy one). During a swing `PlayerCombat` also emits `blade_swept(grip, tip, tip_motion)` each tick (bushes wobble from it). What a hit does to a body (health, knockback, reactions, death) is in `characters.md` ("Hit reactions", NPC `HURT`, "Health and death").

## Damage numbers (`DamageNumbers.spawn(at, amount, heavy, direction)`)

One `Node2D` draws all of them (`draw_string_outline` + `draw_string`, the default theme font), z 4000 absolute (over everything in the world). Text "−25" (a real minus sign). Red (0.92, 0.12, 0.08) with a dark outline (4 px); font size 15, heavy 17, in screen px whatever the camera zoom (drawn scaled by 1/zoom: the same size as the tooltip's "Click to ..." line); pops in at 130% size and settles over the first 12% of its life. Thrown off the hit point like the impact sparks: 75% back toward the attacker (against the hit direction), 25% along it, at 70–170 px/s sideways and 260–360 px/s up, falling with 1100 px/s² gravity; fades from 50% of its 0.85 s life. Spawned 10 px above the hit point. At most 32 at once (the oldest dropped).

**XP popups (`spawn_xp(at, amount)`):** "+25 XP" in the same node, font size `xp_font_size` 17 (a heavy hit's; it pops in at 130% like them), light blue `xp_color` (0.55, 0.82, 1) with a dark blue outline. The test level spawns one at a dead NPC's torso bone (`_on_npc_died`, when its definition's `xp` > 0). It rises straight up at `xp_rise_speed` 150 px/s (120 until 2026-12-07), easing to 25% of that, fades in over the first 8% and out from 55% of its 1.4 s life; no gravity.

## Impact effects (`ImpactEffects.spawn(at, direction, strength, draw_z)`)

Pooled: `max_sprites` (160) `Sprite2D`s and `max_lights` (4) `PointLight2D`s made up front, reused oldest-first. Normal blending (additive washed out to white over the bright sky). Drawn at the target's depth + `z_above` (200), in front of it. Streaks and dots mostly fly back toward the attacker (out of the struck body): each picks the reverse of the hit direction, or (`along_hit_share` 25%) the hit direction itself. Everything scales with strength:
- **Glow:** the gaussian texture (`Pickup.gaussian_texture()`), orange (1, 0.58, 0.18) at 60%, radius 40–85 px, blooming out and fading over 0.29 s; plus a brief orange light (energy 0.6–1.6, radius 170 px) fading with it.
- **Flash:** `bullet_impact.png` (256 px), 30–55% size, random angle and slight spin, warm white, popping open and gone in 0.17 s.
- **Streaks:** `impact_streak.png` (56×8), 5–16, flying at 700–1600 px/s within ±1.2 rad of their side's direction, slowing fast (drag 9/s), stretched by speed and thinning, gone in 0.08–0.18 s.
- **Dots:** the coin sparks' `particle_spark_small.png`, white (untinted), 1–4, scale 0.5–0.85, 150–520 px/s arcing up and out to their side (±0.7 rad), falling with gravity (1500 px/s²), 0.26–0.58 s; stretched along their flight by at most 30%.

## Blocking

- Hold block: the arm raises toward the cursor in 0.08 s (`block_pose` (−0.75, 1.2, 0), relative to the aim: upper arm down and forward, forearm up, so the shield sits in front of the chest). The shield swaps to its face texture (`buckler_use`) and stands in front of the character, **tilted toward the aim** rather than following the hand's angle: upright when aiming level, its face turned up or down as he aims up or down. After the rig poses (`HumanoidRig.posed` signal), `PlayerCombat` sets it to `block_position` (6, 4) from the hand in rig space, rotation `block_rotation_degrees` 0 plus the aim angle × `block_aim_tilt` 0.8 (clamped to ±`block_max_tilt_degrees` 55°), scale (0.78, 1.5) (narrow, as seen edge-on), at z 125. Releasing lowers it.
- Only a shield blocks. Without one (sword only, or empty hands) the block button does nothing: the sword stays where it is and attacks work as usual.
- While blocking or winding up a heavy swing, `is_slowing()` is true and the player can't run (walk speed).
- **Stopping blows (since 2026-12-07):** a target's `take_hit` asks `blocks_from(attacker position)`: true while the shield is up (`is_blocking()`, `_block` > 0.5) and the attacker is on the side it faces. Then (`PlayerController._block_hit`) the hit is marked `blocked`, its point moves to the shield (`get_shield_point()`), and the blocker is pushed back `block_knockback_scale` 35% of the blow's knockback (a quarter of its lift, 0.1 s stun) and jolted (`react_to_hit` at `block_jolt_scale` 35% strength). No damage, no flash, no blood. The player blocks enemies' blows; shield-carrying NPCs block his.
- **Guard break:** a heavy blow on a raised shield is still blocked (no damage) but sets `guard_broken`: `PlayerCombat.break_guard()` drops the shield at once and keeps it down for the blocker's `_guard_break_time()` (`is_guard_broken()`): the player `guard_break_time` 0.8 s, an NPC its definition's `guard_break_recover` (bandits 2 s), a wind-up in progress is broken off, and the blocker is shoved `guard_break_knockback_scale` 65% of the blow's knockback (half its lift, `guard_break_stun` 0.3 s, knocked pose at 60% of its strength) and jolted at `guard_break_jolt_scale` 80%. An NPC whose guard breaks also jolts hard (`react_to_hit` at 1.2 on top), and once the shove is over reels back for `guard_break_reel` 0.7 s (backing off at 90% easing to 40%, leaning back up to 0.32 rad, no blocking or attacking; next attack at least reel + 0.4 s away). The level's `_on_blow_blocked` then uses the full impact burst, more dust and a heavy hit's camera pop.

## Being hit (the player)

`PlayerController.take_hit(hit)` (NpcController overrides it with health and death): a blocked blow as above; otherwise knocked back `hit_knockback_scale` 70% of the blow's distance (stun 0.15–0.35 s by strength), `rig.react_to_hit`, `rig.flash()`, and a wind-up of his (quick or charged, not a swing already out) is broken off (`PlayerCombat.interrupt_windup()`). Emits `hit_taken(hit)` either way. **`interrupt_windup()`** (since 2026-12-07, so a blow never stops him hitting back): only a charging heavy wind-up (`WINDUP` held past the weapon's `hold_threshold`) is broken off; a quick click (`PREP`, or a wind-up not held that long) and a swing under way carry on. After breaking one off, `_attack_time` is set to 35% of the recovery, so a new swing can start at once (the arm still eases back), and if attack is still held the attack buffer is set, so a new wind-up begins by itself. Tested: hit mid-prep, the quick swing still came out; hit while charging (0.4 s), the charge broke off, a new wind-up began the next tick with the button still held, and releasing gave a heavy swing. No health or damage yet. The attacking NPC's `Combat` emits `hit_landed`, which the spawner relays (`npc_hit_landed`) to the level's `_on_hit_landed`: the same impact burst, dust, blood, haze, splat and grunt as his blows on enemies; no damage number (the player has no `health`), no kill cam (only for the player's kills). A blocked blow (either way) goes to `_on_blow_blocked` instead: the impact burst at 60% strength from the shield, a little dust, `CombatAudio.play_block`, a small camera pop (60% of a quick hit's).

## Enemy fighting

NPCs fight with the same `PlayerCombat` as the player (node `Combat` in `npc.tscn`, before `Rig`; `use_input` false, `ignore_group` &"npcs" so their swings pass through other NPCs). The brain drives it through `attack_held`, `block_held`, `press_attack()`, `draw(item)` / `stow(hand)` (animated, from the back), `cancel_attack()`; and reads `is_attacking()`, `is_charging()`, `is_busy()`, `is_blocking()`. The node only clears arm overrides and the chest lean it set itself, so an NPC's fidgets still pose its arms while it holds nothing. The brain itself: `characters.md` "NPCs", Fighting.

## Dropped weapons (`FallingGear`)

`scripts/effects/falling_gear.gd`, made by the test level in `_ready` (node `FallingGear`, with the level's `Dust` and `Footsteps`). When an NPC dies (`_on_npc_died` → `_drop_held`), its `Combat` node lets go of what it holds (`PlayerCombat.release_held()`: the hands are emptied at once; each item comes back with its texture, global transform and absolute z). Each is thrown away from the player at `drop_side_speed` 80–260 px/s (± 60) and `drop_up_speed` 280–480 px/s up, spinning `drop_spin` 5–11 rad/s either way (level exports). A pool of `max_count` 12 sprites (oldest reused); `gravity` 2200 px/s²; glances off walls (keeps `bounce_keep` 55% of its sideways speed, reversed); lands on the surface below (`GroundProbe.below`, its rotated half-height above it plus `lie_height` 1 px), bouncing back up with `bounce` 38% of the landing speed and keeping 55% of its sideways speed and spin; slower than `rest_speed` 110 px/s it rests and tips over (`tip_rate` 9/s) until its long side lies on the ground. Each landing over `rest_speed` puffs dust (`DustPuffs.puff_impact`, strength = speed ÷ `full_impact_speed` 900, at least 0.15, × 0.7) and thuds (`FootstepAudio.play_impact`, `impact_volume_db` −6). It starts fading `fade_delay` 0.05 s after its first landing (or `life` 1.2 s after the drop if it never lands) and is gone `fade_time` 0.3 s later (since 2026-12-07; it used to rest 1.6 s first). Drawn at the z it was held at.

## Screen blood (`ScreenBlood`)

`scripts/effects/screen_blood.gd` (a `CanvasLayer`, layer 5: over the world and the weather, under the HUD; made by the test level in `_ready`), `assets/effects/screen_blood.png` (the user's blood texture: one colour, alpha 0.5 wash with splats up to 1), `assets/shaders/screen_blood.gdshader`. When an NPC's blow lands on the player (not blocked), `flash(strength)` shows it over the whole screen (`STRETCH_KEEP_ASPECT_COVERED`, flipped at random each time): `intensity` 0.3 (strength 0) to 0.6 (1), held `hold_time` 0.05 s, faded (smoothstep) over `fade_time` 0.4 s. The shader keeps the splats (alpha 0.5→1 mapped to 0→1) and `wash` 12% of the faint wash, draws them in `blood_color` (0.5, 0.03, 0.03) instead of the texture's salmon, and thins them toward the middle of the screen to `center_clear` 25%.

## Bloodlust (`Bloodlust`)

`scripts/effects/bloodlust.gd` (a `CanvasLayer`, layer 4: under `ScreenBlood`, over the world; made by the test level in `_ready`, cleared with a new world), `assets/effects/bloodlust.png` (the user's image, 1440×900: one salmon colour, alpha 0.2 wash with spots up to 1; shown as is, `STRETCH_KEEP_ASPECT_COVERED`). A level 0–1 builds as the player fights: each of his blows that lands (`add_hit(strength)`, from `_on_hit_landed` on a non-player target) adds `hit_gain` 0.05–0.1 by strength, and every second in combat adds `combat_gain` 0.02. Combat lasts `combat_timeout` 4 s past the last blow landed, taken or blocked (`notify_combat()`). Out of combat it holds `linger` 2.5 s, then falls by `fade_rate` 0.12 a second (about 8 s from full). What's shown follows the level (`follow_rate` 3/s), smoothstepped, at up to `max_alpha` 0.85, with a slow pulse (`pulse` 8% at 2.2 rad/s). Tested: a hit every 0.7 s gave level 0.46 at 3 s and full at 9 s.

## Input actions

Added to `InputDefaults`: `quick_slot_1` … `quick_slot_10` (keys 1–9, 0), `attack` (left mouse), `block` (right mouse). Slot keys and attack presses are read in `_unhandled_input`, so clicks on HUD panels don't swing.

## Kill cam (`KillCam`)

**Disabled** (`enabled` false since 2026-12-06; the code is kept): `on_kill` does nothing until it is switched back on.

`scripts/combat/kill_cam.gd`, node `KillCam` in the test level (`camera`, `haze` set). The level's `_on_hit_landed` calls `on_kill(point, true)` when a heavy (charged) hit leaves the target at 0 health.
- **When:** the `BattleHaze` heat near the kill (`heat_near`: the hottest cloud within its merge distance) is at least `min_heat` 4 (the haze shows from 3: about 4–7 blows there), then with `chance` 50%, at most once per `cooldown` 12 s (real time).
- **What:** over `ease_in` 0.35 s the game eases (smoothstep) down to `slow_scale` 0.5 (`Engine.time_scale`) while the camera showcases the hit point (`FollowCamera.set_showcase`: up to 22% closer, pulled 40% toward it); it holds `hold` 1 s, then over `ease_out` 0.8 s zooms back out and eases back to full speed.
- **Timing:** in real seconds (`Time.get_ticks_usec`), not the slowed delta; `process_mode` is ALWAYS. Leaving the tree mid-showcase restores time scale 1. Audio isn't slowed.

## Not built yet

Player health and death, screen shake, gibs and dismemberment effects, stamina, guns on the quick belt, a quick-belt HUD, a proper shield-block sound.
