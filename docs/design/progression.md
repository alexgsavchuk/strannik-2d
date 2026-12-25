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

**XP (decided):** kills grant XP, shown as a popup over the body; headshot kills grant 5× as much. Each enemy kind has its own XP (bandits 25); the popup is a light blue "+25 XP" that floats up out of the body (decided 2026-12-07). Nothing collects it yet. Level curve: each level needs more XP than the last (placeholder until balancing).

**TBD:** Skill tree branches; what a level-up grants.

## 2. Loot & items

- **Pickups: gold and gems** (decided): enemies throw out loot on death (a few gold coins, and sometimes a gem). Items fly out, land on the ground, glint, and are collected automatically and instantly when the player comes close, with a sparkle flash and a "+1 gold" / "+1 gem" popup. Coins from a dying enemy grow in as they burst out, bounce, and can be collected once they have first landed (decided 2026-12-04); they never land inside walls, and near a wall they fly away from it (decided 2026-12-05).
- **Scattered gold** (decided 2026-12-02): gold coins also lie scattered in the world. Coins spin, glow faintly gold and cast a soft gold light (most visible at night), shimmer white, sparkle and hop now and then; collecting one makes a brief gold glow and light flash, a quick spinning flash at a random angle, and a few small sparks that fall, with no popup text (decided 2026-12-02, replacing the "+1 gold" popup for coins).
- **Data-driven** (decided): every item is defined as data, not hard-coded.
- **Item fields** (decided 2026-12-03): name, type (treasure, belt, ammo…), rarity, material (for crafted items), description and worth in gold. Some items stack.
- **Materials** (decided 2026-12-07): an item has one material, never a mix. For now: Cloth, Leather, Iron, Wood.
- **Weapons and shields** (decided 2026-12-07): items too, typed "Melee" or "Shield" with no subtype (not "Sword", "Buckler"). First ones: the Iron Sword and the Buckler, both Iron.
- **Rarity** (decided 2026-12-03): common, uncommon and rare for now, plus junk for next-to-worthless items such as droppings (decided 2026-12-06).
- **Tooltips** (decided 2026-12-03): hovering an item shows its name, rarity, type, material (just the name, e.g. "Iron", without "Material:"; decided 2026-12-07), description and worth; for a stack, the total worth with one item's worth after it in parentheses.
- **Gold** (decided 2026-12-03): the gold count is shown at the bottom of the backpack panel.
- **Loot feedback** (decided 2026-12-16): emptying a bush or crate that held something pops a green check over it with a brief green glow (UI, over weather and night); trying to loot one with nothing in it pops a grey X instead and opens nothing (decided 2026-12-18). Things that can be picked up or foraged (not crates) give off faint white sparkles drifting up, which stop once taken (decided 2026-12-22). Item tooltips show stat lines: a weapon's damage per hit, a food's healing.
- **Looting** (decided 2026-12-03): looting something (a corpse, chest, bush…) opens a loot window listing each stack (icon, name, type); items are taken with Loot All, or per row: double-click or Shift-click takes the whole stack into the backpack, dragging places it in a chosen slot; a single click and a right-click do nothing (decided 2026-12-03; right-click no longer takes one, 2026-12-05). Taking loot into the backpack (or onto the body) and equipping an item make a sound (decided 2026-12-06), and so does taking an item out of the equipment or off the quick belt (decided 2026-12-07).
- **TBD:** Where gems are shown and what gold and gems are spent on; drop amounts move into loot tables once those exist.
- **To define:** base weapon types, stat affixes, loot tables per enemy/area.

## 3. Inventory (decided)

- **Equipment slots** on the character for weapons and gear.
- **Backpacks/bags** add carrying slots, WoW style; better bags are themselves loot.
- **Stashes** at hubs for long-term storage.
- **Windows** (decided 2026-12-03): a character frame is always shown top-left; it will show the level and other character stats, but for now it shows nothing (the level number is hidden, decided 2026-12-06); Equipment (E) and Backpack (B) windows open and close with their key, and are open when the game starts (decided 2026-12-07). The quick bar (see `combat.md`) is always shown at the bottom middle; a gun on it shows the ammo the player has for it (loaded rounds included) small in its slot's bottom-right corner, red at 0 (decided 2026-12-18). Food working over time shows as small icons under the level bar (see `combat.md`, Health & death). Windows can be dragged, stay on screen with a margin, never overlap, and close with their X, their key, or Esc (all at once). With no window open, Esc brings back the equipment and backpack windows it last hid (never loot) (decided 2026-12-23).
- **Controls** (decided 2026-12-03): drag or click to move a stack (onto the same item merges, onto another swaps); Shift-click takes half; right-click takes one (again: one more); double-click equips or unequips. A worn bag can't be taken off while its contents would have nowhere to go. While an item is held, the cursor is a grabbing hand and the empty slot it would drop into is darkened.
