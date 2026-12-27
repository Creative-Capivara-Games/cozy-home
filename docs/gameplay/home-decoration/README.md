# Decorar · approved design for the next batch

[Issue #41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41) · [Guide 45](../room-art-handoff.md#placement-checkpoint-45) · [Plan 48](../home-portrait-plan.md#progress-log) · [Resume prompt](../../../RETOMADA.md)

The owner approved the plan and sketches after reviewing the [#92](https://github.com/Creative-Capivara-Games/cozy-home/pull/92) room. The game at `837b846` predates these refinements. Start with direct selection and individual color. The current global **Cores** tab and the list of placed pieces in the tray are superseded.

[Download the offline prototype](prototype.html) with GitHub's **Download raw file** action. Open it locally and tap the sofa. Try **Personalizar → Lagoa → Aplicar → Guardar**, then tap the thumbnail and the placement marker. Switch examples to explore the wall and shelf. Compare both floors with the controls below or beside the room. The prototype uses fixed positions and resets on example changes. It does not read or write a game save.

## 1. Select the piece

In **Decorar**, a short tap or click outlines the actual target and opens a bottom panel with its name, **Guardar** and **Personalizar**. Keep the selected object visible. A free floor tap clears the selection. Preserve direct dragging. Movement, pinch or rotation must not trigger a tap on release. Make partially obscured pieces and support surfaces reachable in the room, even after removing their tray entries.

![Tap the sofa, choose an action and preview Lagoa](01.png)

## 2. Apply one finish

| Target | Color region | Preserve |
| --- | --- | --- |
| Sofá | Estofado | Cushions, frame and legs |
| Armário | Portas | Top, flowers and handles |
| Planta | Vaso | Leaves and ornaments |
| Luminária | Cúpula | Stem and base |
| Prateleira | Tábua | Brackets and objects on top |
| Parede | Pintura | Window, trim and lighting |

A free wall tap offers **Personalizar** only. Movable objects without a paint region offer **Guardar** only. Distinguish a plant tap from a shelf tap. The panel identifies the target and region, shows the eight shared swatches and marks the active choice by name and checkmark. **Original** previews the selected target's default. **Cancelar**, close or back discards the preview. Only **Aplicar** commits a change. Preserve color across moves, storage, placement and reload.

Start with sofa and wall. At `837b846`, `scripts/domain/paint_palette.gd` accepts only those two targets. Reuse semantic IDs in `personalization.living_room`. Check validation in `scripts/domain/save_state.gd` and writes in `scripts/services/game_session.gd` before enabling the four new regions. Keep ownership checks, revision conflict recovery, legacy coordinates and v1–v5 loads. Obtain separate approval for any schema or compatibility change. Review new masks and artwork separately.

![Only the selected doors, pot or wall can change](02.png)

## 3. Show stored items only

At the runtime baseline, `scenes/home/decoration_home.gd` supplies both lists and `DecorationInventory.show_items()` in `scenes/home/decoration_inventory.gd` iterates over `stored + placed`. Render only the stored list. Keep ownership and placed-item lookup intact, including starters, earned items, legacy placements and supported children.

- **Guardar** restores one thumbnail with the saved finish. Successful placement removes it. Show **Tudo na sala** in a compact tray when empty.
- Tapping or dragging a thumbnail starts placement. Cancellation, invalid drop and failed writes preserve the committed state. Never show the same owned item in both places.
- Before storing an occupied support, confirm the affected group. Cancel leaves it intact. Confirm stores each item once in one operation. **Desfazer** restores the group, poses, support links and finishes.

![Stored sofa, compact empty tray and occupied shelf confirmation](03.png)

## 4. Scale the floorboards

Start with **14 × 80 cm** staggered boards. At 38 units/m the 68-unit sofa spans about 1.79 m or 13 board widths. Project the seams with the same 20% perspective as the furniture. Use subtle grain and joints. Preserve window light, trim, contact shadows, camera and usable area. Compare the sofa and cabinet at back, middle and front, with and without the drag grid. If the joints distract on phones, compare 16 × 80 cm before final art approval.

The seams are decorative. Keep the 28 × 24 floor grid, 20 cm floor and wall steps, 10 cm support steps and legacy 240 × 180 mapping unchanged.

![Current and proposed floorboards at the same camera position](04.png)

## 5. Verify the result

- Ask a player to recolor the sofa, store it and put it back without hints. Reload. Check that only the upholstery changed, the color survived and the tray has no duplicate.
- Exercise mouse and touch, 320 × 568, 390 × 844 and desktop, 44 CSS px minimum controls, both foreground corners, occlusion, pinch, rotation, cancellation, group undo, old saves and write conflicts.
- Keep protected test changes separate. Verify the integrated candidate under the repository runbook. Record the exact build, device, OS, browser, display mode and physical results separately from CI. Retain the [phone checklist](../room-art-handoff.md#physical-phone-review), including audio under drag.

![Approved order and acceptance exercise](05.png)

The local Chromium interaction checks covered 320 × 568, 390 × 844 and 1100 × 840. They exercised preview, cancellation, apply, storage, replacement, support confirmation and undo in the mockup. Game validation and physical acceptance remain open. The approved plan grants no merge or publication permission.

The five Portuguese boards reproduce the approved PDF pages. The standalone HTML study embeds project artwork from `assets/art/v02` and [font subsets](FONT-NOTICES.txt). Keep this material in documentation only.
