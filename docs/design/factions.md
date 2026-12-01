# Strannik 2D — Factions, Gods, Favor & Wrath

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions; per-god details are **drafts** to revise._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

Implementation plan for this system (not built yet): `docs/tech/factions.md`.

## 0. Factions overview (decided 2026-11-11)

The gods are factions inside a broader **faction system**. The standing model and relationship web in this doc apply to **every** faction. Gods add extra layers on top: omens, boons, curses, minions and a physical form.

- **Neutral by default:** factions don't attack the player by default.
- **Hostile at bad standing:** once the player's standing with a faction drops low enough, its members turn hostile on sight (see 2.1).
- The **relationship web** covers all factions, so helping one can anger its enemies.

Candidate factions (**TBD**: confirm the list):

| Faction | Notes |
|---|---|
| Each of the 7 gods | Their minions and followers |
| The Church | Priests, monasteries, zealots; rival to the old gods (see 2.8) |
| The Imperial Army | The Strannik is a deserter. Do they start hostile, or hunt him only once they learn who he is? |
| Industrialists | Factories, rail, mines; the source of pollution |
| Villagers / peasant communities | Traders, quest givers; may be split by region |
| Bandits / other deserters | Possibly always hostile, or recruitable |
| Wild creatures and spirits | Not part of any faction; dangerous by nature? |

**TBD:** whether the Strannik's crimes (killing faction members, theft, desecration) are witnessed or always known; how the current test-level Stalkers ("Peasants") fit.

Mythology note: the gods' domains below follow the historical sources, which are thin for several of these gods. Where this doc invents something for gameplay (relationships beyond Perun–Veles, minions, boons), treat it as **our design**, not folklore.

---

## 1. Design goals

1. **Scalable:** adding a god or faction is a data + content task (a new definition resource, shrine variant, minion scenes), never a rewrite of the faction system.
2. **Player-driven conflict:** every god can be pleased or angered, and pleasing one usually costs standing with another.
3. **Readable through the world:** standing is shown mainly through omens, backed by a vague menu readout.
4. **Escalation into boss fights:** enough wrath ends with the god's physical form hunting the Strannik.

---

## 2. Favor model

### 2.1 Standing scale

Each god has a **standing** value from **-100 (wrath)** to **+100 (favor)**, starting at **0**.

| Tier | Standing | Effect |
|---|---|---|
| Wrath III | -100 to -75 | God's **physical form** manifests and hunts the player (boss) |
| Wrath II | -74 to -50 | God's **minions** spawn and hunt the player; hostile events |
| Wrath I | -49 to -25 | God's **curse** applies (persistent debuff) |
| Neutral | -24 to +24 | No effect; god's omens are faint |
| Favor I | +25 to +49 | **Minor passive blessing** |
| Favor II | +50 to +74 | **Major passive blessing** |
| Favor III | +75 to +100 | **Active folk-magic ability** unlocked (plus passives) |

Thresholds are tuning values, stored in data and not hard-coded.

**Hostility (decided):** a faction's members (including a god's minions and followers) are not hostile by default. They turn hostile when standing drops below a hostility threshold. **Proposed:** the Wrath I boundary (-25), so a cursed player is also attacked on sight. **TBD:** confirm; whether it varies by faction.

**Decay (decided):** standing fades slightly toward 0 over time, so relationships need upkeep. The decay rate is a tuning value in data. **TBD:** whether decay pauses while a god's physical form is actively hunting the player, so the player can't simply wait out a boss.

### 2.2 Ways standing changes

Every god defines these in data:

- **Shrine interactions:** pray (small +), make an offering (+ scaled by offering value), desecrate or destroy (large −).
- **Valued actions:** things the god likes (e.g. Perun: fighting fairly, defeating strong enemies).
- **Hated actions:** things the god dislikes (e.g. Perun: fleeing combat, lying in dialogue).
- **Quests:** god-specific quests that grant a large + on completion, sometimes a − with rival gods.
- **Killing the god's minions:** − with that god.

### 2.3 Relationship web (ripple effect)

When standing with one god changes by `Δ`, every other god's standing changes by `Δ × relationship(other, source)`.

- Relationship values range from **-1.0** (bitter enemies) to **+1.0** (close allies); 0 means indifferent.
- The ripple happens **once**; it doesn't cascade further. That prevents runaway chain reactions.
- Relationships are stored in data, so adding a god means adding one row/column.

Draft relationship matrix (row god reacts to changes in column god):

| | Perun | Veles | Mokosh | Morana | Svarog | Dazhbog | Stribog |
|---|---|---|---|---|---|---|---|
| **Perun** | — | -0.8 | 0 | -0.2 | +0.4 | +0.3 | +0.4 |
| **Veles** | -0.8 | — | +0.2 | +0.3 | -0.2 | -0.2 | 0 |
| **Mokosh** | 0 | +0.2 | — | -0.5 | +0.2 | +0.3 | 0 |
| **Morana** | -0.2 | +0.3 | -0.5 | — | -0.3 | -0.6 | +0.2 |
| **Svarog** | +0.4 | -0.2 | +0.2 | -0.3 | — | +0.5 | 0 |
| **Dazhbog** | +0.3 | -0.2 | +0.3 | -0.6 | +0.5 | — | 0 |
| **Stribog** | +0.4 | 0 | 0 | +0.2 | 0 | 0 | — |

Example: gaining +20 with Veles gives Perun 20 × -0.8 = **-16**, Morana +6 and Mokosh +4.

Main tensions:
- **Perun vs Veles:** the mythic core rivalry (thunder god vs. serpent of the underworld). The strongest pull in the game.
- **Dazhbog vs Morana:** sun and spring vs. winter and death.
- **Mokosh vs Morana:** life and fate vs. death.
- **Sky gods (Perun, Svarog, Dazhbog, Stribog)** loosely allied; **earth/underworld gods (Veles, Morana)** loosely allied; **Mokosh** sits between.

**TBD:** Should relationships be symmetric (the draft is, mostly)? Can story events shift relationships?

### 2.4 Showing standing (omens + menu)

- **Omens in the world**, intensity scales with tier (positive or negative):
  - Weather, light, wind and fog changes near the player
  - Animals (crows, snakes, wolves, cattle) behaving strangely
  - Audio: whispers, thunder, distant bells, spinning-wheel creaks
  - Shrine reactions: candles lighting or guttering out, carvings bleeding
- **Menu readout:** each god shows a **vague tier** in words, not numbers, e.g. "Perun watches you with approval" / "Veles's patience is thinning" / "Morana hungers for you".
- **Warning omens** before each wrath tier, so the player can react (make an offering, finish a quest) before a curse or a manifestation hits.

### 2.5 Boons

- **Favor I–II:** passive blessings (stat buffs, on-hit effects, world interactions).
- **Favor III:** an **active folk-magic ability** on a cooldown.
- **Stacking (decided):** there is no slot limit. Passive blessings and active abilities from every god the player has enough favor with all apply at once. The relationship web is what keeps this in check, since it's hard to stay in favor with rival gods at the same time.
- **Balance note:** a player who keeps several allied gods happy (e.g. the sky gods) could become very strong. Tune boon strength and decay with that in mind.

### 2.6 Escalation when wrath grows

1. **Curse** (Wrath I): persistent debuff, removable by raising standing.
2. **Minions and events** (Wrath II): the god's creatures hunt the player; hostile events trigger in the god's domain.
3. **Physical form** (Wrath III): the god manifests and attacks. This is a boss encounter that can happen in the open world, not only in an arena.

### 2.7 Destroying a god (decided)

When the player defeats a god's physical form:

- **The god is destroyed permanently** and no longer appears in the game: no omens, boons, curse, quests or manifestations.
- The player gains a **permanent boon** taken from the god. **TBD:** what each god's perma-boon is.
- The player gains **favor with the Church** (section 2.8).
- The destroyed god is **removed from the relationship web**, so actions no longer ripple to or from it.

**TBD:** What happens to the destroyed god's shrines (ruins? converted to chapels?), its remaining minions (vanish, go feral, or join another god?), and its quests in progress. Whether its rivals react (e.g. Veles rewarding the player for destroying Perun). Whether destroying every god is possible, and what that means for the story.

### 2.8 The Church (decided: rival to the old gods)

The 19th-century Orthodox Church is a **rival force** to the whole pantheon.

- Destroying a god's physical form grants Church favor.
- **Suggested model:** treat the Church as one more "power" in the same favor system, with its own standing, shrines (churches, chapels, wayside crosses), valued and hated actions, quests, boons, curse and enforcers. It sits in the relationship web with a negative weight toward every god, so pleasing the old gods lowers Church standing and vice versa. This keeps one system instead of two.
- **TBD:** Church boons and abilities; what Church wrath looks like (inquisitors, zealot militias, excommunication from church-run hubs and traders?); whether the Church has a "physical form" or a human leader as its final threat; the Church's role in the story.
- **Sensitivity note:** the Church here is a fictional, in-world faction. Keep it grounded in the setting's themes (old faith vs. new) and avoid mocking real religious practice.

---

## 3. The pantheon (drafts)

Each profile: domain · shrine · pleases · angers · quests · boons · curse · minions · wrath events · physical form.

### 3.1 Perun — thunder, war, the sky

- **Domain:** storms, lightning, war, oak trees, the high places. Upholder of order and oaths.
- **Shrine:** a sacred oak on a hilltop, axes buried in its roots, scorched by lightning.
- **Pleases:** fighting strong enemies head-on; killing Veles's serpents and creatures; keeping promises in dialogue; offerings of weapons.
- **Angers:** fleeing from combat; breaking oaths; destroying oak shrines; siding with Veles.
- **Quests:** hunt a serpent hiding in the marsh; defend a hill fort through a storm; recover a stolen ceremonial axe.
- **Passive boons:** chance for critical hits to call down lightning; resistance to stun.
- **Active ability:** *Thunder Strike* — call a lightning bolt at the crosshair, chaining between enemies.
- **Curse:** lightning seeks the player during storms; metal weapons occasionally jam or overheat.
- **Minions:** a ghostly war-host (spectral warriors of a fallen druzhina); storm hounds. _(invented for gameplay)_
- **Wrath events:** sudden storms that strike near the player; fort garrisons turn hostile.
- **Physical form:** a towering bearded warrior wreathed in storm cloud, with an axe and a chariot of thunder.

### 3.2 Veles — underworld, cattle, magic, wealth

- **Domain:** the underworld and the dead, water and marsh, cattle, wealth, magic, trickery. Often a serpent or dragon in myth.
- **Shrine:** a root-tangled stone in a marsh or at a riverbank, ringed with animal skulls and coins.
- **Pleases:** offerings of wealth (gold, livestock); sparing tricksters; exploring the underworld; befriending Leshy and water spirits.
- **Angers:** killing his creatures; serving Perun; draining marshes or cutting sacred groves.
- **Quests:** guide a lost soul to the underworld; recover a cattle herd stolen by bandits; outwit a rival sorcerer.
- **Passive boons:** better loot and more gold from kills; faster swimming and a longer breath underwater.
- **Active ability:** *Serpent's Coil* — summon spectral serpents that bind and drain enemies.
- **Curse:** loot rots or corrupts in the backpack; the dead don't stay down (killed enemies sometimes rise).
- **Minions:** serpents, the Vodyanoy, drowned dead, Leshy-led forest beasts.
- **Wrath events:** marshes flood; cattle and wolves turn on the player; fog thickens with things moving in it.
- **Physical form:** a huge horned serpent-dragon with a bearded, half-human face, rising from black water.

### 3.3 Mokosh — earth, fate, spinning, women

- **Domain:** moist mother earth, fertility, fate (spinning the thread of life), women, wells and springs, the household.
- **Shrine:** a wooden figure beside a well or spring, hung with spun thread, cloth and grain.
- **Pleases:** offerings of thread, cloth, grain; protecting women and villages; cleansing poisoned wells and springs; not wasting life.
- **Angers:** desecrating wells; slaughtering villagers or non-hostile animals; serving Morana.
- **Quests:** find a missing midwife; heal a blighted field; unravel a cursed thread of fate.
- **Passive boons:** health regeneration; healing items more effective; chance to "cheat fate" and survive a killing blow once per region.
- **Active ability:** *Thread of Fate* — briefly slow time around the player, or rewind a few seconds of damage taken.
- **Curse:** healing reduced; random "bad luck" events (weapon slips, missed dodges).
- **Minions:** Kikimory (spirits that spin through the night); twisted earth-spirits. _(Kikimora's association with spinning is folklore; tying her to Mokosh is our design.)_
- **Wrath events:** crops wither, wells run with blood, villagers refuse to trade.
- **Physical form:** a vast faceless woman made of earth, roots and thread, with spindles for hands.

### 3.4 Morana — winter and death

- **Domain:** winter, death, the end of seasons, cold, nightmares. In folk ritual, her straw effigy is burned or drowned to welcome spring.
- **Shrine:** a straw effigy frozen in ice, surrounded by bones and black ribbons.
- **Pleases:** killing in great numbers; offerings of the dead's belongings; letting fires die; burying the dead in her rites.
- **Angers:** burning or drowning her effigies; resurrecting or saving the dying; serving Dazhbog or Mokosh.
- **Quests:** bring a winter to a village that refuses to die; collect the last breaths of the dying; end a cursed spring festival.
- **Passive boons:** cold resistance; enemies killed near the player chill nearby foes; lifesteal at night.
- **Active ability:** *Deathfrost* — a freezing wave that slows and shatters weakened enemies.
- **Curse:** constant cold drains stamina and jetpack fuel faster; fires burn out quickly.
- **Minions:** Rusalki (spirits of the drowned dead); frozen corpses; winter wraiths.
- **Wrath events:** sudden blizzards; fog freezes, slowing everything; the dead whisper the player's name.
- **Physical form:** a skeletal pale woman in black rags of frozen ribbon, with a sickle, trailing snow.

### 3.5 Svarog — fire and the forge

- **Domain:** celestial fire, smithing, craft, law of the forge. Father of Dazhbog in some sources.
- **Shrine:** an old forge or a stone hearth with an eternal flame and an anvil.
- **Pleases:** crafting and upgrading gear; offerings of ore and fine weapons; keeping fires lit; restoring old forges.
- **Angers:** destroying weapons and gear; extinguishing sacred fires; serving Morana.
- **Quests:** relight a dead village forge; retrieve sky-iron from a meteor crater; temper a blade in a dragon's fire.
- **Passive boons:** better crafting results; weapons take less durability damage; fire damage on melee.
- **Active ability:** *Forge Heart* — temporarily supercharge equipped weapons with fire damage.
- **Curse:** gear degrades faster; crafting can fail; weapons overheat.
- **Minions:** fire spirits; Zmei (fire-breathing serpents) at higher wrath.
- **Wrath events:** forest fires; forges and industrial zones turn hostile, machinery erupts.
- **Physical form:** a giant smith of molten iron and ash, wielding a burning hammer.

### 3.6 Dazhbog — the sun and prosperity

- **Domain:** the sun, light, warmth, giver of wealth and good fortune.
- **Shrine:** a sunwheel carving on a stone facing the dawn, with honey and bread offerings.
- **Pleases:** exploring by day; purging darkness (killing night creatures, lighting dark places); generosity to the poor; offerings of honey, bread, gold.
- **Angers:** extinguishing light; robbing the poor; serving Morana.
- **Quests:** return the sun to a valley locked in endless night; escort a pilgrimage to a sun shrine; destroy a nest of night creatures.
- **Passive boons:** damage bonus in daylight; light sources last longer; small gold bonus.
- **Active ability:** *Radiance* — a blinding burst of sunlight that stuns enemies and burns undead.
- **Curse:** daylight hurts the player (heat drain); light sources flicker and fail; night lasts longer.
- **Minions:** Poludnitsy (Lady Midday — field spirits that punish those working at noon); sun-scorched husks.
- **Wrath events:** brutal heatwaves; the sun stays hidden for days, letting night creatures roam.
- **Physical form:** a blinding golden rider on a horse of fire, hard to look at directly.

### 3.7 Stribog — the winds

- **Domain:** wind, storms, air. "Grandfather" of the winds in the old epic.
- **Shrine:** a windmill or wind-carved stone on an exposed ridge, hung with ribbons and chimes.
- **Pleases:** traveling far and fast; reaching high places; offerings of feathers and ribbons; freeing caged birds.
- **Angers:** destroying windmills; staying in caves and underground too long; serving Svarog's smoke-belching industry. _(TBD)_
- **Quests:** chase down a runaway whirlwind; reach the highest peak in a region; free a trapped wind spirit.
- **Passive boons:** jetpack fuel efficiency; faster movement speed; less fall damage.
- **Active ability:** *Gale* — a blast of wind that knocks enemies back and deflects projectiles.
- **Curse:** crosswinds throw off aim and the jetpack; projectiles drift.
- **Minions:** whirlwind demons; storm birds. _(invented for gameplay)_
- **Wrath events:** gale-force winds that push the player off ledges; dust storms that blind.
- **Physical form:** an old man of storm cloud with a vast beard of wind, appearing in a tornado.

---

## 4. Open questions

- **TBD:** Each god's permanent boon after destruction.
- **TBD:** Fate of a destroyed god's shrines, minions and quests; rival gods' reactions.
- **TBD:** Church boons, wrath and story role (section 2.8).
- **TBD:** Can the player reach Favor III with rival gods at the same time, or does the web make that effectively impossible?
- **TBD:** Story role of the gods — is the Strannik's journey tied to the pantheon (e.g. a god dying, a war among gods)?
- **TBD:** Stribog's dislikes need work.
