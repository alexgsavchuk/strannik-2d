# Tech — Architecture & Pipeline

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent lives in `docs/design/`; if the code and a design doc disagree, ask the user._

**Status (2026-12-02):** world generation proof of concept (`world_generation.md`), day/night (`day_night.md`), and the limb rig with a player controller (`characters.md`). Everything below "Planned" is a starting plan, not built yet.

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
| `scripts/gear/` | Gear definitions and overlay attachment (built: `GearDefinition`, `GearPiece`, `Equipment`) |
| `scripts/combat/` | Weapons, projectiles (pooled), impacts, melee (built: quick belt, sword swings, shield blocking; see `combat.md`) |
| `scripts/gore/` | Blood, decals on surfaces, gibs (pooled) |
| `scripts/pickups/` | Gold and gem pickups (built: `PickupDefinition`, `Pickup`, `PickupManager`, pooled; see `pickups.md`) |
| `scripts/world/` | Lighting, day/night, parallax, generation, streaming |
| `scripts/core/` | Shared helpers (e.g. `InputDefaults`) |
| `scripts/effects/` | Small pooled visual effects (built: `DustPuffs` for footsteps, landings and steam; `ImpactEffects`; `DamageNumbers`; `Droppings`; `FallingGear` for dropped weapons; `ScreenBlood`; `LowHealthPulse`; `Bloodlust`; `GroundDebris`; `DeathGhosts` for killed enemies' ghosts; `LootSparkles`, the small rising dots off hearts, poops and berry bushes; `NightGlow`, the shared unshaded material that keeps sparks and flashes bright at night; `GhostBody`, the posable ghost copy of a rig they and Nav share) |
| `scripts/nav/` | Nav, the death crossing (built: `NavRealm`, `NavSettings`, `NavPointer`; see `nav.md`) |
| `scripts/ui/` | Cursor, hover and other UI behavior (built: `InteractionHover`; see `interaction.md`) |
| `resources/` | Data `.tres` files (weapons, gear, loot tables, enemies, factions) |
| `tools/` | Headless build scripts (e.g. baking the humanoid animations) |
| `assets/` | Painted sprites, textures, audio |

## Character rig

Built so far: skeleton, animations, blending, facing, head/chest look, and gear overlays with hide modes (see `characters.md`). The rest of this section is still the plan.

- `Skeleton2D` + `Bone2D` hierarchy shared by all humanoids, with a `Polygon2D` or `Sprite2D` per limb.
- Aiming: rotate the arm and head bones toward the cursor after the animation pose is applied (e.g. a `SkeletonModification2D` look-at, or a script that offsets the bones each frame).
- Gear overlays: each gear piece is data listing, per body part it covers, (bone, sprite, z-offset, hide mode). Equipping adds sprites as children of the matching bones, layered above the body sprite.
  - **Hide modes:** `none` (layer on top), `partial` (swap the body part to a cut-down variant sprite, or mask it), `full` (hide the body sprite). Body sprites are never deleted, only hidden, so knocked-off or unequipped gear reveals them again.
  - When several pieces cover the same body part, the strongest hide mode wins.
- Ragdoll and dismemberment: on death the animated rig is driven by `PhysicsRagdoll`, a small XPBD solver of its own (one capsule per bone, pins and angle limits; Godot's 2D joints proved too soft), tuned by `RagdollSettings` (see `characters.md`, "Physics ragdoll"). Severing (`PhysicsRagdoll.sever`) detaches one joint; its blood and gameplay use are not built yet. Blood from hits (drops, splats, stains, haze, blood on bodies) is in `gore.md`.

## Planned terrain (diggable, blastable, vertical)

- Terrain as `TileMapLayer`s, streamed in chunks horizontally and vertically. Digging and blasting remove or damage tiles (tile health per material via custom tile data; some materials indestructible for protected areas).
- Changes are stored per chunk as a diff from the generated or handcrafted original, so saves stay small and streamed chunks reload with their damage.
- After terrain changes: refresh collision, navigation for that chunk, and light occluders.
- Pixel-level destruction (Noita-style) is out of scope unless the design asks for it.

## Day/night cycle

Built; see `day_night.md`. Still planned: making `DayNight` an autoload.

- `DayNight` owns the clock: day 600 s, night 360 s (data, not hard-coded), with dawn/dusk blend periods.
- Exposes the current phase and normalized time, and emits signals (`phase_changed(phase)`, e.g. `&"dawn"`, `&"day"`, `&"dusk"`, `&"night"`).
- Lighting listens to it for now. Spawners and AI will subscribe later for night-only mobs and night behavior (sleeping, guards, torches) without changing the cycle.

## Planned 2D lighting

- Built: `CanvasModulate` tint plus a sun `PointLight2D` (not `DirectionalLight2D`, so the light comes from where the sun is on screen), driven by `DayNight`.
- `PointLight2D` for lanterns, fire, muzzle flashes; `LightOccluder2D` on terrain and props for shadows.
- Optional normal maps on painted sprites so lights shade them.
- `WorldEnvironment` glow (HDR 2D) for fire and magic.

## Art pipeline

- Painted sprites exported as PNG. Source files (`.psd`, `.kra`, `.clip`) can live in `assets/` and are tracked with Git LFS.
- **TBD:** pixels-per-meter scale standard, sprite naming per limb and gear slot.

## Version control

- git, with **Git LFS** for binary assets (see `.gitattributes`). Install Git LFS before cloning on a new machine.
- `.godot/` is a cache and is ignored.
