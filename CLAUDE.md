# Strannik 2D

2D side-scrolling looter-shooter platformer with melee combat. Gloomy, gritty,
stylized gothic; plenty of gibs, blood and gore; atmospheric 2D lighting and a
day/night cycle; parallax depth (all play on one plane). Characters are painted,
limb-based sprites on Godot's Skeleton2D with gear overlaid on the limbs.
A deserter searches for his missing family in a world drawn from Slavic folklore,
where the old gods, the Church and industry compete for the land.

This is the 2D sister project of the 3D Strannik (`strannik-2`, a separate repo).
The two share a concept, not code or docs: never assume a 3D doc applies here.

## Docs

`docs/README.md` maps every doc. Read the ones relevant to your task before
starting; don't load all of them.

- `docs/design/` — **design intent** (what and why). Owned by the user.
- `docs/tech/` — **implementation notes** (how the code does it today). Maintained by agents.
- `docs/roadmap.md` — milestones and progress. Start with Milestone 0 (the limb rig).

## Doc rules

1. **Never edit `docs/design/` or this file without explicit approval.** Propose the change (what and why, as a short diff or summary) and wait for a yes. If the user explicitly asks you to record a decision, that request is the approval.
2. **Keep `docs/tech/` in sync with the code.** When a task changes how something works (new scripts, nodes, numbers, autoloads, layers), update the matching tech doc in the same task. No approval needed.
3. **Roadmap:** you may tick items and add progress notes. Adding, removing or reprioritizing items needs approval.
4. **Flag conflicts, don't resolve them silently.** If a task would contradict a design doc, stop and ask which is right before writing code.
5. **At the end of a task**, if the work implies a design change (a new mechanic, a changed rule, a decided TBD), say so in one or two lines and offer the edit, including a row for `docs/design/decisions.md`.

## Engine & project facts

- **Godot 4.4**, **2D** (GDScript 2.0 syntax; never use Godot 3 APIs like `KinematicBody2D`, `yield`, `onready var`, `export var`).
- Use 2D nodes (`Node2D`, `CharacterBody2D`, `Area2D`, `Skeleton2D`, `PointLight2D`...). No 3D nodes: 2.5D here means parallax layers only.
- **Renderer: Forward+**; viewport 1920×1080, stretch mode `canvas_items`; linear texture filtering (painted art, not pixel art).
- **Language: GDScript** unless told otherwise. Use static typing (`var hp: int = 10`, typed function signatures).
- Platform: Windows desktop first; the project should also open on macOS.
- Binary assets use Git LFS. Details: `docs/tech/architecture.md`.

## Conventions

- Folder layout (create as needed):
  - `scenes/` — `.tscn` files, grouped by feature (`scenes/characters/`, `scenes/levels/`)
  - `scripts/` — scripts grouped by system (`characters/`, `gear/`, `combat/`, `gore/`, `world/`, ...)
  - `resources/` — data `.tres` files (weapons, gear, loot, enemy data, factions)
  - `assets/` — painted sprites, textures, audio
  - `docs/` — see above
- Files and folders: `snake_case`. Classes (`class_name`) and nodes: `PascalCase`.
- Game data (weapons, gear, items, affixes, loot tables, enemy stats, factions) is defined as custom `Resource` classes, not hard-coded.
- **Characters share one limb rig.** Gear is data that attaches overlay sprites to bones; never bake gear into body sprites.
- Pool frequently spawned things (projectiles, casings, debris, blood, gibs, pickups); never spawn/free a node per bullet in hot paths.
- Prefer signals over direct node references across scenes.
- All player input goes through Input Map actions (never hard-coded keys), so controller support can be added later.
- Factions and gods are pure data; gameplay code reports actions to a central manager and never references a specific god or faction by name (plan: `docs/tech/factions.md`).
- Small, focused changes. Explain any edit to `.tscn` files; large scene layout changes should be done by the user in the editor.

## Working rules

- `.godot/` is a cache: never edit or commit it.
- Do not edit `project.godot` by hand unless asked; prefer telling the user which Project Settings to change.
