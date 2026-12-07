# Items

Item data, inventories and the player's worn items. The HUD side is in `hud.md`.

## Files

| File | What |
|---|---|
| `scripts/items/item_definition.gd` | `ItemDefinition` (Resource): one kind of item |
| `scripts/items/item_stack.gd` | `ItemStack`: an item and a count, in one slot |
| `scripts/items/inventory.gd` | `Inventory`: fixed slots of stacks (backpack, loot contents) |
| `scripts/items/item_amount.gd` | `ItemAmount` (Resource): an item and a count, for starting items and loot tables |
| `scripts/items/loot_table.gd` | `LootTable` (Resource): rolls an `Inventory` of loot |
| `scripts/items/player_inventory.gd` | `PlayerInventory` (node `Player/Inventory`): worn items and backpack |
| `resources/items/*.tres` | The items, `test_bush_loot.tres` and `test_crate_loot.tres` |
| `assets/items/icons/` | Item icons, 40 × 40, slot background included. New icons are drawn on the empty slot frame `slot_empty.png` (cropped from the user's icon strip), the item centered and a little smaller than the frame (the poop: 26 px) |

## ItemDefinition

| Field | Meaning |
|---|---|
| `display_name` | Shown name |
| `type` | Treasure, Ammo, Backpack, Belt, Head, Face, Neck, Shoulders, Chest, Hands, Legs, Feet, Ring, Trinket |
| `rarity` | Common, Uncommon, Rare, Junk (next to worthless, e.g. the poop; since 2026-12-06, last in the enum so saved values keep their meaning) |
| `material` | For crafted items, e.g. "Iron", "Wool" (empty: not applicable) |
| `subtype` | Detail after the type, e.g. "9mm" (empty: none) |
| `description` | Tooltip text |
| `worth` | Gold, for one item |
| `max_stack` | Most per slot (1: doesn't stack) |
| `icon` | Slot picture |
| `gear` | `GearDefinition` drawn on the rig when worn (none: nothing shows) |
| `bag_slots` | Backpack slots it gives when worn on the back |

- **Where a type is worn:** `TYPE_SLOTS` maps each type to its equipment slots: back, waist, head, face, neck, shoulders, chest, hands, legs, feet, trinket, and ring_1 / ring_2 for rings. Treasure and ammo can't be worn.

## The items

| Item | Type | Rarity | Material | Worth | Stack | Gear |
|---|---|---|---|---|---|---|
| Red Gem | Treasure | Uncommon | – | 220 | 100 | – |
| Green Gem | Treasure | Uncommon | – | 180 | 100 | – |
| Iron 9mm Rounds | Ammo (9mm) | Common | Iron | 5 | 250 | – |
| Green Sash | Belt | Common | Wool | 12 | 1 | `belt_sash_green.tres` |
| Red Sash | Belt | Common | Wool | 15 | 1 | `belt_sash_red.tres` (same placement as the green one) |
| Blue Sash | Belt | Common | Wool | 14 | 1 | `belt_sash_blue.tres` |
| White Sash | Belt | Common | Linen | 10 | 1 | `belt_sash_white.tres` |
| Black Sash | Belt | Common | Wool | 13 | 1 | `belt_sash_black.tres` |
| Gray Sash | Belt | Common | Wool | 8 | 1 | `belt_sash_gray.tres` |

The blue, white, black and gray sashes (2026-12-06; same placement as the red one) are recoloured from the red sash's art, worn sprite and icon: each sash pixel takes the new colour × its brightness relative to the sash's average, with the contrast softened for white. Only bandits wear them so far (`characters.md`, NPC look); they are in no loot table yet.
| Small Backpack | Backpack | Common | Canvas | 30 | 1 | `backpack_small.tres`, 28 bag slots |

## Inventories

- **Adding:** `Inventory.add(item, count)` tops up existing stacks first, then fills empty slots, and returns how many didn't fit.
- **Other methods:** `take(index)`, `set_stack(index, stack)`, `resize(capacity)`, `compact()`, `used()`, `first_empty()`, `is_empty()`. Every change emits `changed`.
- **PlayerInventory:**
  - `starting_equipment` is worn at start: each item goes in its type's first slot, and its `gear` is equipped on `equipment` (`Rig/Equipment`).
  - Wearing a bag resizes the backpack to its `bag_slots`.
  - `starting_backpack` (ItemAmounts) is added to the backpack.
  - `pick_up(stack)` adds a stack to the backpack.
  - `set_worn(slot, item)` puts an item on (or null: off) and swaps its rig gear. It returns false if the item doesn't fit the slot, or for the back slot if the bag would be removed or is smaller than what's carried. `fits(item, slot)` checks the slot.
- **The player starts with:**
  - Worn: Small Backpack and Green Sash.
  - In the backpack: Red Gem ×17, Green Gem ×9, Red Sash, and Iron 9mm Rounds ×120.
- **LootTable.roll(rng):** fills an `Inventory` of `capacity` (8) slots. Each chosen entry gives `min_count`–`count` of its item.
  - `mode` PICK_SOME picks `min_picks`–`max_picks` different entries. Bushes use this: 1–3 of red gem ≤3, green gem ≤3, rounds ≤20, red sash.
  - `mode` EACH_BY_CHANCE rolls every entry on its own `chance`, so the result may be empty.
  - Crates use EACH_BY_CHANCE: red gem 25%, green gem 25%, rounds 6–24 at 70%, red sash 8%, green sash 8%. About 1 crate in 7 is empty.

## Not built yet

- Dropping items.
- Using ammo.
- Selling (what `worth` is for).
- Item drops in the world.
