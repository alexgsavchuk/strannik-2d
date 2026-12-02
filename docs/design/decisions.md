# Strannik 2D — Decision Log

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). Append-only: add new decisions at the bottom; don't rewrite history. When a decision is reversed, add a new row saying so._

## 2D project decisions

| Date | Decision |
|---|---|
| 2026-12-01 | Project created: a 2D side-scrolling looter-shooter platformer with melee, conceptually identical to the 3D Strannik (story, factions, themes, systems). Separate Godot project and git repo (`strannik-2d`). |
| 2026-12-01 | Characters are painted, limb-based sprites on Godot's Skeleton2D; armor and gear are overlaid on the body and limb sprites. |
| 2026-12-01 | Mood: gloomy, gritty, gothic; style: stylized gothic (dark fairy tale, *American McGee's Alice* carried over). Plenty of gibs, blood and gore; dismemberment. |
| 2026-12-01 | 2.5D means parallax depth only; play happens on one plane. Atmospheric 2D lighting and a day/night cycle. |
| 2026-12-01 | World is a hybrid: handcrafted hubs and landmarks stitched together by generated, partly destructible regions. |
| 2026-12-01 | Aiming is free 360° mouse aim. Hit feedback is light screen shake plus zoom punch on big hits. |
| 2026-12-01 | Gear can layer over, partially hide, or fully hide the body part underneath; hiding is common. |
| 2026-12-01 | The world goes vertical too (caves, mines, towers, castles). Terrain can be dug and blasted through. |
| 2026-12-01 | Day/night: 10-minute day, 6-minute night. For now night changes only lighting; the cycle is built so night-specific spawns and enemy behavior (e.g. sleeping) can be added later. |
| 2026-12-01 | Proof of concept first: procedural platform world, ahead of Milestone 0 (the limb rig). |
| 2026-12-01 | World tiles are 64×64 px. (Pixels per meter stays TBD.) |
| 2026-12-01 | Generated terrain must be completable within the player's jump limits. Cliffs above the limit get crate steps. |
| 2026-12-01 | One-way platforms exist, as mesas behind the ground. |
| 2026-12-01 | Crates are objects rather than terrain tiles, so they can become destructible. |
| 2026-12-01 | Generated gaps are bottomless for now; revisit with caves. |
| 2026-12-01 | Wind is a world-wide force with an amount and a left/right direction. |
| 2026-12-01 | Foliage art is never mirrored; variety comes from scale and variants. |
| 2026-12-01 | The sky blends four painted backgrounds (morning, midday, dusk, night), with a tint on the world, a sun that lights it, and stars at night. |
| 2026-12-01 | Sunrise is 05:00 and sunset 20:00. Dawn and dusk last 90 seconds each and count as part of the 10-minute day (placeholder tuning values). |
| 2026-12-01 | Foliage rocks rigidly and never distorts. |
| 2026-12-01 | Things farther in the background blend toward the sky color instead of darkening. |
| 2026-12-01 | The sun has lens flare and bokeh, hidden when something covers it. |
| 2026-12-01 | Fireflies appear at night and light the landscape. For now night changes only lighting and ambience (stars, fireflies); this replaces "only lighting". |
| 2026-12-02 | Fireflies removed for now (reverses the row above); night's ambience is just stars. |
| 2026-12-02 | The camera has two prominent vignettes and a slight desaturation over the world for a grittier look; the HUD is not affected. |
| 2026-12-02 | Background fade, lens flare and bokeh stay very subtle; the sun's rays sit behind its disk. |
| 2026-12-02 | Backtracking: moving away from the cursor keeps the character facing it and steps backward (animated) at a slower speed. |
| 2026-12-02 | Walking is the default movement; holding Shift runs. A jump reaches about 2.5 tiles, so two-row cliffs are jumpable; releasing jump early gives a short hop. |
| 2026-12-02 | Holding S crouches: slower movement, a shorter body (for ducking under fire later), and no standing up under a solid ceiling. |
| 2026-12-02 | The widest generated gaps need a running jump; a walking jump doesn't clear them. |
| 2026-12-02 | Characters standing on a background platform draw behind everything nearer to the camera; they change depth when they land on a different layer. |
| 2026-12-02 | Quick belt: number keys 1–0 hold player-chosen items; pressing a slot draws or puts away its item. One-handed weapons go in the right hand, shields in the left, and both can be out at once. Prototype: 1 = sword, 2 = shield. Replaces "1 = sword, 2 = pistol, one weapon in hand at a time". |
| 2026-12-02 | Melee swings aim toward the cursor; blocking raises the shield toward it. |
| 2026-12-02 | Left click = quick swing; hold left = wind-up and heavy swing on release; hold right = block (sword parry without a shield). No running while blocking or winding up. |
| 2026-12-02 | Items are drawn from and put back into the backpack, with a reach-over-the-shoulder animation. |
| 2026-12-02 | The sun always has a soft glow and aura, with no crisp edge. |
| 2026-12-02 | The camera slowly zooms in while the player stands still, and zooms out when walking, more when running. |
| 2026-12-02 | A subtle film-grain filter covers the whole picture (not the HUD) for a grittier look. |
| 2026-12-02 | Melee: the camera eases out slowly during a wind-up and pops (quick zoom in and out, no shake) on the swing; heavy swings pop harder. |
| 2026-12-02 | The character raises his arms while falling. |
| 2026-12-02 | Only a shield blocks; with no shield, block does nothing (the sword-only parry is removed). |
| 2026-12-02 | Gold coins lie scattered in the world: a spinning coin with a faint gold glow, random white shimmers, sparkles and hops; collecting bursts into sparks with a "+1 gold" popup. |
| 2026-12-02 | Dust puffs under the feet on landing and with each step, stronger when running; collecting a coin flashes and throws a few small falling sparks. |
| 2026-12-02 | No popup text when collecting coins. Desaturation and film grain get test sliders (off to maximum) while the look is tuned. |
| 2026-12-02 | Gaps are shallow pits with a floor (1–2 rows below the lower rim, always climbable), replacing bottomless gaps. |
| 2026-12-02 | Coins cast a soft gold light (most visible at night); collecting adds a brief gold glow and light flash, and the flash spins at a random angle. |
| 2026-12-02 | Desaturation and film grain default to 20%. |
| 2026-12-02 | Bushes wobble when moved through; running into a wall bounces the player back; custom arrow/hand cursors (replacing the planned crosshair; crosshair for guns TBD); interactables in reach brighten slightly and show a name tooltip on hover. |

## Inherited from the 3D project

These decisions were made for the 3D game (`strannik-2`) before the 2D project existed. They still apply here **except where the 2D docs say otherwise** (3D-only items such as camera views, low-poly art, Blender pipeline and FOV punch are superseded).

| Date | Decision |
|---|---|
| 2026-10-30 | Project started in Godot 4.4; this doc created. |
| 2026-10-30 | Alternating pacing (horror exploration ↔ bullet-storm combat). |
| 2026-10-30 | Over-the-shoulder third-person camera with aim mode. |
| 2026-10-30 | Progression: XP/levels + skill tree + loot + folklore boons. |
| 2026-10-30 | Renderer switched from GL Compatibility to Forward+. |
| 2026-10-30 | Setting blends mythic medieval, 19th-century and post-Soviet/early-industrial eras. |
| 2026-10-30 | Protagonist: the Strannik, a nameless wanderer. |
| 2026-10-30 | World: hubs/regions, seamless chunk-streamed open world, partly procedural. |
| 2026-10-30 | Gods favor/wrath system: offerings and actions build favor; shrine destruction etc. builds wrath → curse → minions → god boss. |
| 2026-10-30 | Combat: guns + melee + possible shield + folk magic; limited-fuel jetpack for traversal. |
| 2026-10-30 | Inventory: equipment slots + WoW-style bags + hub stashes. |
| 2026-10-30 | Input: mouse/keyboard first, via Input Map actions. |
| 2026-10-30 | Art: painterly low-poly with detailed grungy textures. |
| 2026-11-02 | Pantheon of 7 gods; data-driven, scalable god system; web of relationships; omens + menu; passive + active boons. Details in `factions.md`. |
| 2026-11-02 | Defeated gods are destroyed permanently (perma-boon + Church favor); Church is a rival to the old gods; standing decays slightly; boons stack. |
| 2026-11-03 | Assets imported as `.blend` files directly (not glTF exports), one asset per file. |
| 2026-11-03 | Git LFS for binary assets. |
| 2026-11-03 | Camera passes through and fades props; crosshair focus with outline + name tooltip for interactables. |
| 2026-11-03 | Stalker packs as first enemy; sword + pistol on number-key slots; blood droplets + decals via `Gore` autoload. |
| 2026-11-04 | Enemies take cover behind trees when shot at; per-weapon ragdoll knockback; blood painted on bodies; lingering volumetric gun smoke. |
| 2026-11-04 | Under fire, enemies randomly alternate between hiding and fleeing; enemies bark data-driven lines when hit or shot at. |
| 2026-11-04 | XP on kills (+50 per stalker) with popup; red damage numbers; enemy size and animation variation; pistol casings; grey smoke. |
| 2026-11-04 | Enemies path on a runtime-baked navmesh with RVO avoidance; characters collide with trunks, not the full tree hulls; gun smoke made thinner and shorter-lived. |
| 2026-11-04 | Enemy footstep dust; lootable-looking corpses with name tooltip ("Peasant"); gold coin drops with auto-collect; crates 1.5× bigger; steel casings. |
| 2026-11-04 | Pickups collect instantly with a flash; blue gems (10% per enemy); pickups are `PickupDefinition` data; enemies respawn out of view to keep the test level stocked. |
| 2026-11-04 | Game runs at 1.15× speed; player footstep dust; pickup popups; glass gems. |
| 2026-11-04 | Moving fog/cloud effects tried and dropped; gibs on hits; headshots (instant kill, 250 XP, extra gore, bigger throw); gems 1.5× bigger. |
| 2026-11-11 | Vision update: 3D platformer; third- and first-person views; art is low-poly cartoon-esque but dark and grimy (ref: *American McGee's Alice*); themes add industrialization, pollution and Orthodox Christianity; pacing alternates exploration/resource gathering/survival with bullet-storm combat; combat intense, impactful, visceral; world semi-random, semi-destructible and alive (growth, decay, unpredictability). |
| 2026-11-11 | Story: the Strannik is a deserter (former high-ranking officer) who learned a dark secret (TBD), returned to find his village burned, and searches for his family. |
| 2026-11-11 | Faction system: gods are factions alongside others; factions are neutral by default and hostile at bad standing. |
| 2026-11-11 | Sandbox goal: Morrowind-style open world where the main quest and free exploration/gathering are equally rewarding. |
| 2026-11-17 | Docs restructured: design docs per system in `docs/design/` (user approval required to edit), implementation notes in `docs/tech/` (agents keep in sync with code), milestone status in `docs/roadmap.md`. Gods doc broadened into `factions.md`. |
| 2026-11-17 | Stalkers are armed with a gun or a sword. Gunners keep stalking/cover behaviour and shoot (singles/bursts, reload after 8); sword-wielders charge. The player has health and respawns at the level start after dying. |
