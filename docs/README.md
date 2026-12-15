# Strannik 2D docs

## Design docs (`docs/design/`) — what the game should be, and why

Owned by the user. **Agents must not edit these without explicit approval** (rules in `CLAUDE.md`; enforced by an "ask" permission rule in `.claude/settings.json`).

| Doc | Covers |
|---|---|
| `design/overview.md` | Pitch, pillars, themes, pacing, core and sandbox loop, art direction, rating |
| `design/story.md` | Setting and eras, the Strannik, backstory, the secret, story ideas |
| `design/characters.md` | Limb-based characters, Skeleton2D animation, gear layering |
| `design/combat.md` | Camera, 360° aiming, interaction, input, toolkit, platforming, combat feel, gore, enemies |
| `design/progression.md` | XP, levels, skill tree, loot, pickups, inventory |
| `design/survival.md` | Survival needs and resource gathering |
| `design/world.md` | World structure, generation, destructibility, lighting, day/night, living world, creatures |
| `design/factions.md` | Factions, gods, favor and wrath, the Church, the pantheon |
| `design/decisions.md` | Dated log of every design decision (append-only), including those inherited from the 3D project |

## Tech docs (`docs/tech/`) — how the code does it today

Agents keep these in sync with the code and may edit them freely.

| Doc | Covers |
|---|---|
| `tech/architecture.md` | Engine settings, planned code layout, rendering, art pipeline, git/LFS |
| `tech/world_generation.md` | World generation proof of concept: pieces, steps, tileset |
| `tech/characters.md` | Limb rig, animations and blending, gear overlays, player controller, NPCs (bandits: spawning, wandering, idle acts, outfits), physics ragdoll, input actions, follow camera, smooth motion, dust (footsteps, landings, hits, impacts) |
| `tech/combat.md` | Quick belt, drawing from the backpack, sword swings, blocking; melee hits, impact effects |
| `tech/hud.md` | HUD windows: character frame, equipment, backpack, loot; opening, closing, dragging, no overlap |
| `tech/items.md` | Item data (type, rarity, material, worth), inventories, the player's worn items and backpack, loot tables |
| `tech/gore.md` | Blood: drops, splats and stains from hits, the battle haze, blood on enemies (by health lost) and on the player (by blows, fading out of combat) |
| `tech/audio.md` | Sound pool, footsteps, landings and impacts, jump, coin sounds, combat sounds (swings, splats, grunts), item sound, music (day/night, combat), owls, crickets |
| `tech/interaction.md` | Custom cursors, hovering interactables (bushes): highlight and tooltip |
| `tech/pickups.md` | Gold coins: pickup data, spin/glow/shimmer/sparks/hops, collection, pools, scattering in the test level |
| `tech/day_night.md` | Clock, sky, sun, stars, clouds, world tint, depth haze, lens flare, vignette, color filter, film grain, filter sliders, fireflies (off) |
| `tech/weather.md` | Weather stages (clear to heavy rain), cloud cover's effect on sun, sky and colours, foreground clouds, rain |
| `tech/nav.md` | Nav, the death crossing: the soul flying back to the body, the souls of the slain chasing and grabbing, the life drain while held, returning, losing the run |
| `tech/factions.md` | Planned faction/god architecture (not built yet) |

## Status

`roadmap.md` — milestones and progress. Agents may tick items and add progress notes.

## Sister project

The 3D version lives in a separate repo (`strannik-2`). Its tech docs describe working systems (pooling, gore, loot tables, enemy AI, chunk streaming) that are useful references when building the 2D equivalents. Changes to one project's docs don't apply to the other.
