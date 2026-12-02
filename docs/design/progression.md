# Strannik 2D — Progression, Loot & Inventory

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

Not built yet in 2D. The 3D project has a working XP, pickup, loot-table and backpack implementation (`strannik-2/docs/tech/progression-and-loot.md`) worth reusing as a reference.

## 1. Character progression (decided)

Four layers of character growth:

1. **XP and levels** — earned from combat and exploration.
2. **Skill tree** — points spent on levels.
3. **Loot with stats** — weapons and gear (section 2).
4. **Faction favor & wrath** — the gods grant boons or send curses depending on the player's standing with each (`factions.md`).

**XP (decided):** kills grant XP, shown as a popup over the body; headshot kills grant 5× as much. Level curve: each level needs more XP than the last (placeholder until balancing).

**TBD:** Skill tree branches; what a level-up grants.

## 2. Loot & items

- **Pickups: gold and gems** (decided): enemies throw out loot on death (a few gold coins, and sometimes a gem). Items fly out, land on the ground, glint, and are collected automatically and instantly when the player comes close, with a sparkle flash and a "+1 gold" / "+1 gem" popup.
- **Scattered gold** (decided 2026-12-02): gold coins also lie scattered in the world. Coins spin, glow faintly gold and cast a soft gold light (most visible at night), shimmer white, sparkle and hop now and then; collecting one makes a brief gold glow and light flash, a quick spinning flash at a random angle, and a few small sparks that fall, with no popup text (decided 2026-12-02, replacing the "+1 gold" popup for coins).
- **Data-driven** (decided): every item is defined as data, not hard-coded.
- **TBD:** Where gold and gems are shown (HUD) and what they're spent on; drop amounts move into loot tables once those exist.
- **To define:** base weapon types, rarity tiers, stat affixes, loot tables per enemy/area.

## 3. Inventory (decided)

- **Equipment slots** on the character for weapons and gear.
- **Backpacks/bags** add carrying slots, WoW style; better bags are themselves loot.
- **Stashes** at hubs for long-term storage.
