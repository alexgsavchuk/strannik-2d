# HUD windows

The game's HUD: painted wooden windows over the world. Debug panels (wind, time, filters, the info line) are separate, in the test level's `Hud` layer.

## Files

| File | What |
|---|---|
| `scenes/ui/game_hud.tscn` | `GameHud` (CanvasLayer, layer 11) with the four panels as children |
| `scripts/ui/game_hud.gd` | `GameHud`: opens, closes and places the panels |
| `scripts/ui/hud_panel.gd` | `HudPanel` (TextureRect): one window, with title, X button and dragging |
| `scripts/ui/character_frame.gd` | `CharacterFrame`: the top-left frame (and the level number, hidden) |
| `scripts/ui/backpack_panel.gd` | `BackpackPanel`: the gold count (silver coins add 1, gold 5; see `pickups.md`) |
| `scripts/ui/equipment_panel.gd` | `EquipmentPanel`: worn items over their painted slots |
| `scripts/ui/quick_bar.gd` | `QuickBar`: the quick belt's four slots, bottom middle |
| `scripts/ui/loot_panel.gd` | `LootPanel`: "Loot: <name>" title, item rows, Loot All button, auto-close |
| `scripts/ui/item_slot.gd` | `ItemSlot`: one item as a 40 × 40 slot (icon and count) or a loot row (icon, name, type line) |
| `scripts/ui/item_tooltip.gd` | `ItemTooltip`: the item tooltip beside the cursor |
| `scripts/ui/item_hand.gd` | `ItemHand`: the stack on the cursor; moving, splitting, equipping |
| `assets/ui/hud/` | The panel sprites (the loot panel is `item_sack_medium.png`), the X, the Loot All button (normal and hover; its text is painted on), `gold_icon.png` (the backpack's coins, cut out) |

## Panels

| Panel | Opens | Starts at | Text drawn in code |
|---|---|---|---|
| Character frame | Always shown; it can't be closed | Top-left | The top small circle can show the level (`set_level`, 1 for now) with a "Level N" tooltip, but `show_level` is off: hidden since 2026-12-06, so the circle is empty. The big circle and the two lower circles are placeholders. |
| Equipment | `toggle_equipment` (E); open at the start (since 2026-12-07) | Bottom-left corner | "Equipment" |
| Backpack | `toggle_backpack` (B); open at the start (since 2026-12-07) | Bottom-right corner | "Small Backpack" and the gold count beside the coins (`set_gold`). The test level feeds it the collected gold. |
| Quick bar | Always shown; it can't be closed (since 2026-12-07) | Bottom middle (`home_corner` (0.5, 1)) | Nothing: the numbers 1–4 are painted on (`quick_bar.png`, the user's, 174 × 96) |
| Loot | `GameHud.toggle_loot(name, source, looter, contents)` | Top-right corner | "Loot: <name>", and each row's name and type line |

- **Sizes:** `GameHud.ui_scale` is 1.2 screen px per texture px, which makes the equipment and backpack panels 209 × 437. Panel layout values (title band 33 px, offsets, font sizes) are in texture px. `HudPanel.setup` scales them, so text renders at its final size and stays crisp. There's no Control `scale` at rest (the loot panel is scaled only while it animates in and out, see `interaction.md`).
- **Text:** default font, warm off-white (0.92, 0.89, 0.82) with a 1 px black shadow. Titles are 13 texture px (16 on screen), left-aligned in the top band.
- **Loot panel behaviour:**
  - It closes itself when the looter is more than `close_distance` (420 px) from the source, or the source is gone.
  - Rows are taken with the mouse (see "Moving items"). Loot All moves every row into the backpack (what doesn't fit stays), then closes the panel. The panel also closes once the contents are empty (and no item is on the cursor).
  - Looting the source that is already shown closes the panel.

## Items on the panels

- `GameHud.bind(PlayerInventory)` (the test level binds the player's) shows the worn items and the backpack, refreshing on the inventory's `equipment_changed` and `backpack_changed`.
- **Equipment:** `EquipmentPanel.slot_positions` maps each slot to its painted 40 × 40 square (texture px): face, head, neck / back, chest, shoulders / trinket, waist, hands / ring_1, legs, ring_2 / feet.
- **Quick bar:** four `ItemSlot`s of kind `QUICK` at (4, 20), (46, 20), (88, 20), (130, 20) (texture px; the title band is 19 px, the number row, for dragging). It shows `PlayerInventory.get_quick(i)` (refreshed on `quick_belt_changed` and `PlayerCombat.item_swapped`); a slot whose item's `hand_item` is in hand (`PlayerCombat.is_held`) is `active`: a warm 2 px frame (`ItemSlot.ACTIVE_COLOR`). Since 2026-12-07 quick slots move items like equipment slots (`ItemHand`: a single item with a `hand_item`, `PlayerInventory.fits_belt`; between belt slots, to and from the backpack, from the loot; right click takes nothing). Keys 1–4 draw and stow; clicking no longer does. An item put on the belt from elsewhere (a drop from the backpack or loot, or a double click in the backpack) is drawn into its hand at once with the usual draw motion (`PlayerInventory.draw_quick(i)` → `PlayerCombat.draw`; not if already in hand; moves between belt slots don't draw). An item taken off the belt while in hand leaves the hand at once (`PlayerInventory.set_quick` → `PlayerCombat.remove_held`, unless it's still on the belt), so moving the drawn sword to another belt slot puts it away. The wide bar under the slots is empty for now.
- **Backpack:** the painted grid is 4 × 7 slots from (4, 36), 42 px apart. Slots past the bag's `bag_slots` stay empty. The title is the worn bag's name.
- **Slots:** an item draws its icon (its slot background is part of the icon art) and, for stacks, the count in the top-left (bold, 10 px, black outline). An empty slot draws nothing, so the panel's painted slot shows. Hovered icons brighten slightly.
- **Loot rows:** icon, name (bold, 12 px) and type line ("Ammo · 9mm", gray, 11 px) in a scrolling list inside the sack's inset. A hovered row is lightly highlighted.
- **Tooltip:** while an item is hovered (and none is on the cursor), `ItemTooltip` shows beside the cursor (on the left if it would leave the screen).
  - Contents: name (bold), rarity line ("Common Item", "Uncommon Item" in green, "Rare Item" in blue, "Junk" in gray), type line, the material on its own line ("Iron"; none for items without one), the wrapped description, and the gold icon with the stack's worth (worth × count), then for stacks "(220 each)" in a lighter gray (11 px).
  - Style: a dark panel (0.13 gray, 93%) with a 1 px border and 3 px corners.
  - It shows at once, with no delay.

## Quick belt items

`ItemDefinition.Type` has `WEAPON` (shown "Melee") and `SHIELD` (added last, 2026-12-07) and `hand_item` (the `HandItem` drawn in hand). Weapons and shields have no subtype, so the type line is just "Melee" or "Shield". `resources/items/iron_sword.tres` (Iron Sword, Melee, Iron, icon `iron_sword.png`) and `buckler.tres` (Buckler, Shield, Iron, icon `buckler.png`) wrap `resources/combat/sword_test.tres` and `buckler.tres`; both icons are the weapon sprite on `slot_empty.png` (sword turned 45°). **Materials** (2026-12-07): `ItemDefinition.material` is one `ItemMaterial` (`NONE`, `CLOTH`, `LEATHER`, `IRON`, `WOOD`; `get_material_name()`), no longer free text: the sashes (wool, linen) and the small backpack (canvas) became Cloth, the 9mm rounds Iron, gems none. `PlayerInventory` holds the belt (`quick_belt_size` 4, `starting_quick_belt`; since 2026-12-07 the player starts with it empty and the sword and buckler in the backpack, `player.tscn` `starting_backpack`) and pushes the items' hand items to its `combat` (`PlayerCombat.quick_belt`, no longer set in the scene) whenever it changes (`set_quick`).

## Moving items

`GameHud` forwards every slot's mouse presses to `ItemHand` (a child it adds last, so the held stack draws on top). Confirmed controls (2026-12-03):

| Input | On a backpack or equipment slot | On a loot row |
|---|---|---|
| Left press | Picks up the whole stack | Nothing yet; the stack is picked up once the mouse moves (a drag), so rows never shift under a double click |
| Drag + release on a slot | Drops it there | Drops it there (backpack or equipment) |
| Click (release without moving, under 6 px) | The stack stays on the cursor until the next click on a slot | Nothing |
| Shift + click | Picks up half (rounded down, at least 1) | The whole stack straight into the backpack |
| Right click | Picks up one; right click on a stack of the same item adds one more to the hand | Nothing (since 2026-12-05) |
| Double click | Equips a backpack item (first empty slot of its type, else the first; what was worn goes where it was) or unequips a worn item into the first empty backpack slot. A weapon or shield goes on the first empty quick belt slot (nothing if the belt is full); a belt item goes into the first empty backpack slot | The whole stack straight into the backpack |

- **Dropping:**
  - On an empty slot it goes in.
  - On the same item it merges up to `max_stack`; the rest stays in the hand.
  - On a different item the two swap, and the other item is now in the hand.
  - Equipment slots take only a single item that `fits` them (`ItemDefinition.get_equip_slots()`).
  - Nothing can be dropped into the loot.
- **Putting it back:** what can't be dropped at the end of a drag goes back where it came from, as does everything on the cursor when you:
  - let go away from any slot
  - click a panel's background or the world (this doesn't swing)
  - press Esc (which then closes nothing)
  - close a panel or press Loot All
- **Going back:** a stack returns to its origin slot when that slot is empty or holds the same item. Otherwise it goes into the backpack, and from the loot into the loot.
- **Worn items:** `PlayerInventory.set_worn(slot, item)` swaps the rig gear.
  - For the back slot it refuses to take the bag off, since its contents would have nowhere to go, so a worn bag can't be picked up.
  - It also refuses a bag smaller than what's carried.
  - Changing bags compacts and resizes the backpack.
- **Cursors** (set by `InteractionHover` as the custom images of two cursor shapes):
  - `cursor_point.svg` (CURSOR_POINTING_HAND) shows over item slots.
  - `cursor_grab.svg` (CURSOR_DRAG) shows everywhere while an item is held: slots, panels and the world (`Input.set_default_cursor_shape`).
- **The held stack:** drawn as a slot (85% opaque) that keeps the offset from the cursor its slot had when it was picked up (`_grab_offset`), so it doesn't jump. The tooltip is hidden meanwhile.
- **Drop target:** the slot under the cursor (`ItemSlot.drop_target`, tracked by `ItemHand` every frame, since Godot sends no hover events to other controls during a drag) is darkened (black, 30%) if it's empty and could take the held item: any backpack slot, or an equipment slot the item fits.
- **Buttons:** the X and Loot All show the pointing hand too.

## Opening, closing, moving

- **Opening and closing:**
  - A panel's `toggle_action` opens and closes it.
  - Its X closes it.
  - **Closing delay:** `GameHud.open_panel`/`close_panel` call `HudPanel.open()`/`close()`. With `close_delay` > 0 (the loot panel's, set by `InteractionHover` to its `panel_grow_time`), `close()` keeps the panel on screen that long, emits `closing_started` and sets every control in it to `MOUSE_FILTER_IGNORE` (restored when it hides, or when `open()` calls the close off). `is_open()` is visible and not closing; the HUD, `ItemHand` and the test level check that, not `visible`, so a closing loot panel counts as closed (clicking its crate again reopens it).
  - `close_panels` (Esc) puts back a held item if there is one; otherwise it closes every open closable panel. If none was open, the event is left unhandled, so the test level's `toggle_hud` (also Esc) shows or hides its debug panels. The debug panels start hidden.
- **Dragging:** drag a panel by its title band. The character frame (`drag_whole`) can be dragged by any opaque pixel. Its see-through corners pass clicks to the world (`_has_point` checks the texture's alpha).
- **Placement:** `GameHud._place(panel, wanted)` puts a panel at the spot nearest `wanted` that is fully on screen, at least `screen_margin` (24 px) from every edge, and clear of the other open panels.
  - It checks the wanted spot and the spots flush against each side of every other panel, each clamped to the screen.
  - With no free spot, the panel stays put.
  - It runs while dragging, on opening, and for every open panel when the window resizes.
- **First and later openings:** a panel first opens at its `home_corner` (inside the 24 px margin, plus its `home_margin`, 0 for all), and after that wherever it was left.
- **Input:** panels stop mouse clicks, so clicking one never swings the sword. `InteractionHover` sees the hovered panel and shows no world hover. Block is polled (`Input.is_action_pressed`), so a right click on a panel still blocks.

## Test level

- Clicking a hovered interactable (bush or crate), or `F`, opens its loot: `InteractionHover.interacted` → `toggle_loot` with its `interact_name`.
  - The first time something is looted, its contents are rolled from its `loot_table` metadata (crates: `test_crate_loot.tres`) or else the level's `bush_loot` (`test_bush_loot.tres`).
  - The contents are kept until a new world is generated.
  - While its panel is open the thing stays highlighted (`InteractionHover.set_selected`), and once its loot is empty its tooltip says "(Empty)" under the name.
  - Something empty from the start shows "Nothing here." and stays open; a panel emptied by taking items closes itself.
- The debug `Hud` layer starts hidden (`visible = false`; Esc shows it) and is shifted 216 px right (`offset`) to clear the character frame.

## Sound

Taking loot into the backpack (or onto the body), and moving anything into or out of the equipment or the quick belt (since 2026-12-07: unequipping too, `GameHud._on_item_moved`) play `item_equip.wav`: see `audio.md`, "Items" (`ItemHand.item_moved`, `GameHud.item_move_sound`).
