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

**TBD:**
- Gear slots (e.g. head, torso, arms, hands, legs, feet, back, cloak?), and whether one item can cover several.
- Whether gear can **hide** the body part underneath (a full helmet replacing the head sprite) or only layer on top.
- Whether enemies' gear can be **knocked off or destroyed** by hits (helmets flying off, armor breaking) — strong visceral feedback.
- How dismemberment treats gear (does the armored arm come off with its armor?).
- Non-humanoid creatures (Leshy, serpents, Rusalki...): their own skeletons, or frame-by-frame animation where limbs don't fit.

## 3. Facing & body language

- Characters face left or right (the whole rig flips). The player faces the cursor.
- **TBD:** whether walking backwards while aiming behind is allowed (and animated), or the character turns around.
