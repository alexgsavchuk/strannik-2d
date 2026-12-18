# Items

Item data, inventories and the player's worn items. The HUD side is in `hud.md`.

## Files

| File | What |
|---|---|
| `scripts/items/item_definition.gd` | `ItemDefinition` (Resource): one kind of item |
| `scripts/items/over_time_effects.gd` | `OverTimeEffects`: the player's running heal-over-time effects from food (see `characters.md`, "Health and death") |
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
| `type` | Treasure, Ammo, Backpack, Belt, Head, Face, Neck, Shoulders, Chest, Hands, Legs, Feet, Ring, Trinket, Melee (`WEAPON`), Shield, Firearm (`FIREARM`, since 2026-12-09), Food (`FOOD`, since 2026-12-16; nothing eats it yet) (new types go last so saved values keep their meaning) |
| `rarity` | Common, Uncommon, Rare, Junk (next to worthless, e.g. the poop; since 2026-12-06, last in the enum so saved values keep their meaning) |
| `material` | For crafted items, e.g. "Iron", "Wool" (empty: not applicable) |
| `subtype` | Detail after the type, e.g. "9mm" (empty: none) |
| `description` | Tooltip text |
| `worth` | Gold, for one item |
| `max_stack` | Most per slot (1: doesn't stack) |
| `icon` | Slot picture |
| `gear` | `GearDefinition` drawn on the rig when worn (none: nothing shows) |
| `bag_slots` | Backpack slots it gives when worn on the back |
| `hand_item` | What it is in the hand (`HandItem`: `MeleeWeapon`, `Shield`, `Gun`); an item with one goes on the quick belt (see `combat.md`) |
| `heal_amount` | Use group (since 2026-12-16): health eating it restores at once (berries 10) |
| `heal_per_second`, `heal_duration` | Use group (since 2026-12-18): then this much health a second for this long (berries 1 for 600 s); 0: none. `heals_over_time()` |
| `use_cooldown` | Seconds before it, or anything in its `cooldown_group`, can be used again (berries 4) |
| `cooldown_group` | Items sharing a cooldown (empty: its own; both berries `&"food"`, so eating one puts all food on cooldown) |
| `bush_textures` | Forage group (since 2026-12-16): sprites drawn on a bush bearing it (one picked per bush; see `world_generation.md`, "Berries on bushes") |
| `held_texture`, `held_scale` | The sprite in the hand while it is eaten, and its size (berries: `assets/items/held/*_held.png`, cut from the user's art, at 1.3 so the bunch shows around the fist) |

- **Stat lines** (since 2026-12-16): `get_stat_lines()` for the tooltip: a `MeleeWeapon`'s "9–11 damage" (a quick swing: `base_damage × quick_damage_scale`; charged damage isn't shown), a `Gun`'s "16–20 damage" (a shot), each ± its `damage_variance` and rounded as hits are; a food's "+N health instantly" ("Restores N health" until 2026-12-18) and, on its own line, "1 health/sec for 10 mins" (`get_heal_over_time_line()`: whole rates without decimals, the length by `duration_text`: whole minutes as "N min(s)", else "N sec(s)"); its cooldown isn't shown. `time_left_text` ("9 min 30 sec", rounded up) and `time_left_short` ("9m" whole minutes, under a minute "45s") are for the effect icons. Worked out from the data, so they follow any change to it.
- **Consumables** (since 2026-12-16): `is_consumable()` (type FOOD); `cooldown_key()` (the group, or the item). `PlayerInventory.fits_belt` takes them, so food goes on the quick belt.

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
| Revolver | Firearm | Common | Iron | 120 | 1 | hand item `resources/combat/revolver.tres` (since 2026-12-09; icon: the user's revolver art scaled to 30 px wide, centred in `slot_empty.png`) |
| Cranberries | Food | Common | – | 2 | 20 | `cranberries.tres` (since 2026-12-16; icon cut from the user's two-icon strip, frame included) |
| Blueberries | Food | Common | – | 2 | 20 | `blueberries.tres` (likewise) |

## Inventories

- **Adding:** `Inventory.add(item, count)` tops up existing stacks first, then fills empty slots, and returns how many didn't fit.
- **Ammo** (since 2026-12-09): `PlayerInventory.count_ammo(subtype)` sums the backpack's Ammo stacks with that subtype; `use_ammo(subtype, count)` takes rounds from the last such stacks first (emptied stacks leave their slot). It is the player's `PlayerCombat.ammo_provider`: each gunshot uses up one round (see `combat.md`).
- **Other methods:** `take(index)`, `set_stack(index, stack)`, `resize(capacity)`, `compact()`, `used()`, `first_empty()`, `is_empty()`. Every change emits `changed`.
- **PlayerInventory:**
  - `starting_equipment` is worn at start: each item goes in its type's first slot, and its `gear` is equipped on `equipment` (`Rig/Equipment`).
  - Wearing a bag resizes the backpack to its `bag_slots`.
  - `starting_backpack` (ItemAmounts) is added to the backpack (the player: 17 red gems, 9 green gems, a red sash, 120 rounds, and since 2026-12-16 8 cranberries and 6 blueberries).
  - `pick_up(stack)` adds a stack to the backpack.
  - **Quick belt stacks** (since 2026-12-16): each belt slot has an item and a count (`get_quick_count(i)`, `set_quick(i, item, count = 1)`): hand items are always 1, food stacks up to its `max_stack`.
  - **Using food** (since 2026-12-16): `use_quick(i)` (its key, through `PlayerCombat.quick_slot_pressed`, or a double click on the belt) and `use_backpack(i)` (a double click in the backpack) take one and call `_use`: the item's cooldown starts, `PlayerCombat.eat(item)` plays the eating, `item_used(item)` is emitted. Refused (`can_use`) while its cooldown runs or the hands aren't free (`PlayerCombat.can_eat()`). The health comes when it is swallowed (`PlayerCombat.ate`, see `combat.md`).
  - **Cooldowns** (since 2026-12-16): `_cooldowns` (cooldown key -> [seconds left, total]), counted down in `_process` (game time); cleared by `reset_to_start`. `get_cooldown(item)` is the share left (1 just used, 0 ready); for an item with a hand item it asks `PlayerCombat.get_item_cooldown` (a gun in hand: the wait between shots, or the reload left). The HUD shows it (`hud.md`, "Cooldown cover").
  - `reset_to_start()` (since 2026-12-14, for a lost run, see `nav.md`): empties the quick belt, the backpack and every worn slot (taking the gear off the rig), then gives the starting equipment, backpack and belt again and emits `equipment_changed`.
  - `set_worn(slot, item)` puts an item on (or null: off) and swaps its rig gear. It returns false if the item doesn't fit the slot, or for the back slot if the bag would be removed or is smaller than what's carried. `fits(item, slot)` checks the slot.
- **The player starts with:**
  - Worn: Small Backpack and Green Sash.
  - In the backpack: Red Gem ×17, Green Gem ×9, Red Sash, Iron 9mm Rounds ×120, Iron Sword, Buckler and (since 2026-12-09) Revolver.
- **LootTable.roll(rng):** fills an `Inventory` of `capacity` (8) slots. Each chosen entry gives `min_count`–`count` of its item.
  - `mode` PICK_SOME picks `min_picks`–`max_picks` different entries. Bushes use this: 1–3 of red gem ≤3, green gem ≤3, rounds ≤20, red sash.
  - `mode` EACH_BY_CHANCE rolls every entry on its own `chance`, so the result may be empty.
  - Crates use EACH_BY_CHANCE: red gem 25%, green gem 25%, rounds 6–24 at 70%, red sash 8%, green sash 8%. About 1 crate in 7 is empty.

## Not built yet

- Dropping items.
- Using ammo.
- Selling (what `worth` is for).
- Item drops in the world.
