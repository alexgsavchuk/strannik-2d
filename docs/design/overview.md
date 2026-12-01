# Strannik 2D — Design Overview

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

This is the top-level vision. Each system has its own design doc; see `docs/README.md` for the map.

## 1. Pitch

A 2D side-scrolling looter-shooter platformer with melee combat. The Strannik, a
deserter searching for his missing family, explores a gloomy, gritty, gothic
world drawn from Slavic folklore and pagan mythology, where the old gods collide
with industrialization, pollution and the Orthodox Church. Play swings between
tense exploration, resource gathering and survival, and frantic bullet-storm
combat full of gibs, blood and gore. Characters are painted, limb-based 2D
sprites with gear layered on top; the world has layered parallax depth,
atmospheric lighting and a day/night cycle.

## 2. Pillars

1. **Intense, visceral combat** — frantic bullet-storm fights with 360° aiming and melee, where every hit feels impactful: strong feedback, plenty of gibs, blood and gore, physical reactions.
2. **Loot worth chasing** — weapons and gear with randomized stats and rarities, and gear that visibly changes how the Strannik looks.
3. **Gothic folk horror atmosphere** — gloom and dread built with lighting, darkness, fog, sound and silhouettes.
4. **Slavic folklore world** — creatures, places and stories rooted in the source tales.
5. **A living world** — the world grows, decays and surprises: semi-random generation, destructible parts, day and night, and systems that change it over time.

## 3. Themes (decided)

- **Horror** — gothic folk horror and body horror; dread and gore.
- **Slavic culture and pagan mythology** — the old gods, spirits and village life.
- **Industrialization** — factories, rail and machinery encroaching on the old world.
- **Pollution** — industry poisoning land, water and spirits. A natural source of conflict with nature gods (e.g. Mokosh, Veles, Stribog) and a visible form of decay in the world.
- **Orthodox Christianity** — the Church as a rival to the old faith (see `factions.md`).

**Possible thematic spine (TBD):** old faith vs. new faith vs. industry, three forces competing for the land, with the Strannik's choices deciding which wins where.

## 4. Pacing (decided)

- **Alternating pacing:** play swings between **exploration, resource gathering and survival** (quiet, tense, creepy) and **frantic bullet-storm combat**. Horror builds tension; combat releases it.
- Level and encounter design should plan for this rhythm deliberately: build-up → spike → aftermath/loot → build-up.
- **Day and night** (decided) shift the pacing too: night is darker and more dangerous (see `world.md`).

## 5. Core loop

| Timescale | Player does |
|---|---|
| ~30 seconds | Run, jump, climb, fly (jetpack), aim, shoot, slash, dodge, gather, pick up drops |
| ~10 minutes | Explore an area, gather resources, survive, clear an encounter, open loot, swap/upgrade gear |
| Hours | Progress through regions, story beats, gods and boss fights |

## 6. Sandbox loop (goal decided; approach TBD)

**Goal:** open-world and sandbox-like, in the spirit of Morrowind. The player should be equally content pursuing the main quest or wandering off to explore, collect and gather. Neither path should feel like the "real" game while the other is filler.

**Principles (proposed):**

1. **One shared progression.** Every activity feeds the same systems: XP, gear, crafting, god favor, faction standing. Gathering herbs, clearing a bandit camp and following the main quest all make the Strannik stronger.
2. **The main quest can wait.** No timers forcing the player along. The world still changes on its own (`world.md`, living world), so time spent wandering has consequences.
3. **Exploration advances the story.** Clues about the family can be found anywhere in the world, not only in main-quest locations (`story.md`).
4. **Handcrafted surprises in a generated world.** Generated regions are the canvas; hand-placed hubs, landmarks and points of interest (ruins, shrines, strange encounters, unique loot, lore) are what's worth finding. Pure procedural content gets samey fast.
5. **Faction questlines as alternate "main stories."** Like Morrowind's guilds and houses: each god and faction has its own questline with a real arc and ending.
6. **Systems that collide.** Gods, factions, pollution, weather, day/night and creatures interact on their own, so the world produces stories the player didn't plan (e.g. a factory's pollution angers Mokosh, her blight drives villagers away, bandits move in).
7. **Collections with a payoff.** Things to complete that reward the player: a bestiary, relics, god artifacts, unique weapons, folklore tales.

**Candidate activities (TBD):** hunting and gathering, crafting, shrine pilgrimages and offerings, faction and god quests, bounty hunting, clearing camps and lairs, exploring ruins and caves, rescuing villagers, trading, building or restoring a home/camp, sabotaging or helping industry.

**TBD:** Which activities make the first cut; whether the player has a home base; how the game points the player to things to do without a quest-marker checklist.

## 7. Art & audio direction (decided 2026-12-01)

- **Mood:** gloomy, gritty, gothic.
- **Style:** **stylized gothic** — exaggerated, twisted shapes; a dark fairy tale in the spirit of *American McGee's Alice*, carried over from the 3D direction.
- **Medium:** hand-painted 2D sprites. Characters are **limb-based**: separate body and limb sprites animated on a 2D skeleton, with armor and gear **overlaid on top of the core body and limb sprites** (see `characters.md`).
- **2.5D = parallax depth only** (decided): multiple background and foreground layers scrolling at different speeds; all play happens on one plane.
- **Lighting:** atmospheric 2D lighting (lanterns, fire, muzzle flashes, god omens) and a **day/night cycle** (see `world.md`).
- **Gore:** plenty of gibs, blood and gore; blood that stays on the ground and walls; dismemberment (cheap here, because bodies are already separate limbs). A gore toggle in settings.
- Audio carries a lot of the horror; plan for ambient soundscapes early.
- **TBD:** Sprite resolution and scale standard (pixels per meter), color palette, how gritty textures are painted.

## 8. Platform & performance

- Windows desktop first; the project should also open on macOS.
- **TBD:** target resolution, platforms, minimum spec.

## 9. Content rating & legal

- Heavy gore + horror implies a mature rating; storefronts like Steam require content descriptors.
- Track the license of every third-party asset (art, audio, fonts).
