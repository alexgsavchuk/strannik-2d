# Strannik 2D — Combat, Movement & Camera

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

## 1. Camera & view (decided)

- **Side-scrolling** view of a single play plane, with parallax layers in front and behind (see `overview.md`, 2.5D).
- The camera follows the player with some **look-ahead toward the cursor**, so the player sees more in the direction they aim. **TBD:** how far; whether a hold-to-look-further key exists.
- **Movement zoom** (decided 2026-12-02): the camera slowly zooms in while the player stands still, zooms out a little when walking and more when running.
- **Movement tilt** (decided 2026-12-18): the view tilts very slightly toward the way the player moves, barely noticeable, a little more when running.
- **Melee zoom** (decided 2026-12-02): the camera eases out slowly during a melee wind-up and pops (a quick zoom in and back out, no shake) on the swing; heavy swings pop harder.
- **Foreground occluders:** foreground parallax layers that would hide the player fade to semi-transparent (carried over from the 3D rule that props blocking the view fade).

## 2. Aiming (decided)

- **Free 360° mouse aim:** the Strannik's arms (and head) rotate toward the cursor; guns fire toward the cursor.
- **Cursor** (decided 2026-12-02, replacing "a crosshair cursor"): a custom arrow cursor (white inside, black outline) replaces the system pointer, and becomes a hand over an interactable within reach. **Reticle** (decided 2026-12-09, resolves "whether aiming a gun switches to a crosshair"): while shooting or aiming a gun, a reticle replaces the cursor: a centre dot and a ring sized by the current spread, faintly filled, whose ring shows the loaded rounds.
- **TBD:** how controller aiming will work later (right stick).

## 3. Interaction (decided, adapted)

Hovering the cursor over a nearby interactable (or standing next to it) highlights it and shows its name as a tooltip above it. For now (decided 2026-12-02) hovering within reach brightens it slightly and the cursor turns into a hand; the white outline and standing-next-to-it highlight are not built yet. Corpses can be inspected the same way.

**Interact key** (decided 2026-12-03): F acts on the hovered interactable. For now that opens its loot window (see `progression.md`, Loot & items). Clicking a hovered interactable does the same, instead of swinging (decided 2026-12-03), except while fighting, when a click swings (decided 2026-12-04). Fighting means mid-swing, or within 0.6 s of landing a hit (decided 2026-12-07; it was 1.5 s after any swing, which kept looting blocked while clicking). The reach for looting is shorter than before (decided 2026-12-07). A loot window draws itself out from the looted thing: a dotted line reaches out to where the window goes, then the window grows out of its end; closing plays it backwards (decided 2026-12-07). Crates are lootable; each item in a crate's loot table has its own chance. The thing being looted stays highlighted while its loot window is open, and once emptied its tooltip adds "(Empty)".

## 4. Input (decided)

Mouse and keyboard first; controller support later. All input goes through input actions (never raw key checks) so controller support can be added without rewrites.

## 5. Combat toolkit (decided)

- **Guns** — core of the bullet-storm combat; mix of traditional and early-industrial firearms. The first is the **Revolver** (decided 2026-12-09): one-handed, one shot per click, hitting instantly where it points. **Aiming** steadies the shot: a tighter spread, a bit more camera reach toward the cursor, slower walking and no running. Firing from the hip stays possible, just less accurate.
- **Melee** — a real part of combat, not just a backup (blades, axes, etc.).
- **Shield** — held in the off (left) hand and raised toward the cursor to block (decided 2026-12-02). A raised shield stops blows from the front, for the player and enemies alike; a heavy blow breaks the block: no damage, but the shield is knocked down for a moment and the blocker is pushed back (decided 2026-12-07). A blow on a shield plays a shield impact sound instead of dealing damage, both ways (decided 2026-12-07). **TBD:** whether it deflects projectiles.
- **Folk magic** — god-granted abilities tied to the faction/favor system (`factions.md`).
- **Jetpack** — limited fuel; for horizontal and vertical traversal and in combat.

**Quick belt** (decided 2026-12-02, replaces "1 = sword, 2 = pistol, one weapon in hand at a time"): the number keys 1–0 are a quick belt whose contents the player chooses (weapons, shields and guns). Pressing a slot draws its item; pressing it again puts it away. A one-handed weapon goes in the right hand and a shield in the left, and both can be out at once. **Quick bar** (decided 2026-12-07; ten slots since 2026-12-08): ten belt slots, numbered 1–9 and 0, always shown at the bottom middle of the screen; an item in hand is framed. Only weapons, shields and guns go on the belt (guns added 2026-12-09). Items move between belt slots and to and from the backpack like any slot; double-clicking a belt item puts it in the backpack, and double-clicking a weapon or shield in the backpack puts it on the first free belt slot. Putting an item on the belt draws it into the hand at once (the usual draw animation). The player starts with an Iron Sword, a Buckler and a Revolver (added 2026-12-09) on belt slots 1–3, none drawn (since 2026-12-09; until then in the backpack with an empty belt).
- **Drawing** (decided 2026-12-02): items come out of and go back into the backpack, with a reach-over-the-shoulder animation.
- **Melee aim** (decided 2026-12-02): swings aim toward the cursor; blocking raises the shield toward it.
- **Mouse buttons follow the hands** (decided 2026-12-09, replaces "holding right blocks with a shield; without a shield it does nothing"): left click always uses the main-hand or two-handed item (quick swing, fire, or dig). Right click uses the off-hand item if there is one; if the off hand is empty, it does the main item's secondary action instead.

  | In hand | Left | Right |
  |---|---|---|
  | Sword + shield | Swing (hold for heavy) | Block |
  | Sword alone | Swing | Nothing |
  | Pistol + shield | Fire | Block |
  | Pistol alone | Fire | Aim |
  | Rifle / shotgun | Fire | Aim |
  | Lantern + pistol | Fire | Raise lantern (light farther) |
- **Melee attacks** (decided 2026-12-02): a left click is a quick swing; holding left winds up a heavy swing, released on letting go. Holding right blocks with a shield (the sword-only parry was removed 2026-12-02). The player can't run while blocking or winding up. Getting hit breaks off a wind-up (decided 2026-12-07). A carried sword keeps the arm from swinging much when moving.

**TBD:** Whether melee and guns can be used without swapping (e.g. a quick melee key); what a gun + melee + shield loadout looks like on the controls; jetpack flavor (e.g. steam/diesel early-industrial tech fits the setting), fuel refill rules, upgrades.

## 6. Platforming (decided: the game is a 2D platformer)

Movement and traversal are a core part of play, not just getting from fight to fight.

**One-way platforms** (decided 2026-12-01): they exist, as mesas behind the ground.

**Walk and run** (decided 2026-12-02): walking is the default; holding Shift runs. The player moves a bit faster than enemies (decided 2026-12-07), so he can outrun them when he runs facing away. A jump reaches about 2.5 tiles (two-row cliffs are jumpable, matching the generator's limit); releasing jump early gives a short hop. The widest generated gaps need a running jump.

**Crouch** (decided 2026-12-02): holding S crouches. The character moves slower and is shorter while crouched (so it can later duck under fire), and can't stand up under a solid ceiling.

**Stomp** (decided 2026-12-07): in the air (also while knocked about), S drives the player straight down. The landing raises a dust cloud and dirt that grow with the fall, lands with its own heavy stomp sound (decided 2026-12-22, replacing a louder thud), pops the camera like a heavy hit, and shoves nearby enemies away (harder the stronger the stomp and the closer they are; they may grunt). No damage; it turns them hostile like a blow. Starting a stomp plays the jump sound.

**Dodge** (decided 2026-12-07): double-tapping A or D makes a short, low sideways hop that way, forward or backward (the player keeps facing the cursor), with a short cooldown. Hopping into an enemy shoves it back a little (no damage) and stops the dodge.

**TBD:** Rest of the move set (double jump, wall jump, ledge grab, climbing, slide); how the jetpack fits with jumping; ladders; fall damage; how platforming challenges appear in a semi-random world (handcrafted set pieces vs. generated terrain).

## 7. Combat feel (decided: intense, impactful, visceral)

Every shot and hit should feel heavy and consequential.

**Decided feedback:**
- **Screen shake and camera pop** (decided 2026-12-01, updated 2026-12-04): light screen shake on shots and hits; every melee hit on an enemy pops the camera like a swing (replaces the zoom punch on big hits for melee); big gun hits keep a brief camera zoom punch.
- Damaged enemies flash white and show a red floating damage number; damage varies a little per hit.
- Bullets kick up debris and dust from what they hit; guns leave lingering muzzle smoke and eject casings.
- Killed enemies ragdoll at once (no death animation), thrown along the killing hit; heavier weapons throw harder. Any resting pose is fine as long as it looks natural (decided 2026-12-04).
- Characters kick up dust when they walk and run. Hits on enemies raise a dust cloud, and bodies kick up dust when they hit a wall or the ground (decided 2026-12-05). Little bits of earth (the gib sprites in the ground's colour) also fly up from footsteps, landings, bodies hitting the ground and stomps (decided 2026-12-07).
- Dead enemies drop what they held: the sword and shield fall, bounce with dust and fade right after the first bounce (decided 2026-12-07). Bodies thrown onto or off a mesa take its depth like the living (decided 2026-12-07).
- **Sounds** (decided 2026-12-05): each sword swing plays a swing sound, varied slightly in pitch and volume; each hit on an enemy plays a splat, and half the time the enemy grunts (one grunt at a time). Jumping, landing, and bodies slamming into the ground or a wall (knocked back, ragdolling) have their own sounds (decided 2026-12-06). Combat music starts at a random point when a fight starts (including when enemies turn on the player, and it stays on while they are after him; decided 2026-12-07) and fades back into the day/night music 3 s after it ends, over about 5 s (`world.md`).
- **Melee hits (decided 2026-12-04):** an impact burst at the blade (orange glow, one impact flash, fast streaks, a few small white falling sparks); the target flashes white, is knocked back by the swing's strength, and its body recoils and sways (flinch).

**Gore (decided):** plenty of gibs, blood and gore.
- Hits spray blood that splats onto the ground, walls and nearby surfaces and stays there for a while, and onto the body itself.
- **Blood (decided 2026-12-05):** a blow sprays blood drops and flashes a splat over the wound. The more damage the blow does, the more drops; most (about 80/20) fly on away from the attacker, so the spray shows where the hit came from, in a low, short arc of small, fast drops (decided 2026-12-23, replacing about 70/30 back toward the attacker in a short, high arc of larger drops); it also splashes onto the scenery behind the fight. Stains soak into the surface they land on (its texture shows through) and never show past its edge (decided 2026-12-06). Stains on the ground and walls dry darker and fade after a couple of minutes. A faint red haze gathers over heavy fighting and lingers a while. Enemies grow redder and bloodier the more health they lose. The player, his gear and his weapons get bloodier the more he fights (much more from blows he takes; decided 2026-12-07), and it slowly fades once he's been out of combat a while. A blow sometimes throws one or two extra, smaller splats (decided 2026-12-07).
- **Screen blood** (decided 2026-12-07): when the player is hit, a dark blood overlay flashes over the screen. **Bloodlust:** the longer he fights and the more blows he lands, the more a red bloodlust overlay with blood spots builds over the screen; it lingers a little after the fight, then fades.
- Hits and deaths throw gibs that bounce and lie around.
- **Dismemberment:** limbs can be severed (natural with limb-based characters; see `characters.md`). **TBD:** which hits sever which limbs.
- A gore toggle turns this off.

**Headshots (decided):** a headshot kills instantly, gives much more XP (5× a normal kill), and produces extra gore and a harder ragdoll throw.

**Candidate techniques (TBD):** hit-stop (a few frames' freeze on big hits), stronger recoil and weapon kick, enemy stagger animations (flinch is decided, above), gear knocked off by hits, impact sounds layered by surface, screen-edge effects at low health.

## 8. Health & death

**Healing** (decided 2026-12-18; replaces regenerating out of combat, 2026-12-09): health doesn't come back by itself. The player heals only from food and other over-time consumables, crystal hearts and level-ups. Berries heal +10 at once, then 1 health a second for 10 minutes; only one food works at a time: eating any food, the same or another, replaces the active one and starts its time over (decided 2026-12-18, replacing "different foods' heals add up"). While one is working, its icon shows under the level bar with the time left ("9m"), and its tooltip gives the name, description, heal over time and time remaining. Death ends them.

The player has health and dies. **Death leads to Nav** (decided 2026-12-14; replaces respawning at the start point): his soul wakes in Nav, a ghostly version of the world, at the start of the region he died in, and flies back to his body. Reaching it, he gets up where he fell with full health, keeping his level, XP and items. The souls of the enemies he killed since his last crossing hunt him there, grab his feet and drag him down; he breaks free by wiggling the mouse (decided 2026-12-21, replacing tapping Space; at most five souls count against him, decided 2026-12-15). Space dashes, a brief burst of speed on a short cooldown, but not while held (decided 2026-12-22). Dragged all the way down, he is **lost**: the run ends and a new world starts after "Press any key to start over." Details of the look and feel are in `decisions.md` (2026-12-14 and 2026-12-15) and `docs/tech/nav.md`. **TBD:** whether a lost run should cost less than a full restart once the game has saves and hubs.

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

### 9.2 Bandits (decided 2026-12-03; fighting decided 2026-12-07)

- Humans on the shared rig and animations, with their own heads; no backpacks; sizes vary (84–100% of the player). A kill gives 25 XP (decided 2026-12-07; see `progression.md`). They wear matched outfits in grays and browns: one colour for the whole shirt, one for the whole trousers (decided 2026-12-05). Some (about 40%) wear a sash, in green, red, blue, white, black or gray (decided 2026-12-06).
- Appear in groups of 1–3 and wander near where they appeared, idling now and then: look around, fidget (scratch head, stretch, hands on hips, loosen arms), hop, squat (and leave droppings), chat with a group mate.
- **Hostility (placeholder until faction standing is built, see `factions.md`):** about half the groups are hostile and attack the player once he comes near. The others leave him alone until he hits one of them, or any NPC near them; then they, and others nearby, turn hostile. They give up the chase once he gets far enough ahead for a moment (he can outrun them), but stay hostile and take it up again when he comes back near (decided 2026-12-07).
- **Weapons:** a sword each; a few (about 12%, decided 2026-12-07; was 40%) also carry a shield. They draw them when a fight starts, and drop them when they die.
- **How they fight:** they walk to the player when he is close and run when he is far; each walks and runs at its own slightly varying pace, and about half walk for a moment before breaking into a run, so a group spreads out (decided 2026-12-07). They keep apart instead of standing on top of each other, and jump walls up to a little over two tiles to keep chasing (decided 2026-12-07). In sword range they kite, stepping back and forth a little (more back the closer he is) to be harder to hit. They mix quick and heavy blows by the situation (heavy ones against a blocking player, quick ones to beat his wind-up). Their quick blows are telegraphed: a short, visible draw-back before the swing (decided 2026-12-07). Shield bearers raise their shields against his swings and often guard between their own blows. When the player breaks their guard with a heavy blow they visibly reel back, and can't block again for about 2 s (decided 2026-12-07). In a group they take turns, and some go round to his other side to flank him.
- **Gunners** (decided 2026-12-10; changed 2026-12-15): about 35% carry a revolver instead of a sword and shield (was 20%). They keep their distance and shoot short bursts, missing fairly often. Half are hybrids that switch to a sword up close. The ranged-only ones get away before the player reaches them: they turn, lower the gun and run (reloading as they go), then turn and shoot again; given the room, they back off while shooting, hopping onto boxes and ledges behind them. Gunners keep each way of moving for a short random while, so they don't flicker between chasing and kiting.
- **Their blows** have the same impact effects as the player's and knock him back a bit.
- **Health bars** (trial, decided 2026-12-07): while an enemy fights the player, its name, health bar and health stay shown above it (otherwise only for a while after a hit); it may be turned off after trying it. Hovering any character within touch distance (the looting reach) also shows its bar, in a neutral colour unless it is fighting the player (decided 2026-12-22).
- **TBD:** how hostile groups are told apart from neutral ones.

### 9.3 Future enemies

Folklore creatures and god minions: see `world.md` (creatures) and `factions.md` (minions per god).
