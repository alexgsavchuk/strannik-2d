# Strannik 2D — World, Generation, Lighting & Creatures

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

Setting and eras: `story.md`.

## 1. World structure (decided 2026-12-01: hybrid)

- **Handcrafted hubs and landmarks** (villages, monasteries, factories, major shrines, boss arenas) stitched together by **generated regions** between them.
- Regions are organized by biome (e.g. forest, swamp, villages, industrial zones, caves).
- Goal: **seamless travel** with no loading screens, loaded in chunks as the player moves.
- **Semi-randomly generated:** generated regions vary terrain, encounter placement, loot and minor points of interest; hubs and landmarks stay the same every time.
- **Partly destructible:** parts of the world can be damaged or destroyed (e.g. fences, huts, crates, trees, shrines, some terrain). Hubs and key structures stay intact.

**TBD:**
- Does the world extend **vertically** too (caves, mines, towers you go down/up into), or mostly left-right?
- Is the world map fixed (same layout every playthrough, random details) or regenerated per playthrough/seed?
- How terrain destruction works (tile-based digging and blasting, or only marked objects break) and whether destruction persists.
- Region list, chunk size and streaming approach.

**Scope note:** generation + chunk streaming + destruction is the most technically demanding part of this design. Recommended path: build the vertical slice as one small handcrafted area first, then prototype streaming between two areas. The 3D project already streams chunks; its approach (`strannik-2/docs/tech/world.md`) is a useful reference, though 2D is simpler.

## 2. Lighting & day/night (decided 2026-12-01)

- **Atmospheric 2D lighting:** darkness is a real presence; light comes from lanterns, torches, fires, windows, muzzle flashes, explosions, glowing loot and god omens. Characters and props cast shadows from nearby lights.
- **Day/night cycle:** the world moves through dawn, day, dusk and night.
  - Night is darker and more dangerous; it's when horror peaks.
  - Day/night ties into the gods (Dazhbog favors daylight; night creatures and Morana's minions roam at night; see `factions.md`).

**TBD:** Length of a full day; whether the player can sleep/skip time; what changes at night beyond darkness (spawns, enemy types, shop hours, events); whether light sources the player carries (a lantern?) matter for gameplay.

## 3. A living world (decided)

The world should feel alive, with a sense of **growth, decay and unpredictability**.

Ideas to explore (**TBD**):
- **Growth:** plants and forests regrow over cleared or burned land; villages rebuild; favored gods make their domains flourish.
- **Decay:** pollution spreads from industrial zones, poisoning water and land; corpses, gibs and ruins rot over time; angered gods blight their domains.
- **Unpredictability:** random events (storms, spirit sightings, raids, a god's omen), wandering creatures, weather and day/night that change how areas play.
- **Player impact:** the player's choices (gods served or destroyed, Church standing, industry helped or sabotaged) visibly change regions over time.

**Constraint:** world state that changes over time has to be saved per chunk and survive chunk streaming. Plan the save format with that in mind.

## 4. Weather & atmosphere (proposed)

Rain, snow, wind, fog banks and storms as parallax/particle layers; they set mood and tie into god omens (Perun's storms, Stribog's winds, Morana's blizzards). **TBD:** confirm.

## 5. Creatures

Candidate creatures and figures (draw from primary folktale collections, e.g. Afanasyev, rather than modern adaptations). Some may serve as gods' minions (`factions.md`):

- **Leshy** — forest spirit, misleads travelers
- **Rusalka** — water spirit of drowned women
- **Vodyanoy** — water spirit that drowns people
- **Kikimora** — malevolent house spirit
- **Domovoi** — house guardian spirit
- **Baba Yaga** — witch in the hut on chicken legs
- **Koschei the Deathless** — sorcerer whose death is hidden elsewhere
