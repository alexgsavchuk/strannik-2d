# Tech — Cursor and hovering

_Implementation notes. Agents keep this in sync with the code and may edit it freely._

**Status (2026-12-02):** custom arrow and hand cursors; hovering a bush within reach highlights it and shows its name. Nothing can be done to a bush yet (no click action).

## Pieces

| File | Role |
|---|---|
| `assets/ui/cursors/cursor_arrow.svg`, `cursor_hand.svg` | The two cursors, 32 × 32: from the user's duotone icons, recolored with a solid white inside and a black outline |
| `scripts/ui/interaction_hover.gd` | `InteractionHover` (`Node2D`, node in the test level): cursor, hover detection, highlight, tooltip |
| Test level `WorldUi/Tooltip` | The tooltip `Label` (20 px, black outline), on its own `CanvasLayer` (layer 9, under the HUD's 10) so hiding the HUD with Esc doesn't hide it |

## How it works

- On ready it sets the arrow as the custom cursor (`Input.set_custom_mouse_cursor`, hotspot (4, 4) at the tip). On leaving the tree it restores the system cursor.
- Every frame it looks for the hovered thing under the mouse (`get_global_mouse_position()`): nodes in the `interactable` group (currently `Sprite2D`s only), where the point is inside the sprite's rect and on an opaque pixel (`is_pixel_opaque`, so bush shapes, not boxes), and whose center is within `reach` (280 px) of the player's chest (feet + (0, −80)). If several match, the one drawn on top (summed `z_index`) wins. Nothing is hovered while the mouse is over a HUD control.
- Hovered: the cursor becomes the hand (hotspot (16, 3)), the sprite's `modulate` becomes `highlight` (1.22, 1.22, 1.14), and the tooltip shows its `interact_name` meta, centered 6 px above the top of its rect (converted to screen space with the canvas transform). For swaying plants (meta `sway_phase_in_red`) the red channel of `self_modulate` is divided by the highlight's red, so the sway phase doesn't jump; it's restored on unhover.
- Signal `hovered_changed(target)` for future actions (clicking to search a bush, etc.).

## To make something hoverable

Add it to the `interactable` group and give it an `interact_name` meta. It must be a `Sprite2D` for now.

## Not built yet

Click actions, an interact key, hover for non-sprite things (enemies, corpses, items), a cursor autoload (the cursor is set by the level node, not a project setting).
