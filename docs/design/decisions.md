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
