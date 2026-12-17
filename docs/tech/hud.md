# HUD windows

The game's HUD: painted wooden windows over the world. Debug panels (wind, time, filters, the info line) are separate, in the test level's `Hud` layer.

## Files

| File | What |
|---|---|
| `scenes/ui/game_hud.tscn` | `GameHud` (CanvasLayer, layer 11) with the panels as children (character frame, equipment, backpack, quick bar, minimap, loot) and the tooltip |
| `scripts/ui/game_hud.gd` | `GameHud`: opens, closes and places the panels |
| `scripts/ui/gun_reticle.gd` | `GunReticle`: the gun reticle at the cursor (spread ring, rounds) |
| `scripts/ui/hud_panel.gd` | `HudPanel` (TextureRect): one window, with title, X button and dragging |
| `scripts/ui/character_frame.gd` | `CharacterFrame`: the top-left frame, its health and XP bars (and the level number, hidden) |
| `scripts/ui/minimap_panel.gd` | `MinimapPanel`: the top-right minimap, day/night icon and coordinates |
| `scripts/ui/region_title.gd` | `RegionTitle`: the region's name and area, top middle (made by `GameHud` in code) |
| `scripts/world/world_region.gd` | `WorldRegion` (Resource): `name`, `area`; placeholders in `resources/world/regions/` |
| `scripts/effects/level_up_effect.gd` | `LevelUpEffect`: the level-up glow and motes |
| `scripts/characters/level_curve.gd` | `LevelCurve` (Resource): XP per level |
| `scripts/ui/backpack_panel.gd` | `BackpackPanel`: the gold count (silver coins add 1, gold 5; see `pickups.md`) |
| `scripts/ui/equipment_panel.gd` | `EquipmentPanel`: worn items over their painted slots |
| `scripts/ui/quick_bar.gd` | `QuickBar`: the quick belt's ten slots, bottom middle |
| `scripts/ui/loot_panel.gd` | `LootPanel`: "Loot: <name>" title, item rows, Loot All button, auto-close |
| `scripts/ui/item_slot.gd` | `ItemSlot`: one item as a 40 × 40 slot (icon and count) or a loot row (icon, name, type line) |
| `scripts/ui/item_tooltip.gd` | `ItemTooltip`: the item tooltip beside the cursor |
| `scripts/ui/item_hand.gd` | `ItemHand`: the stack on the cursor; moving, splitting, equipping |
| `assets/ui/hud/` | The panel sprites (the loot panel is `item_sack_medium.png`), the X, the Loot All button (normal and hover; its text is painted on), `gold_icon.png` (the backpack's coins, cut out) |

## Panels

| Panel | Opens | Starts at | Text drawn in code |
|---|---|---|---|
| Character frame | Always shown; it can't be closed | Top-left | The health and XP bars, the name, health, level and XP (see below). The top small circle can show the level (`set_level`) with a "Level N" tooltip, but `show_level` is off: hidden since 2026-12-06, so the circle is empty. The big circle and the two lower circles are placeholders. |
| Equipment | `toggle_equipment` (E); open at the start (since 2026-12-07) | Bottom-left corner | "Equipment" |
| Backpack | `toggle_backpack` (B); open at the start (since 2026-12-07) | Bottom-right corner | "Small Backpack" and the gold count beside the coins (`set_gold`). The test level feeds it the collected gold. |
| Quick bar | Always shown; it can't be closed (since 2026-12-07) or dragged (`fixed`, since 2026-12-10) | Bottom middle (`home_corner` (0.5, 1)) | Nothing: the numbers 1–9, 0 are painted on (`quick_bar.png`, the user's, 426 × 64; was 174 × 96 with four slots until 2026-12-08) |
| Minimap | Always shown; it can't be closed or dragged (`fixed` since 2026-12-10; `title_band` 0) | Top-right (`home_corner` (1, 0)); the loot panel, also homed there, opens beside it | The distance line (see below) |
| Loot | `GameHud.toggle_loot(name, source, looter, contents)` | Top-right corner | "Loot: <name>", and each row's name and type line |

- **Sizes:** `GameHud.ui_scale` is 1.2 screen px per texture px, which makes the equipment and backpack panels 209 × 437. Panel layout values (title band 33 px, offsets, font sizes) are in texture px. `HudPanel.setup` scales them, so text renders at its final size and stays crisp. There's no Control `scale` at rest (the loot panel is scaled only while it animates in and out, see `interaction.md`).
- **Text:** default font, warm off-white (0.92, 0.89, 0.82) with a 1 px black shadow. Titles are 13 texture px (16 on screen), left-aligned in the top band.
- **Loot panel behaviour:**
  - It closes itself when the looter is more than `close_distance` (420 px) from the source, or the source is gone.
  - Rows are taken with the mouse (see "Moving items"). Loot All moves every row into the backpack (what doesn't fit stays), then closes the panel. The panel also closes once the contents are empty (and no item is on the cursor).
  - Looting the source that is already shown closes the panel.

## Health and XP bars

`character_frame.png` (the user's, 380 × 229 since 2026-12-08) has the bars' troughs painted on. `CharacterFrame` draws each painted fill (`health_fill.png` 231 × 14, `xp_fill_gold.png` 234 × 8: since 2026-12-15 a gold recolour of the user's blue `xp_fill.png` (kept), matching the level-up's gold (`LevelUpEffect.aura_color` (1, 0.78, 0.32)): each pixel's brightness, normalised over the bar, mapped dark gold (0.42, 0.26, 0.04) → (0.86, 0.62, 0.16) at 60% → pale gold (1, 0.9, 0.55), alpha kept; made once by a throwaway Godot script) stretched over its trough's inside, `health_rect` (141, 60, 227, 14) / `xp_rect` (141, 88, 229, 8) (texture px), cut at the share filled (`draw_texture_rect_region`: the left cap stays round, the right end is cut straight).

- **Motion** (like the enemies' health bars): a loss cuts the fill at once and leaves a pale chip from the new value to the old; a gain leaves a pale stretch from the fill to the new value. After `move_delay` 0.35 s the chip drains, or the fill grows into the stretch, at `move_rate` 0.32 bar per s (`BarState`; since 2026-12-15, was 1.2, the enemies' rate, but these bars are ~4× as long on screen, so they moved ~4× as fast: now about the same px/s). The pale part is drawn flat in the bar's light colour (`health_ghost_color` light red (1, 0.67, 0.63), `xp_ghost_color` pale gold (1, 0.9, 0.6) (light blue until 2026-12-15)) at `ghost_alpha` 95%, with a near-white top edge (`lightened(0.6)`) `ghost_emboss` 2 px tall, matching the enemies' bars. Both bars use the same delay and rate.
- **Text:** above the health bar the name (`character_name` "Strannik", bold `name_font_size` 15 since 2026-12-08; its line's top at `top_line_y` 31, the level line's at `bottom_line_y` 103, texture px) on the left and "70 / 100 HP" (10, `numbers_color`) on the right; under the XP bar "Level 2" (bold `level_line_font_size` 12) and "60 / 150 XP" (10). Inset 4 px from the troughs' ends.
- `GameHud.set_health(current, maximum, instant)`: the test level feeds it the player's `health_changed` (see `characters.md`, "Health and death").
- `GameHud.set_xp(current, needed, instant)`: the test level adds each kill's XP (`NpcDefinition.xp`, bandits 25) and levels up when the bar is full (`_add_xp`, also `CharacterFrame.set_level`); a level-up sets the bar to the leftover at once. XP per level: `LevelCurve` (`first_level_xp` 100, each level `growth` 1.5 × the last; placeholder).
- **Heal glow** (since 2026-12-14): collecting a heart plays a second `LevelUpEffect` (`_heal_glow` in the test level) set up red and smaller: flash 0.3 for 0.3 s, light (1, 0.22, 0.16) energy 1.2, radius 320, times (0.12, 0.4, 1.0); aura (1, 0.25, 0.2) at 0.5, times (0.2, 0.8, 0.8); 18 dots (1, 0.9, 0.9) over 0.9 s; `screen_tint` alpha 0, so no screen hue (`LevelUpEffect` hides the tint when its alpha is 0).
- **Level-up** (reworked 2026-12-08): `_play_level_up` in the test level (also **L**, `debug_level_up`, for testing): the effect, a gold lens flare on his chest (since 2026-12-16: `ImpactEffects.lens_flare` at intensity `level_up_flare_intensity` 0.9, tinted `level_up_flare_color` (1, 0.85, 0.5)), **rays** (since 2026-12-16, `LevelUpEffect` "Rays" group: two additive sprites of Nav's release-rays textures, `NavRealm.rays_texture(false)` and the wide one, behind the aura and body at his middle, turning opposite ways at `rays_turn` 0.9 rad/s (the second at −0.6×) and slowing as they fade, growing from 60% to `rays_radius` 380 px (the wide one 1.2×), gold `rays_color` (1, 0.8, 0.35) at `rays_alpha` 0.32 (the wide 0.7×), in over 0.15 s, held 0.5 s, out over 1.1 s; the heal glow sets `rays_alpha` 0, so it makes none), health back to full (`PlayerController.heal_full()`), and `GameHud.announce("Level Up", "You've reached level 2.")` (see "Region title"). Each level (in `_add_xp`, not the L test) adds `health_per_level` 20 to the player's `max_health` for good (since 2026-12-10; the level-up's full heal then fills the new max, and the HUD bar and "HP" text follow `health_changed`) and `skill_points_per_level` 5 to `_skill_points` (placeholder: not shown, nothing spends them). `LevelUpEffect` (`scripts/effects/level_up_effect.gd`, one reusable node, following the player, drawn at his z + `RigPainter.RIG_Z` + 1, just in front of the painted body):
  - He flashes white, softer and a little longer than a hit: `flash_amount` 0.5 for `flash_length` 0.32 s (`HumanoidRig.flash(length, amount)`; a hit is 0.85 for 0.15 s).
  - A warm gold gaussian `PointLight2D` (`light_color` (1, 0.7, 0.28), `light_energy` 1.4, `light_radius` 400, at the body's middle, 90 px up) swells in over 0.15 s, holds 0.6 s and fades over 1.3 s (`light_times`): lighting on him and what's near, not a tint.
  - Meanwhile the whole screen takes on a gold hue: a full-screen `ColorRect` (`screen_tint` (1, 0.78, 0.3), up to 13% opaque) on a `GoldHue` CanvasLayer (layer 4: over the world, under the HUD), following the light.
  - A shimmering gold aura behind his body, lasting longer than the light: a `ColorRect` (`aura_size` 260 × 360 px around the body's middle, z −2 relative to the effect, so just behind the painted body) drawn by `assets/shaders/level_up_aura.gdshader`, a soft oval in `aura_color` (1, 0.78, 0.32), full through the middle and softening out to an edge that ripples (three sine waves around it), with soft sine bands of shimmer drifting up through it and a flicker. Normal blend, not additive: additive gold vanishes into the pale sky. Peak opacity `aura_strength` 0.6; fades in over 0.25 s, holds 1.6 s, fades out over 1 s (`aura_times`).
  - 26 little white dots (`dot_color` (1, 0.97, 0.88); an 8 px hard-edged disc drawn in code, scale 0.3–0.55) fade in over the first quarter of their 1.4 s life, drift up off the body (from a 60 × 150 px box) and fade out over the last 40%, coming for 1.3 s. No sparkles or gold dots (removed 2026-12-08).

## Minimap

`MinimapPanel` (`minimap_frame.png`, the user's ring with three small circles, 200 × 256). The panel's own texture is hidden (`self_modulate` alpha 0); its children draw, in order: a `Mask` (`minimap_mask.png`, a white circle 162 px across at (17, 18), `CLIP_CHILDREN_ONLY`) holding the `Map` control, then a copy of the ring on top, the sun and moon icons and the distance line. The mask's pixels are merged into the panel's click shape, so clicks on the map don't reach the world.

- **Map:** drawn from the segments' `WorldLayout`s (not rendered): centered on the player, `world_per_pixel` 24 world px per screen px. Since 2026-12-10 it always shows the map's whole width around the player as sky (until then unexplored ground was `unknown_color`, dark bars at the sides, with only the stretch the player had been within `reveal_distance` 2200 px of shown; both settings removed), then the far and near mesa tiers (paler further back, rectangles from the top row down), then the ground per column (from the surface row down, a grass line on top). Hills (lift) are ignored. Redrawn every frame (about 100 columns of rectangles).
- **Matching the world** (2026-12-08): the sky is `Atmosphere.get_sky_color()` (the two current sky backgrounds' average colors, worked out once per texture from a 16 × 16 copy, blended like the sky and greyed and darkened under clouds); every other color is multiplied by `Atmosphere.get_world_tint()` (the world's `CanvasModulate` color: time of day and clouds).
- **Dots:** the player is a light dot (`player_radius` 3.2) with a dark outline standing on his position. Each living NPC (`npcs`, the spawner's children) in the known stretch is a smaller dot (`npc_radius` 2.4): red (`hostile_color`) while it fights the player (`get_target()` set), white otherwise.
- **Feeding it:** the test level sets `day_night`, `atmosphere`, `npcs`, `pixels_per_meter`, and calls `reset(spawn point, tile size, segment width)` on a new world, `add_segment(index, layout)` for each segment built, and `track(player position)` every frame.
- **Distance:** under the ring at `coords_center` (98, 212), 13 px: how far east or west of the spawn point the player is, in meters ("789m East", "0m"), at `pixels_per_meter` 100 (decided 2026-12-08: the player is 1.73 m, a tile 0.64 m). No height.
- **Day or night:** `day_icon.png` (sun) and `night_icon.png` (moon), the user's 40 × 40, shown `icon_size` 34 px at `icon_center` (30, 30) on the ring's upper left. Day is `DayNight.get_progress()` < 1 (sunrise to sunset); they cross-fade over `icon_fade` 1.5 s.
- **Time tooltip:** hovering the icon (`is_clock_hovered`, checked by `GameHud._process`) shows the item tooltip (`ItemTooltip.show_text(title, line)`: the name line, and the dim line under it; the item parts hidden), placed like an item's: the period (`DayNight.get_period_name()`: Dawn, Dusk and Night are the phases; the day between is Morning before 11:00, High Noon to 13:00, Afternoon to 15:00, Late Afternoon to 16:30, then Evening) and under it, since 2026-12-10, the hour only (`DayNight.get_hour_text()`, 12-hour: "2 PM"; it no longer ticks through the minutes; `get_time_text()` "2:05 PM" is still there) and the weather under that (the current `WeatherStage.display_name`, e.g. "Partly cloudy"; `MinimapPanel.weather`, set by the test level). The two are the tooltip's dim line, joined by a line break. With the default clock, the day runs 5:00 to 20:00, dawn to 7:15, dusk from 17:45.
- The three small circles are empty placeholders.

## Region title

`RegionTitle` (a Control `GameHud` adds as its first child; no mouse input) shows, centered at the top (`top_margin` 40 px), the region's name (bold, 26 px) and under it its area (16 px, 80% opaque), warm off-white with a 5 px dark outline. A different region fades the old text out and the new in (`fade_time` 0.6 s each), and is announced in the middle of the screen: "Entering <name>" (regular weight, 46 px, white `banner_color` (0.97, 0.96, 0.93), 7 px dark outline; since 2026-12-08, was bold gold, its middle at `banner_height` 32% of the screen's height), fading in over 0.9 s, held 2.6 s, fading out over 1.4 s (`banner_times`). The first region is announced when the game starts. `announce(text, subtext)` (also `GameHud.announce`) shows anything the same way, with an optional smaller line under it (`banner_sub_font_size` 22, 90% opaque, light gold `banner_sub_color` (1, 0.86, 0.52) for contrast with the white): the level-up uses it. A new announcement replaces one still showing.

**Regions in the test level** (placeholders, 2026-12-08): `regions` holds eight `WorldRegion`s in `resources/world/regions/`: Blackwood, Rotten Mire, Birch Hollow and Witch's Ford in "Beyond the Woods"; Barrow Steppe, Crow Ridge, Ashen Fields and Mill Hollow in "The Wild Field". Region 0 is centered on the spawn point; region k starts at (k − 0.5) × `region_length` (150 m since 2026-12-10, was 500 m) plus a seeded jitter of up to ± `region_jitter` (25 m, was 80 m; none for regions 0 and 1), so each is about 100–200 m long (the second starts 75 m from the spawn). Going east they follow the list (repeating); going west, backwards. `_region_at(x)` is checked every frame. **Region trees** (since 2026-12-16): a `WorldRegion` may have its own `tree_textures` (Birch Hollow: `assets/world/tree_01–06_birch.png`, the user's birch versions of the six trees, same sizes) and `tree_share` (0.95: the rest are the world's own trees). The level's `_pick_tree` (every segment's `tree_picker`) finds the tree's region (`_region_index_at`) and how far it is from the nearer border: there its own region wins half the time and the neighbour's the other half, rising smoothly to always `region_tree_blend` (20 m) in, so a few strays cross each border. Then the chosen region's own tree (by the variant roll) for `tree_share` of them, else the world's own. A test run over seed 0: no birches more than a few metres outside Birch Hollow, all (or all but a stray) inside.

## Collected text

Since 2026-12-08, items taken from loot (bushes, crates) show a "+N Name" line rising from the thing they came from, in white (`DamageNumbers.spawn_collected`: `collected_color` white since 2026-12-09, was off-white (0.94, 0.92, 0.87); dark outline, 16 px). Since 2026-12-09 these lines are drawn on their own `CanvasLayer` (`CollectedLayer`, layer `collected_layer`, `follow_viewport_enabled`, so in world positions) by a child `Node2D`, so the world tint (`CanvasModulate`), lights and the colour filter (layer 3) no longer dull them. Since 2026-12-10 the layer is 6 (was 5, tied with the film grain and screen blood) and the damage and XP numbers are drawn there too, as are the NPC name and health bars (`HealthBar.ui_layer` 6): all world-space UI sits over the overlays (see `combat.md`). It shoots up `collected_rise` 70 px in 0.35 s, easing to a stop (cubic ease-out), holds fully shown 1.1 s, then fades over 0.5 s (`collected_times`); it doesn't fade while moving. Every item shows it (since 2026-12-09 the gems too; `ItemDefinition.show_collected_text` is still there, true by default), and so does a thing picked up off the ground by clicking it (droppings; the test level's `_take` calls `_on_loot_taken(item, 1, target)`). Coins (pickups, not items) don't.
- `ItemHand.loot_taken(item, count)` fires when a stack from the loot list is dropped into a player slot (the count placed) or Shift/double-clicked into the backpack (the count that fit); `GameHud._take_all_loot` reports each stack Loot All moves. `GameHud.loot_taken(item, count, source)` relays both with the open loot's source.
- The test level (`_on_loot_taken`) shows "+1 Green Sash" (the item's `display_name`) from 30% down the source sprite's height. Items taken together show at once, each line `collected_row_gap` 20 screen px under the last (its `row`); a thing's rows count the lines from it still up (`_collect_rows`), so a later take goes under them rather than over them.

## Items on the panels

- `GameHud.bind(PlayerInventory)` (the test level binds the player's) shows the worn items and the backpack, refreshing on the inventory's `equipment_changed` and `backpack_changed`.
- **Equipment:** `EquipmentPanel.slot_positions` maps each slot to its painted 40 × 40 square (texture px): face, head, neck / back, chest, shoulders / trinket, waist, hands / ring_1, legs, ring_2 / feet.
- **Quick bar:** ten `ItemSlot`s of kind `QUICK` at (4 + 42 i, 20) (texture px; the title band is 19 px, the number row: it was for dragging until the bar became `fixed` on 2026-12-10). It shows `PlayerInventory.get_quick(i)` (refreshed on `quick_belt_changed` and `PlayerCombat.item_swapped`); a slot whose item's `hand_item` is in hand (`PlayerCombat.is_held`) is `active`: a warm 2 px frame (`ItemSlot.ACTIVE_COLOR`). Since 2026-12-07 quick slots move items like equipment slots (`ItemHand`: a single item with a `hand_item`, `PlayerInventory.fits_belt`; between belt slots, to and from the backpack, from the loot; right click takes nothing). Keys 1–9 and 0 (`quick_slot_1` … `quick_slot_10`) draw and stow; clicking no longer does. An item put on the belt from elsewhere (a drop from the backpack or loot, or a double click in the backpack) is drawn into its hand at once with the usual draw motion (`PlayerInventory.draw_quick(i)` → `PlayerCombat.draw`; not if already in hand; moves between belt slots don't draw). An item taken off the belt while in hand leaves the hand at once (`PlayerInventory.set_quick` → `PlayerCombat.remove_held`, unless it's still on the belt), so moving the drawn sword to another belt slot puts it away.
- **Backpack:** the painted grid is 4 × 7 slots from (4, 36), 42 px apart. Slots past the bag's `bag_slots` stay empty. The title is the worn bag's name.
- **Slots:** an item draws its icon (its slot background is part of the icon art) and, for stacks, the count in the top-left (bold, 10 px, black outline). An empty slot draws nothing, so the panel's painted slot shows. Hovered icons brighten slightly.
- **Loot rows:** icon, name (bold, 12 px) and type line ("Ammo · 9mm", gray, 11 px) in a scrolling list inside the sack's inset. A hovered row is lightly highlighted.
- **Tooltip:** while an item is hovered (and none is on the cursor), `ItemTooltip` shows beside the cursor (on the left if it would leave the screen). Its panel (also used for the time/weather tooltip) is near black, (0.02, 0.02, 0.02) at 90% (since 2026-12-15; was dark grey (0.13, 0.13, 0.13) at 93%), with a grey border and 3 px corners. Rows: name, rarity, type, material, description, then (since 2026-12-16) the stat lines (`ItemDefinition.get_stat_lines()`; damage in warm (0.95, 0.78, 0.5), a food's in green (0.55, 0.9, 0.5); hidden with their gap when there are none), then the gold.
  - Contents: name (bold), rarity line ("Common Item", "Uncommon Item" in green, "Rare Item" in blue, "Junk" in gray), type line, the material on its own line ("Iron"; none for items without one), the wrapped description, and the gold icon with the stack's worth (worth × count), then for stacks "(220 each)" in a lighter gray (11 px).
  - Style: a dark panel (0.13 gray, 93%) with a 1 px border and 3 px corners.
  - It shows at once, with no delay.

## Quick belt items

`ItemDefinition.Type` has `WEAPON` (shown "Melee") and `SHIELD` (added last, 2026-12-07) and `hand_item` (the `HandItem` drawn in hand). Weapons and shields have no subtype, so the type line is just "Melee" or "Shield". `resources/items/iron_sword.tres` (Iron Sword, Melee, Iron, icon `iron_sword.png`) and `buckler.tres` (Buckler, Shield, Iron, icon `buckler.png`) wrap `resources/combat/sword_test.tres` and `buckler.tres`; both icons are the weapon sprite on `slot_empty.png` (sword turned 45°). **Materials** (2026-12-07): `ItemDefinition.material` is one `ItemMaterial` (`NONE`, `CLOTH`, `LEATHER`, `IRON`, `WOOD`; `get_material_name()`), no longer free text: the sashes (wool, linen) and the small backpack (canvas) became Cloth, the 9mm rounds Iron, gems none. `PlayerInventory` holds the belt (`quick_belt_size` 10 since 2026-12-08, was 4; `starting_quick_belt`; since 2026-12-09 `player.tscn` sets it to the Iron Sword, Buckler and Revolver on slots 1–3, and they are no longer in `starting_backpack`; from 2026-12-07 until then the belt started empty) and pushes the items' hand items to its `combat` (`PlayerCombat.quick_belt`, no longer set in the scene) whenever it changes (`set_quick`).

## Food on the belt, and cooldowns (since 2026-12-16)

- **Food** stacks on the quick belt (the slot shows its count). Dropping food on a belt slot holding the same food merges up to a full stack; on another item swaps; Shift + click takes half, right click takes one (belt food only). Number keys and double clicks eat it (see `items.md`).
- **Double click** on food in the backpack or on the belt eats one (it no longer moves it to the belt); refused while on cooldown or while the hands are busy.
- **Cooldown cover:** `ItemSlot.cooldown_of` (set by `GameHud.bind` to `PlayerInventory.get_cooldown`) gives each shown item's cooldown share; a slot with one draws `COOLDOWN_SHADE` (light grey (0.82, 0.8, 0.76) at 0.38: a dark cover didn't show on the dark slot backgrounds) over the icon (2 px in) from that share of the way down to its bottom, so the cover's top edge sweeps from the top of the icon to the bottom as it runs out. Slots poll it each frame (`_process`) and redraw on change. Food shows its `use_cooldown`; a gun in hand its wait between shots and its reload.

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
- **Fixed panels** (since 2026-12-10): `HudPanel.fixed` (the quick bar and the minimap, set in `game_hud.tscn`) can't be dragged (`_gui_input` never starts a drag) and always sit at their home spot (`_home`: bottom middle, top-right), also when reopened.
- **Screen changes** (since 2026-12-10; the project stretches with `aspect = expand`, so a wider or narrower window really widens or narrows the screen in UI px): `GameHud._on_screen_resized` (the viewport's `size_changed`) puts fixed panels back home, then moves every other panel that has been placed (open or closed) by `_follow_edges(position, size, before, now)`: on each axis it keeps its distance from the nearer edge of the old screen (`_last_screen`: a panel in the right half stays as far from the right edge, one in the bottom half from the bottom), then `_place` keeps the open ones on screen and apart (fixed ones count as obstacles). Tested at 1920 × 1080, 2560 × 1080 and 1440 × 1080 windows (UI 1920 × 1080, 2560 × 1080, 1920 × 1440): the quick bar stayed centred 24 px from the bottom, the minimap 24 px from the top-right corner, and the backpack and an equipment panel moved to the right kept their gaps from the right edge (24 and 411 px).
- **First and later openings:** a panel first opens at its `home_corner` (inside the 24 px margin, plus its `home_margin`, 0 for all), and after that wherever it was left.
- **Input:** panels stop mouse clicks, so clicking one never swings the sword. `InteractionHover` sees the hovered panel and shows no world hover. Block is polled (`Input.is_action_pressed`), so a right click on a panel still blocks.

## Gun reticle (`GunReticle`, since 2026-12-09)

`scripts/ui/gun_reticle.gd`, a full-screen `Control` (mouse ignored) on the test level's `ReticleLayer` (CanvasLayer 9: over the world, under the HUD), given the player's `PlayerCombat`. Shown at the cursor, in place of the mouse pointer (`Input.mouse_mode` hidden while it shows), whenever the gun in hand is raised (`get_raise()` > 0.05), aimed or reloading, unless the cursor is over a HUD control; it fades in and out at `fade_speed` 8/s.
- **Look** (since 2026-12-09: thinner, no outline or gaps): a centre dot (radius 2.5, white, edged in black at 45%), a faint fill (black at 8%) and a 2 px ring with no outline.
- **Ring size:** the spread at the cursor: (muzzle → cursor distance) × tan(`get_spread_degrees()`), in screen px (× the camera zoom), clamped to 12–240 px, followed at `radius_ease` 18/s. So it widens from the hip, walking, running, in the air and after each shot, and tightens when aiming.
- **Rounds:** the ring is a donut chart of the gun's `capacity`, from the top clockwise, with no gaps between rounds: the loaded rounds' share bright (white 95%), the fired ones' share dim (22%). While reloading the bright share grows round by round with the progress, up to `get_reload_target()`.
- **Reloading** (since 2026-12-10): while `get_reload_progress()` ≥ 0 the ring, fill and dot are drawn at `reload_dim` 55% of their opacity (eased in and out at `fade_speed`, `_reloading`), and `reload_text` "Reloading" shows centred `reload_text_gap` 8 px above the ring, its dots appearing one after another (`reload_dots` 3, one every `reload_dot_time` 0.3 s from the reload's start, then none again; centred on the full "Reloading..." so it doesn't shift). Since 2026-12-10 (later) the font size is `reload_font_size` 13 in world px × the camera zoom, the same as the enemies' names (`HealthBar.title_size` 13, drawn in the world), about 21 px at the usual zoom 1.6 (was 14 screen px). The default font, white 85% with a 4 px black outline at 60%, at the reticle's full opacity), following the ring as it changes size.

## Test level

- Clicking a hovered interactable (bush or crate), or `F`, opens its loot: `InteractionHover.interacted` → `toggle_loot` with its `interact_name`.
  - The first time something is looted, its contents are made: a bush's from its forage (since 2026-12-16: `forage_count` of `forage_item`, see `world_generation.md`; none: empty), a crate's rolled from its `loot_table` metadata (`test_crate_loot.tres`); anything else would roll the level's `bush_loot` (`test_bush_loot.tres`, no longer used by bushes).
  - Once emptied, `_mark_loot` sets "(Empty)" and hides a bush's berries (its `forage_sprite`); also when a segment loads again (`_restore_loot`).
  - **"Looted" check** (since 2026-12-16): when the player empties a bush or crate that held something (`_loot_full` remembers each key had loot; never for one found empty), `LootCheck` (`scripts/effects/loot_check.gd`, one node `LootCheck` under the level, a pool of 4) pops the user's check (`assets/ui/loot_check.png`, ×`check_scale` 1.1) optically centred on it: the alpha-weighted middle of its picture (`LootCheck.optical_center(texture)`, sampled coarsely, cached per texture; flips respected), not its padded box (`_loot_check_spot`). It grows in fast (0.07 s, overshooting to 1.15× and settling within 0.08 s), lingers 0.28 s, then vanishes in 0.1 s, fading and shrinking a touch (`times`), drifting up only `rise` 4 px; a soft additive green glow (`glow_color`, `glow_size` 105 px, `glow_alpha` 0.6) swells behind it and fades a little sooner. A UI element: drawn on its own screen-space `CanvasLayer` (`ui_layer` 6, with the damage numbers; over the night's tint and the weather, under the HUD), a fixed size on screen, placed each frame over the world spot (canvas transform × it).
  - Loot is kept by where the thing stands (`_loot_key`: its global position, rounded; since 2026-12-14), not by node. An unloaded segment's bushes and crates are new nodes when it loads again, and `_restore_loot` points the kept contents at them and sets "(Empty)" again (`_loot_nodes` key → current node, `_mark_loot`).
  - The contents are kept until a new world is generated.
  - Clicking a thing whose loot is empty (looted empty, or rolled empty the first time) does nothing (since 2026-12-09; was an empty panel); its tooltip says "(Empty)". With its panel open, a click still closes it.
  - While its panel is open the thing stays highlighted (`InteractionHover.set_selected`), and once its loot is empty its tooltip says "(Empty)" under the name.
  - Something empty from the start shows "Nothing here." and stays open; a panel emptied by taking items closes itself.
- The debug `Hud` layer starts hidden (`visible = false`; Esc shows it) and is shifted 216 px right (`offset`) to clear the character frame.

## Sound

Taking loot into the backpack (or onto the body), and moving anything into or out of the equipment or the quick belt (since 2026-12-07: unequipping too, `GameHud._on_item_moved`) play `item_equip.wav`: see `audio.md`, "Items" (`ItemHand.item_moved`, `GameHud.item_move_sound`).
