# Tech — Cursor and hovering

_Implementation notes. Agents keep this in sync with the code and may edit it freely._

**Status (2026-12-02):** custom arrow and hand cursors; hovering a bush within reach highlights it and shows its name. Nothing can be done to a bush yet (no click action).

## Pieces

| File | Role |
|---|---|
| `assets/ui/cursors/cursor_arrow.svg`, `cursor_hand.svg`, `cursor_point.svg`, `cursor_grab.svg` | The cursors, 32 × 32: from the user's duotone icons, recolored with a solid white inside and a black outline. Point and grab are for the HUD's items (see `hud.md`) |
| `scripts/ui/interaction_hover.gd` | `InteractionHover` (`Node2D`, node in the test level): cursor, hover detection, highlight, tooltip |
| `assets/shaders/selection_outline.gdshader` | Silhouette (with the foliage sway) for the selected thing's outline |
| `scripts/effects/pickup_fly.gd` | `PickupFly`: a taken thing zooming to the player, shrinking |
| Test level `WorldUi/Tooltip` | The tooltip `Label` (20 px, black outline), on its own `CanvasLayer` (layer 9, under the HUD's 10) so hiding the HUD with Esc doesn't hide it |

## How it works

- On ready it sets the arrow as the custom cursor (`Input.set_custom_mouse_cursor`, hotspot (4, 4) at the tip). It also sets `point_cursor` as the image of the POINTING_HAND shape (hotspot (14, 2), the fingertip) and `grab_cursor` as DRAG (hotspot (16, 12)). On leaving the tree it restores the system cursors.
- Every frame it looks for the hovered thing under the mouse (`get_global_mouse_position()`): nodes in the `interactable` group (currently `Sprite2D`s only), where the point is inside the sprite's rect and on an opaque pixel (`is_pixel_opaque`, so bush shapes, not boxes), and whose center is within `reach` (280 px) of the player's chest (feet + (0, −80)). Ones more than reach + 400 px away along x are skipped first, cheaply (the endless world has many). If several match, the one drawn on top (summed `z_index`) wins. Nothing is hovered while the mouse is over a HUD control.
- Hovered: the cursor becomes the hand (hotspot (16, 3)), the sprite's `modulate` becomes `highlight` (1.22, 1.22, 1.14), and the tooltip shows its `interact_name` meta, centered 6 px above the top of its rect (converted to screen space with the canvas transform). For swaying plants (meta `sway_phase_in_red`) the red channel of `self_modulate` is divided by the highlight's red, so the sway phase doesn't jump; it's restored on unhover.
- Signal `hovered_changed(target)` for future actions (clicking to search a bush, etc.).

## To make something hoverable

Add it to the `interactable` group and give it an `interact_name` meta. It must be a `Sprite2D` for now.

## Interact key

Clicking the hovered thing (the `attack` action) or pressing `interact` (F) emits `InteractionHover.interacted(target)`, except that a click while fighting (`PlayerCombat.is_fighting(fight_window)`: attacking now, or a swing or hit in the last `fight_window` 1.5 s) is left to the sword: it swings instead of looting (F still loots) and uses up the event, so the click doesn't swing a weapon. While an item is held on the HUD cursor it does nothing (the HUD puts the item back instead). InteractionHover comes after the player in the level's tree, so it sees unhandled input before `PlayerCombat`. The test level opens the thing's loot panel (see `hud.md`).

**Selected:** `set_selected(target, panel)` keeps a thing highlighted while the mouse is elsewhere. The test level selects whatever the loot panel shows (passing the panel), and clears it when the panel closes. The selected thing also gets a **white outline**: a `SelectionOutline` node under its sprite (`show_behind_parent`) holding eight copies of the sprite (texture, offset, region, flip) nudged `outline_width` (3.5 world px, divided by the sprite's scale) in eight directions, drawn as a flat `outline_color` silhouette by `assets/shaders/selection_outline.gdshader` (unshaded). For swaying plants the shader rocks exactly like `foliage_sway.gdshader`: `sway` on, and each frame the copies take the plant's `self_modulate` (its phase) and the plant material's wind uniforms. A **faint dashed line** (`draw_dashed_line`, white at 60%, 1.5 px, dashes 7 px) joins it to the panel: drawn in screen space by a `SelectionLink` node in the tooltip's canvas layer, from the edge of the thing's screen box nearest the panel to the panel's edge nearest the thing. `_update_highlights()` keeps exactly the hovered and the selected thing lit, switching each on or off once (repeating it would break a swaying plant's phase).

**Selected tooltip:** while nothing is hovered, the selected thing's tooltip stays up: its name, then "Click to loot all" while it holds something, or "(Empty)". Clicking the open thing again while it holds something takes everything (`GameHud.take_all_loot()`, like the Loot All button, which then closes the panel); clicking it when empty closes the panel.

**Tooltip lines:** under the name, a thing's `interact_note` metadata in parentheses ("(Empty)"), then what clicking does: its `interact_action` metadata (crates "Click to search", set by `GeneratedWorld._build_crates`; bushes "Click to forage", set by `_build_plants`; droppings "Click to take"), else `default_action` "Click to loot" (empty string: no line); for the open (selected) thing, `open_action` "Click to loot all"; once a thing is found empty, "(Empty)" shows instead of any action. Both in the same style: smaller (15 px) and fainter (70% white). The tooltip rises to fit them. The test level sets "Empty" on anything whose loot is empty (looted empty, or empty when first opened).

**Hoverable things:** bushes (made by `GeneratedWorld`), crates (`crate.tscn`'s `Sprite` is in the `interactable` group, with metadata `interact_name` "Crate" and `loot_table`) and droppings (`Droppings` puts its sprites in the group: "Poop", "Click to take", `pickup_item` = `resources/items/poop.tres`, `pickup_owner` = itself).

**Taking things:** clicking a thing with `pickup_item` metadata takes it instead of opening loot (`worldgen_test.gd` `_take`): one of the item goes into the backpack (`PlayerInventory.pick_up`; nothing happens if it doesn't fit), `PickupFly.fly(sprite, player)` shows it being picked up, and its `pickup_owner`'s `take(sprite)` removes it (else it is freed). `PickupFly` (`scripts/effects/pickup_fly.gd`, node `PickupFly` in the test level, z 3900 absolute): a pooled copy of the sprite hops up a little and zooms to the player's chest (feet − 95 px) in 0.22 s, accelerating (t²) and shrinking to 15%, fading at the end.

## Not built yet

Click actions, hover for non-sprite things (enemies, corpses, items), a cursor autoload (the cursor is set by the level node, not a project setting).
