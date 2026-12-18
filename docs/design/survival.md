# Strannik 2D — Survival & Resource Gathering

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_Ported from the 3D project (`strannik-2`) on 2026-12-01 and adapted for 2D. The two projects are separate: changes here don't apply to the 3D game, and vice versa._

## 1. Role (decided)

Exploration phases include **gathering resources and surviving**. Survival supports the pacing (tense, quiet exploration between fights) and feeds the shared progression (`overview.md`, sandbox loop).

**Foraging** (decided 2026-12-16): berries (cranberries, blueberries) grow on about 45% of bushes, 1–3 to a bush, and are picked by looting it; they heal when eaten.

**Healing** (decided 2026-12-18): no regeneration; food and other over-time consumables are how the player heals between fights (with hearts and level-ups). See `combat.md`, Health & death.

## 2. Open questions (TBD)

- **Survival needs:** which exist (hunger, warmth, sanity/fear, or health only?).
- **Resources:** what exists and what it's used for. Good candidates feed systems that already exist: crafting, offerings to gods, jetpack fuel, ammo.
- **Harshness:** how punishing survival is. Keep it light enough that it supports the pacing rather than becoming a chore.
- **Links to other systems:** e.g. Morana's curse drains stamina and jetpack fuel; Mokosh's boons improve healing (`factions.md`).
