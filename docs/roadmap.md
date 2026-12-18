# Strannik 2D — Roadmap & Status

_Status tracking. Agents may tick items and add progress notes as work lands. Adding, removing or reprioritizing milestone items is a design change: propose it and wait for the user's approval._

## Proof of concept: procedural platform world (in progress, before Milestone 0)

- [x] Seeded platform terrain from the test tileset (cliffs, gaps, crates, one-way mesas)
- [x] Bushes and trees that sway in adjustable wind
- [x] Populate with characters

_Progress note (2026-12-03): bandit NPCs (shared rig, own heads, no backpacks) appear in groups of 1–3 and wander near where they appear, pausing to look around, fidget, hop, squat and chat. Not hostile or hittable yet._

_Progress note (2026-12-02): the test character (player) runs, jumps and looks around in the generated world; enemies not yet._

_Progress note (2026-12-01): day/night cycle added early (blended skies, sun, stars, world tint, time controls). Also covers part of Milestone 1's "atmospheric lighting and a day/night cycle"._

## Milestone 0: Prove the limb rig (do this first after the proof of concept)

The limb-based character with gear layering is the riskiest new piece. Prove it before building on it.

- [x] Paint (or block out with placeholder shapes) one humanoid as separate limb sprites
- [x] Rig it with Skeleton2D / Bone2D; idle, run and jump animations
- [ ] Arms and head rotate toward the cursor on top of the run/jump animation (360° aim)
  - _Progress note (2026-12-02): head and chest follow the cursor; arms wait for a weapon._
- [x] Facing flips left/right toward the cursor
- [x] Equip and unequip one overlay gear piece (e.g. a helmet or chest plate) from data
- [ ] Ragdoll the rig on death, and sever one limb
  - _Progress note (2026-12-04): ragdoll done: bandits die as a physics ragdoll (own XPBD solver, all tunables in `RagdollSettings`), checked by a 150-scenario bench (147 pass). Severing exists in the ragdoll (`PhysicsRagdoll.sever`) but nothing calls it yet (no limb cut, no blood)._

## Milestone 1: Vertical slice

Prove it's fun:

- [ ] Player controller (run, jump, basic platforming, dodge)
- [ ] Basic jetpack with limited fuel
- [ ] Aiming and shooting (one hitscan weapon, one projectile weapon)
- [ ] One melee attack
  - _Progress note (2026-12-02): sword drawn from the backpack, quick and heavy swings toward the cursor, shield blocking; no hit detection or damage yet._
- [ ] Pooled projectile system
- [ ] Two or three enemy types with a simple state machine (start with Stalkers: gunners and sword-wielders)
- [ ] Health, damage, death and respawn (with gore: blood that sticks to surfaces, gibs, dismemberment + gore toggle)
  - _Progress note (2026-12-05): melee hits bleed: blood drops, a brief splat, stains on the ground and walls that dry and fade, a red haze over heavy fighting, enemies bloodier as they lose health, the player bloodier the more he fights (fading out of combat). No gibs, dismemberment effects or gore toggle yet (`tech/gore.md`)._
  - _Progress note (2026-12-18): no regeneration; the player heals from food over time (berries: +10, then 1/s for 10 min, shown under the level bar), hearts and level-ups (`tech/characters.md`)._
- [ ] Hit feedback: flash, damage numbers, screen shake + zoom punch
- [ ] Loot drops from a data-driven loot table (2–3 rarities), including one visible gear piece
- [ ] One small handcrafted level with parallax layers, atmospheric lighting and a day/night cycle
- [ ] One scripted horror moment
- [ ] One shrine with pray/offer and destroy interactions, affecting a single god's favor/wrath
- [ ] Basic save/load

## Later milestones (TBD)

- Prototype region generation and seamless streaming between two areas (see `design/world.md`).
- Destructible terrain/objects.
- Debug/tuning tools (console or cheat menu: spawn enemies, set faction standing, give items, change time of day and game speed).
