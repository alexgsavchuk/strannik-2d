# Strannik 2D — World, Generation, Lighting & Creatures

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

Setting and eras: `story.md`.

## 1. World structure (decided 2026-12-01: hybrid)

- **Handcrafted hubs and landmarks** (villages, monasteries, factories, major shrines, boss arenas) stitched together by **generated regions** between them.
- Regions are organized by biome (e.g. forest, swamp, villages, industrial zones, caves).
- **Region look** (decided 2026-12-18): each region has its own colour grade over the landscape (tint, saturation, brightness), blending into the next near their border, e.g. a sickly yellow-green pallor in the bog (Rotten Mire), cold blue-grey on Crow Ridge, ash grey in the Ashen Fields, warm amber in Mill Hollow. Regions may also have their own trees (Birch Hollow's birches). Nav has no regional colours (decided 2026-12-22).
- Goal: **seamless travel** with no loading screens, loaded in chunks as the player moves.
- **Semi-randomly generated:** generated regions vary terrain, encounter placement, loot and minor points of interest; hubs and landmarks stay the same every time.
- **Vertical as well as horizontal** (decided 2026-12-01): the world goes down into caves and mines and up into towers and castles, not only left-right. Chunks stream in both directions.
- **Depth layers** (decided 2026-12-02): characters standing on a background platform draw behind everything nearer to the camera, and change depth when they land on a different layer.
- **Diggable, blastable terrain** (decided 2026-12-01): the player can dig and blast through terrain. Objects (fences, huts, crates, trees, shrines) can also be destroyed.
  - Hubs, landmarks and key structures stay intact (**TBD:** made of indestructible material, or simply protected).

**TBD:**
- Is the world map fixed (same layout every playthrough, random details) or regenerated per playthrough/seed?
- Terrain tools: what digs (pickaxe/shovel?) and what blasts (explosives, heavy weapons, god powers?); whether some materials are harder or indestructible; whether dug-out material becomes a resource (`survival.md`).
- Whether destruction persists when the player leaves and returns (it should, for a living world, but it adds to save size). *Partly decided (2026-12-14):* areas that unload keep their loot, coins and bandit-camp losses; digging doesn't exist yet.
- Region list and chunk size. *Streaming approach decided (2026-12-14):* the world is segments that load near the player and unload beyond a farther distance (see `decisions.md`).

**Design implications of digging:** players can tunnel around handcrafted content, under hubs, or past encounters and puzzles. Decide early which areas can't be dug through. Enemy pathfinding and lighting also need to update as terrain changes.

**Pits** (decided 2026-12-02, replacing bottomless gaps): gaps in the ground are shallow pits with a floor, never bottomless, and every pit can be climbed out of.

**Scope note:** generation + chunk streaming + destruction is the most technically demanding part of this design. Recommended path: build the vertical slice as one small handcrafted area first, then prototype streaming between two areas. The 3D project already streams chunks; its approach (`strannik-2/docs/tech/world.md`) is a useful reference, though 2D is simpler.

## 2. Lighting & day/night (decided 2026-12-01)

- **Atmospheric 2D lighting:** darkness is a real presence; light comes from lanterns, torches, fires, windows, muzzle flashes, explosions, glowing loot and god omens. Characters and props cast shadows from nearby lights.
- **Day/night cycle** (decided 2026-12-01): **day lasts 10 minutes and night 6 minutes** of real time (16-minute cycle; tuning values, not hard-coded), with dawn and dusk transitions between them.
  - Sunrise is 05:00 and sunset 20:00; dawn and dusk last 90 seconds each, within the 10-minute day (placeholder tuning values).
  - **For now, night changes only lighting and ambience (stars and the moon).** Fireflies were tried and removed for now (2026-12-02).
  - **Music and owls** (decided 2026-12-05): Overclear Woodland plays by day and Night over the Steppe by night, crossfading at the change; a track that fades out resumes where it left off. At night, as sunset turns into night (decided 2026-12-06), an owl hoots and then every 25–55 s, with a light echo, combat or not (decided 2026-12-06, replacing "soon after nightfall, not during combat"); crickets chirp now and then in the dark, a few seconds at a time, fading in and out (not during combat) (decided 2026-12-06). Combat music (Blood of the Earth) starts at a random point in the track when a fight starts (an enemy turning on the player, or a hit), fading in almost at once, and can't end while anyone is after him; once no one is, it ends about 1.5 s after the last hit or swing and fades back into the day/night track over about 3 s (decided 2026-12-21, replacing the 2026-12-06 timings).
  - **Built to extend:** the cycle should broadcast the time of day (e.g. a "night started" signal and a current phase) so other systems can react later without changing it. Planned night changes:
    - different creatures and mobs spawning at night;
    - humanoid enemies behaving differently, e.g. sleeping in camps, posting guards, carrying torches;
    - god ties: Dazhbog favors daylight; night creatures and Morana's minions roam at night (see `factions.md`).

- **Sun** (decided 2026-12-02): the sun always has a soft glow and aura, with no crisp edge, at every time of day.
- **Moon and stars** (decided 2026-12-18): a moon crosses the night sky along the sun's path (rising at dusk, setting at dawn), drawn from the user's painted moon (a face in it) with a soft, cool glow; it is softly blurred, leans as it crosses, and about 60% of nights has a faint, small ring halo (decided 2026-12-18, smaller and fainter 2026-12-22). Clouds hide the moon like the sun, and hide the stars (none from mostly cloudy or in rain); no stars show around the moon.
- **Wind** (decided 2026-12-18): its strength comes from the weather (calm when clear, strong in heavy rain), gusting around it, and it may turn around when the weather changes. It sways trees and bushes, drives the clouds, rain and falling leaves, and in a stronger wind (above 0.2) faint bokeh motes blow across the screen, more of them the stronger it is.
- **Camera look** (decided 2026-12-02): two prominent vignettes and a slight desaturation over the world give it a grittier, less colorful look; the HUD keeps full color. Distant layers fade only slightly toward the sky color, and the sun's lens flare and bokeh stay very low-key, with its rays behind the sun disk. A subtle film grain covers the whole picture (not the HUD) for a grittier look (decided 2026-12-02). Far mountains (the user's painting) stand behind the world with slow parallax, and painted hills in front of them show only when the player is high up (decided 2026-12-18 and 2026-12-22). Large, blurred, dark trees stand in the foreground, their tops just showing at the bottom of the screen (decided 2026-12-21). The ground darkens with depth, and stones of varied size and darkness are set in its dirt in small clusters, never many big ones together (decided 2026-12-21 to 2026-12-23). For now the desaturation and grain strengths are on test sliders, from off to maximum, while the look is tuned; both default to 20%.

**TBD:** Whether the player can sleep/skip time; whether the cycle continues underground (and how caves are lit); whether light sources the player carries (a lantern?) matter for gameplay.

## 3. A living world (decided)

The world should feel alive, with a sense of **growth, decay and unpredictability**.

Ideas to explore (**TBD**):
- **Growth:** plants and forests regrow over cleared or burned land; villages rebuild; favored gods make their domains flourish.
- **Decay:** pollution spreads from industrial zones, poisoning water and land; corpses, gibs and ruins rot over time; angered gods blight their domains.
- **Unpredictability:** random events (storms, spirit sightings, raids, a god's omen), wandering creatures, weather and day/night that change how areas play.
- **Foliage reacts** (decided 2026-12-02): bushes wobble when walked or run through. Leaves fall from trees and drift down on the wind, lying on top of whatever they land on, mesa tops included (decided 2026-12-18).
- **Player impact:** the player's choices (gods served or destroyed, Church standing, industry helped or sabotaged) visibly change regions over time.

**Constraint:** world state that changes over time has to be saved per chunk and survive chunk streaming. Plan the save format with that in mind.

## 4. Weather & atmosphere

Rain, snow, wind, fog banks and storms as parallax/particle layers; they set mood and tie into god omens (Perun's storms, Stribog's winds, Morana's blizzards). **TBD:** snow, fog banks, storms and the god ties.

- **Clouds** (decided 2026-12-06): faint painted clouds drift across the sky behind the world, nearer (bigger) ones faster, moving with the wind (faster in a stronger wind), slightly soft, with a little parallax against the sky and stars. They show more by day than at night and take the time of day's colour.
- **Weather stages** (decided 2026-12-06): clear, partly cloudy, mostly cloudy, light rain and heavy rain, changing gradually (clouds build before rain falls). For now the weather comes and goes on its own, at random, for testing.
  - The cloudier it is, the less the sun shows, the greyer and less colourful the sky and landscape look (overcast), the more clouds fill the sky, and the more faint, large clouds drift over the foreground too.
  - **Rain:** faint lines fall from the sky, slanted by the wind; some land on the landscape (with a tiny splash), others cross the whole screen without hitting anything. Rain sounds play while it rains, louder the heavier it is, and thunder cracks now and then in heavy rain.

## 5. Creatures

Candidate creatures and figures (draw from primary folktale collections, e.g. Afanasyev, rather than modern adaptations). Some may serve as gods' minions (`factions.md`):

- **Leshy** — forest spirit, misleads travelers
- **Rusalka** — water spirit of drowned women
- **Vodyanoy** — water spirit that drowns people
- **Kikimora** — malevolent house spirit
- **Domovoi** — house guardian spirit
- **Baba Yaga** — witch in the hut on chicken legs
- **Koschei the Deathless** — sorcerer whose death is hidden elsewhere
