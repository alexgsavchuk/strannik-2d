# Tech — Combat: quick belt, melee swings, blocking

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/combat.md`._

**Status (2026-12-02):** prototype. The player draws a sword and a buckler from the backpack, swings (quick or heavy) and blocks. Swings don't hit anything yet: there are no enemies, hitboxes or damage.

**Try it:** run `scenes/levels/worldgen_test.tscn` (F6). 1 draws or puts away the sword, 2 the shield. Click the left mouse button for a quick swing; hold it to wind up, and release for a heavy swing. Hold the right mouse button to block.

## Pieces

| File | Role |
|---|---|
| `scripts/combat/hand_item.gd` | `HandItem` resource: anything carried in a hand and kept on the quick belt. `hand` (MAIN = right, OFF = left), sprite placement on the hand bone, carry pose, `carry_arm_swing` |
| `scripts/combat/melee_weapon.gd` | `MeleeWeapon` (a `HandItem`): wind-up and strike poses, timings and placeholder damage for quick and heavy swings |
| `scripts/combat/shield.gd` | `Shield` (a `HandItem`): block texture and placement, block pose |
| `resources/combat/sword_test.tres`, `buckler.tres` | The test sword (main hand) and buckler (off hand) |
| `assets/weapons/` | `blade_test.png`, `buckler_hold.png` (inside, carried), `buckler_use.png` (face, blocking), from the old 2020 art |
| `scripts/combat/player_combat.gd` | `PlayerCombat`: quick belt, drawing and stowing, swings, blocking. Node `Combat` in `player.tscn` |

## Quick belt

- `PlayerCombat.quick_belt`: index 0 is key 1 … index 9 is key 0. The test player has the sword in slot 1 and the buckler in slot 2.
- Pressing a slot draws its item into its hand. Pressing it again puts it away. Pressing a different item for a hand that's busy puts the current one away, then draws the new one.
- A main-hand item and an off-hand item can be out at the same time (sword and shield).
- The hand is busy while drawing or stowing, and the main hand can't swap mid-swing.

## Drawing and stowing

- Over `draw_time` (0.5 s), the arm sweeps forward and up over the head, reaching back into the top of the backpack (`reach_pose` (3.5, 0.9, 0.3)), then comes forward over the head to the item's carry pose. An empty hand starts from, and stowing ends at, `hang_pose`, so the arm always travels over the head, never down behind the back.
- The item appears, or vanishes, at `reach_share` (45%), while the hand is in the pack. While near the pack, it draws at z 62, behind the backpack (z 65), so it looks pulled out of it.
- Signals: `item_drawn`, `item_stowed`.

## Arm poses

- `PlayerCombat` poses arms through `HumanoidRig.set_arm_override(side, shoulder, elbow, wrist, weight)`. Main hand → the rig's `Front` arm, off hand → `Back`.
- Poses are `Vector3(shoulder, elbow, wrist)` in radians.
  - **Shoulder:** 0 = hanging down, + swung forward. "Relative to the aim" means added to PI/2 − aim, which points the arm at the cursor.
  - **Elbow:** + bends the forearm forward and up.
  - **Wrist:** + tips the blade back, − rolls it forward and down.
- The rig applies overrides after the animation and mouse look, so they sit on top of walking, running and jumping. `HumanoidRig.torso_offset` adds chest lean.
- **Carrying:** the item's `carry_pose`, tilted 30% toward the aim. The sword hangs at his side, hand a little behind the hip, blade angled down and forward (−0.2, 0.5, −0.95), clear of the ground through the walk; the buckler is held low in front (0.35, 1.0, 0), at 1.25× scale. It's blended over the animated arm with weight 1 − `carry_arm_swing`: the sword keeps 30% of the arm swing, the buckler 35%.
- `Combat` sits before `Rig` in the player scene, so its poses apply on the same physics tick.

## Swings (`MeleeWeapon`)

| Phase | Quick (click) | Heavy (hold past `hold_threshold` 0.18 s) |
|---|---|---|
| Wind-up | while held, the arm rises continuously toward `heavy_windup_pose` (2.3, 0.8, −0.5: arm high and back, blade angled back and down behind the head), reaching it at `heavy_charge_time` 0.55 s, easing out at the top; the chest leans back with it, up to −0.14 | same wind-up, held past `hold_threshold` |
| Release | `quick_prep_time` 0.06 s to `quick_windup_pose` (1.3, 1.0, 0.5), then strike | strike straight from wherever the wind-up got to |
| Strike | to `quick_strike_pose` (−1.05, 0.2, −1.0) in 0.11 s; lean 0.1 | to `heavy_strike_pose` (−1.3, 0.15, −1.0) in 0.17 s; lean 0.3 |
| Recover | back to carry in 0.2 s | 0.35 s |

- The wind-up starts on press and is one continuous motion (no plateau between quick and heavy). Strikes start at full speed and ease into the follow-through (ease-out cubic), so they snap.
- Arcs are centered on the aim, so swings follow the cursor up and down. Releasing emits `swing_started(weapon, heavy)`, the hook for hit detection and sound later; the test level uses it for the camera's zoom pop. `get_windup()` (0..1 while winding up) drives the camera's slow ease-out.
- An attack pressed up to 0.25 s early (`attack_buffer_time`) still happens, so fast clicking chains swings. A new swing can start once 35% of the recovery has passed.

## Blocking

- Hold block: the arm raises toward the cursor in 0.08 s (`block_pose` (−0.75, 1.2, 0), relative to the aim: upper arm down and forward, forearm up, so the shield sits in front of the chest). The shield swaps to its face texture (`buckler_use`) and stands in front of the character, **tilted toward the aim** rather than following the hand's angle: upright when aiming level, its face turned up or down as he aims up or down. After the rig poses (`HumanoidRig.posed` signal), `PlayerCombat` sets it to `block_position` (6, 4) from the hand in rig space, rotation `block_rotation_degrees` 0 plus the aim angle × `block_aim_tilt` 0.8 (clamped to ±`block_max_tilt_degrees` 55°), scale (0.78, 1.5) (narrow, as seen edge-on), at z 125. Releasing lowers it.
- Only a shield blocks. Without one (sword only, or empty hands) the block button does nothing: the sword stays where it is and attacks work as usual.
- While blocking or winding up a heavy swing, `is_slowing()` is true and the player can't run (walk speed).

## Input actions

Added to `InputDefaults`: `quick_slot_1` … `quick_slot_10` (keys 1–9, 0), `attack` (left mouse), `block` (right mouse). Slot keys and attack presses are read in `_unhandled_input`, so clicks on HUD panels don't swing.

## Not built yet

Hit detection and damage, enemies to hit, sounds, swing trails, stamina, a shield actually stopping attacks, guns on the quick belt, a quick-belt HUD.
