# Tech — Architecture & Pipeline

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent lives in `docs/design/`; if the code and a design doc disagree, ask the user._

**Status (2026-12-01):** empty project. Everything below "Planned" is a starting plan, not built yet.

## Engine settings (set in `project.godot`)

- **Godot 4.4**, GDScript with static typing.
- **Renderer: Forward+.** 2D lighting works on every renderer; Forward+ matches the 3D project and supports HDR 2D for glow on fire, muzzle flashes and loot.
- **Viewport:** 1920×1080, stretch mode `canvas_items`, aspect `expand`.
- **Texture filtering: linear** (painted sprites, not pixel art).

## Planned code layout

| Folder | Contents |
|---|---|
| `scenes/characters/` | Player and enemy scenes built on a shared limb rig |
| `scenes/levels/` | Test and handcrafted levels |
| `scripts/characters/` | Rig control (aim, facing), animation, ragdoll, dismemberment |
| `scripts/gear/` | Gear definitions and overlay attachment |
| `scripts/combat/` | Weapons, projectiles (pooled), impacts, melee |
| `scripts/gore/` | Blood, decals on surfaces, gibs (pooled) |
| `scripts/world/` | Lighting, day/night, parallax, generation, streaming |
| `resources/` | Data `.tres` files (weapons, gear, loot tables, enemies, factions) |
| `assets/` | Painted sprites, textures, audio |

## Planned character rig

- `Skeleton2D` + `Bone2D` hierarchy shared by all humanoids, with a `Polygon2D` or `Sprite2D` per limb.
- Aiming: rotate the arm and head bones toward the cursor after the animation pose is applied (e.g. a `SkeletonModification2D` look-at, or a script that offsets the bones each frame).
- Gear overlays: each gear piece is data listing (slot, bone, sprite, z-offset). Equipping adds sprites as children of the matching bones, layered above the body sprite.
- Ragdoll and dismemberment: on death, swap the animated rig for physics bodies per limb (e.g. `PhysicalBone2D` or `RigidBody2D` limbs joined with pin joints); severing removes one joint and spawns blood.

## Planned 2D lighting

- `CanvasModulate` darkens the scene; a `DirectionalLight2D` plus `CanvasModulate` color shift drive the day/night cycle.
- `PointLight2D` for lanterns, fire, muzzle flashes; `LightOccluder2D` on terrain and props for shadows.
- Optional normal maps on painted sprites so lights shade them.
- `WorldEnvironment` glow (HDR 2D) for fire and magic.

## Art pipeline

- Painted sprites exported as PNG. Source files (`.psd`, `.kra`, `.clip`) can live in `assets/` and are tracked with Git LFS.
- **TBD:** pixels-per-meter scale standard, sprite naming per limb and gear slot.

## Version control

- git, with **Git LFS** for binary assets (see `.gitattributes`). Install Git LFS before cloning on a new machine.
- `.godot/` is a cache and is ignored.
