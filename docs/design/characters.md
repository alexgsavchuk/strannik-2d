# Strannik 2D — Characters, Animation & Gear Layering

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). **TBD** marks open decisions._

_New for the 2D project (2026-12-01)._

## 1. Limb-based characters (decided)

- Every humanoid is built from **separate painted sprites** for the body and limbs (head, torso, pelvis, upper/lower arms, hands, upper/lower legs, feet).
- Sprites are attached to a **2D skeleton** and animated by moving bones, not by drawing frames.
- Tool (decided): **Godot's built-in 2D skeleton** (Skeleton2D / Bone2D); no external animation tool.

**Why this suits the game:**
- **Aiming:** the arms and head can rotate toward the cursor on top of any run/jump animation (360° aim, see `combat.md`).
- **Gore:** a body that's already in pieces can come apart. Dismemberment, gibs and ragdolls reuse the same limb sprites.
- **Variety:** one skeleton and one animation set can drive many characters (the Strannik, Stalkers, villagers, soldiers) with different sprites.

## 2. Gear layering (decided)

- Armor, clothing and gear are **overlaid on top of the core body and limb sprites**. Each piece of gear is a set of sprites attached to the same bones as the body part it covers.
- Equipping gear changes how the character looks, so loot is visible on the character.
- Gear is data: each item defines which body slots it covers and which sprite goes on which bone.

- **Gear can hide the body underneath** (decided 2026-12-01): a piece can layer on top, **partially hide** the body part beneath it, or **fully hide** it (e.g. a full helmet replacing the head sprite). Hiding the body is common, not an exception. Each gear piece's data says, per body part it covers, whether it layers, hides part of it, or hides it fully.

**TBD:**
- Gear slots (e.g. head, torso, arms, hands, legs, feet, back, cloak?), and whether one item can cover several.
- How partial hiding works for the artist: e.g. alternate cut-down body sprites (a "bare neck" head under an open helmet), or masking.
- Whether enemies' gear can be **knocked off or destroyed** by hits (helmets flying off, armor breaking) — strong visceral feedback.
- How dismemberment treats gear (does the armored arm come off with its armor?). If gear is knocked off, the body part it fully hid becomes visible again, so every hidden body part still needs a sprite.
- Non-humanoid creatures (Leshy, serpents, Rusalki...): their own skeletons, or frame-by-frame animation where limbs don't fit.

## 3. Facing & body language

- Characters face left or right (the whole rig flips). The player faces the cursor.
- **Backtracking** (decided 2026-12-02): moving away from the cursor doesn't turn the character around. They keep facing the cursor and step backward, animated, at a slower speed.
- **Falling** (decided 2026-12-02): the character raises his arms while falling, from a jump or off a ledge.
- **Wall bounce** (decided 2026-12-02): running into a wall bounces the character back a little.
- **Dust** (decided 2026-12-02): small puffs of dust rise from the feet on landing and with each step, stronger when running.
