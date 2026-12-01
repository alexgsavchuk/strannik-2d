# Strannik 2D — Roadmap & Status

_Status tracking. Agents may tick items and add progress notes as work lands. Adding, removing or reprioritizing milestone items is a design change: propose it and wait for the user's approval._

## Milestone 0: Prove the limb rig (do this first)

The limb-based character with gear layering is the riskiest new piece. Prove it before building on it.

- [ ] Paint (or block out with placeholder shapes) one humanoid as separate limb sprites
- [ ] Rig it with Skeleton2D / Bone2D; idle, run and jump animations
- [ ] Arms and head rotate toward the cursor on top of the run/jump animation (360° aim)
- [ ] Facing flips left/right toward the cursor
- [ ] Equip and unequip one overlay gear piece (e.g. a helmet or chest plate) from data
- [ ] Ragdoll the rig on death, and sever one limb

## Milestone 1: Vertical slice

Prove it's fun:

- [ ] Player controller (run, jump, basic platforming, dodge)
- [ ] Basic jetpack with limited fuel
- [ ] Aiming and shooting (one hitscan weapon, one projectile weapon)
- [ ] One melee attack
- [ ] Pooled projectile system
- [ ] Two or three enemy types with a simple state machine (start with Stalkers: gunners and sword-wielders)
- [ ] Health, damage, death and respawn (with gore: blood that sticks to surfaces, gibs, dismemberment + gore toggle)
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
