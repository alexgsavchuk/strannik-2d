# Strannik 2D — Combat, Movement & Camera

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

## 1. Camera & view (decided)

- **Side-scrolling** view of a single play plane, with parallax layers in front and behind (see `overview.md`, 2.5D).
- The camera follows the player with some **look-ahead toward the cursor**, so the player sees more in the direction they aim. **TBD:** how far; whether a hold-to-look-further key exists.
- **Foreground occluders:** foreground parallax layers that would hide the player fade to semi-transparent (carried over from the 3D rule that props blocking the view fade).

## 2. Aiming (decided)

- **Free 360° mouse aim:** the Strannik's arms (and head) rotate toward the cursor; guns fire toward the cursor.
- A crosshair cursor replaces the system mouse pointer.
- **TBD:** how controller aiming will work later (right stick).

## 3. Interaction (decided, adapted)

Hovering the cursor over a nearby interactable (or standing next to it) highlights it with a white outline and shows its name as a tooltip above it. Corpses can be inspected the same way.

## 4. Input (decided)

Mouse and keyboard first; controller support later. All input goes through input actions (never raw key checks) so controller support can be added without rewrites.

## 5. Combat toolkit (decided)

- **Guns** — core of the bullet-storm combat; mix of traditional and early-industrial firearms.
- **Melee** — a real part of combat, not just a backup (blades, axes, etc.).
- **Shield** — potentially; blocking or deflecting projectiles. **TBD:** confirm, and whether it occupies the off-hand.
- **Folk magic** — god-granted abilities tied to the faction/favor system (`factions.md`).
- **Jetpack** — limited fuel; for horizontal and vertical traversal and in combat.

**Weapon slots (carried over for now):** weapons sit on number keys (1 = sword, 2 = pistol); pressing a key equips that weapon, pressing it again unequips. One weapon in hand at a time.

**TBD:** How many weapon slots; whether melee and guns can be used without swapping (e.g. a quick melee key); what a gun + melee + shield loadout looks like on the controls; how melee aims (toward the cursor, or the facing direction); jetpack flavor (e.g. steam/diesel early-industrial tech fits the setting), fuel refill rules, upgrades.

## 6. Platforming (decided: the game is a 2D platformer)

Movement and traversal are a core part of play, not just getting from fight to fight.

**TBD:** Move set (jump, double jump, wall jump, ledge grab, climbing, crouch, slide, dodge roll?); how the jetpack fits with jumping; one-way platforms and ladders; fall damage; how platforming challenges appear in a semi-random world (handcrafted set pieces vs. generated terrain).

## 7. Combat feel (decided: intense, impactful, visceral)

Every shot and hit should feel heavy and consequential.

**Decided feedback:**
- **Screen shake plus zoom punch** (decided 2026-12-01): light screen shake on shots and hits, and a brief camera zoom punch on big hits.
- Damaged enemies flash white and show a red floating damage number; damage varies a little per hit.
- Bullets kick up debris and dust from what they hit; guns leave lingering muzzle smoke and eject casings.
- Killed enemies ragdoll, thrown along the killing hit; heavier weapons throw harder.
- Characters kick up dust when they walk and run.

**Gore (decided):** plenty of gibs, blood and gore.
- Hits spray blood that splats onto the ground, walls and nearby surfaces and stays there for a while, and onto the body itself.
- Hits and deaths throw gibs that bounce and lie around.
- **Dismemberment:** limbs can be severed (natural with limb-based characters; see `characters.md`). **TBD:** which hits sever which limbs.
- A gore toggle turns this off.

**Headshots (decided):** a headshot kills instantly, gives much more XP (5× a normal kill), and produces extra gore and a harder ragdoll throw.

**Candidate techniques (TBD):** hit-stop (a few frames' freeze on big hits), stronger recoil and weapon kick, enemy flinch/stagger animations, gear knocked off by hits, impact sounds layered by surface, screen-edge effects at low health.

## 8. Health & death (carried over)

The player has health, dies, and respawns. **TBD:** where the player respawns (last shrine, hub, checkpoint) and what dying costs.

## 9. Enemies

### 9.1 Stalkers (first enemy, carried over; behaviour to adapt for 2D)

Called "Peasant" in game.

- Move in **packs of 3–5** that wander together.
- When a member spots the player (line of sight, facing the player's way) or is hurt, the pack **keeps its distance**: hanging back, backing off when approached, following when the player runs.
- **Under fire**, members sprint and switch at random between taking cover, watching from cover and running away. The pack goes back to stalking a few seconds after the shooting stops.
- **Armed:** each Stalker carries either a gun or a sword.
  - **Gunners** keep the stalking and cover behaviour, but shoot at the player whenever they can see them: single shots or short bursts, reloading after 8 shots. They don't shoot while running away.
  - **Sword-wielders** don't keep their distance or hide: they charge the player and attack in melee.
- Each stalker varies slightly in size and animation timing, so packs don't look copy-pasted.
- Enemies **shout short lines** ("Ouch!", "Take cover!") when hit, shot at, or switching between hiding and fleeing; occasionally, not constantly.

**TBD (2D adaptation):** what "cover" means on a single plane (crouching behind crates and walls, ducking behind obstacles, retreating off-screen or out of line of sight); how Stalkers fit the faction system.

### 9.2 Future enemies

Folklore creatures and god minions: see `world.md` (creatures) and `factions.md` (minions per god).
