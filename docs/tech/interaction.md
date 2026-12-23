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
| Test level `WorldUi/Tooltip` | The tooltip `Label` (20 px, black outline), on its own `CanvasLayer` (layer 9, under the HUD's 10) so hiding the debug HUD with ` / ~ doesn't hide it |

## How it works

- On ready it sets the arrow as the custom cursor (`Input.set_custom_mouse_cursor`, hotspot (4, 4) at the tip). It also sets `point_cursor` as the image of the POINTING_HAND shape (hotspot (14, 2), the fingertip) and `grab_cursor` as DRAG (hotspot (16, 12)). On leaving the tree it restores the system cursors.
- Every frame it looks for the hovered thing under the mouse (`get_global_mouse_position()`): nodes in the `interactable` group (currently `Sprite2D`s only), where the point is inside the sprite's rect and on an opaque pixel (`is_pixel_opaque`, so bush shapes, not boxes), and whose center is within `reach` (190 px; 280 until 2026-12-07) of the player's chest (feet + (0, −80)). Ones more than reach + 400 px away along x are skipped first, cheaply (the endless world has many). If several match, the one drawn on top (summed `z_index`) wins. Nothing is hovered while the mouse is over a HUD control.
- Hovered: the cursor becomes the hand (hotspot (16, 3)), the sprite's `modulate` becomes `highlight` (1.22, 1.22, 1.14), and the tooltip shows its `interact_name` meta, centered 6 px above the top of its rect (converted to screen space with the canvas transform). For swaying plants (meta `sway_phase_in_red`) the red channel of `self_modulate` is divided by the highlight's red, so the sway phase doesn't jump; it's restored on unhover.
- Signal `hovered_changed(target)` for future actions (clicking to search a bush, etc.).

## To make something hoverable

Add it to the `interactable` group and give it an `interact_name` meta. It must be a `Sprite2D` for now.

## Interact key

Clicking the hovered thing (the `attack` action) or pressing `interact` (F) emits `InteractionHover.interacted(target)`, except that a click while fighting (`PlayerCombat.is_fighting(fight_window)`: a swing under way (wind-up to recovery), or a hit landed in the last `fight_window` 0.6 s; until 2026-12-07 any swing in the last 1.5 s counted, and since a click in that window swings, clicking a crate kept the window open for seconds) is left to the sword: it swings instead of looting (F still loots) and uses up the event, so the click doesn't swing a weapon. While the player aims a gun (`PlayerCombat.is_aiming()`, since 2026-12-09) nothing is hovered at all (no highlight, no hand cursor, F and clicks don't loot) and a click is left to the gun. While an item is held on the HUD cursor it does nothing (the HUD puts the item back instead). InteractionHover comes after the player in the level's tree, so it sees unhandled input before `PlayerCombat`. The test level opens the thing's loot panel (see `hud.md`).

**Cursor switching:** the ARROW cursor's image (arrow or hand) is rebuilt only when it changes (`_arrow_image`; `set_custom_mouse_cursor` costs about 0.6 ms). (A red-outlined arrow over enemies after the player, with a red reticle dot edge, was tried on 2026-12-22 and removed the same day.)

**Selected:** `set_selected(target, panel)` keeps a thing highlighted while the mouse is elsewhere. The test level selects whatever the loot panel shows (passing the panel), and clears it when the panel closes. The selected thing also gets a **white outline**: a `SelectionOutline` node placed just before its sprite under the same parent (it copies the sprite's transform, z and visibility every frame; until 2026-12-07 it was the sprite's child behind it, but a sprite with blood stains clips its children to itself, so the outline filled the whole crate white) holding eight copies of the sprite (texture, offset, region, flip) nudged `outline_width` (3.5 world px, divided by the sprite's scale) in eight directions, drawn as a flat `outline_color` silhouette by `assets/shaders/selection_outline.gdshader` (unshaded). For swaying plants the shader rocks exactly like `foliage_sway.gdshader`: `sway` on, and each frame the copies take the plant's `self_modulate` (its phase) and the plant material's wind uniforms. A **faint dashed line** (`draw_dashed_line`, white at 60%, 1.5 px, dashes 7 px) joins it to the panel: drawn in screen space by a `SelectionLink` node in the tooltip's canvas layer, from the edge of the thing's screen box nearest the panel to the panel's edge nearest the thing. **Opening** (since 2026-12-07): when `set_selected` gets a new thing and panel, the line draws out from the thing over `link_grow_time` (0.2 s, easing out), then the panel appears from the line's end over `panel_grow_time` (0.2 s): `modulate.a` 0 → 1 and `scale` `panel_start_scale` (0.7) → 1, cubic ease-out, with `pivot_offset` set to where the line meets it. The line's end uses the panel's unscaled rect (`_panel_rect`), so it doesn't move as the panel grows. **Closing** plays it backwards: `_reveal` counts down instead of up (`_leaving`), so the panel shrinks and fades into the line's end, then the line draws back to the thing. The test level clears the selection on the loot panel's `closing_started` (see `hud.md`: the panel stays on screen `close_delay` = `panel_grow_time`, ignoring the mouse), and the line keeps the thing and the panel's last rect (`_link_target`, `_link_panel`, `_link_panel_rect`) after the highlight and outline are gone. Closed partway through opening, it reverses from where it was; reopened while closing, it turns back. Changing the selection to another thing snaps the old panel back to full size and opacity. The panel is visible (at alpha 0) during the line phase, so it already takes clicks. `_update_highlights()` keeps exactly the hovered and the selected thing lit, switching each on or off once (repeating it would break a swaying plant's phase).

**Selected tooltip:** while nothing is hovered, the selected thing's tooltip stays up: its name, then "Click to loot all" while it holds something, or "(Empty)". Clicking the open thing again while it holds something takes everything (`GameHud.take_all_loot()`, like the Loot All button, which then closes the panel); clicking it when empty closes the panel. A thing that is already empty (not open) does nothing when clicked (the test level returns before opening a panel; since 2026-12-09).

**Tooltip lines:** under the name, a thing's `interact_note` metadata in parentheses ("(Empty)"), then what clicking does: its `interact_action` metadata (crates "Click to search", set by `GeneratedWorld._build_crates`; bushes "Click to forage", set by `_build_plants`; droppings "Click to take"), else `default_action` "Click to loot" (empty string: no line); for the open (selected) thing, `open_action` "Click to loot all"; once a thing is found empty, "(Empty)" shows instead of any action. Both in the same style: smaller (15 px) and fainter (70% white). The tooltip rises to fit them. The test level sets "Empty" on anything whose loot is empty (looted empty, or empty when first opened).

**Hoverable things:** bushes (made by `GeneratedWorld`), crates (`crate.tscn`'s `Sprite` is in the `interactable` group, with metadata `interact_name` "Crate" and `loot_table`) and droppings (`Droppings` puts its sprites in the group: "Poop", "Click to take", `pickup_item` = `resources/items/poop.tres`, `pickup_owner` = itself).

**Taking things:** clicking a thing with `pickup_item` metadata takes it instead of opening loot (`worldgen_test.gd` `_take`): one of the item goes into the backpack (`PlayerInventory.pick_up`; nothing happens if it doesn't fit), `PickupFly.fly(sprite, player)` shows it being picked up, and its `pickup_owner`'s `take(sprite)` removes it (else it is freed). `PickupFly` (`scripts/effects/pickup_fly.gd`, node `PickupFly` in the test level, z 3900 absolute): a pooled copy of the sprite hops up a little and zooms to the player's chest (feet − 95 px) in 0.22 s, accelerating (t²) and shrinking to 15%, fading at the end.

## Not built yet

Click actions, hover for non-sprite things (enemies, corpses, items), a cursor autoload (the cursor is set by the level node, not a project setting).
