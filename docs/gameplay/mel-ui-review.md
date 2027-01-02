# Mel · Integrated home UI review

Local runtime `a4eab79` · First pass on the playable diorama, including the route back from the village. The offline workbook `Mel-Revisao-UI.html` presents the same build at 320 × 568 and 390 × 844 in Chromium touch emulation. The questions below need observation on a physical phone. No final UI choice has been made.

## Workbook verification

Chromium loaded all 20 views across six topics at 320 × 568, 390 × 844 and 1280 × 800. Each image decoded without horizontal page overflow. Navigation preserved the note, and the Markdown download included the selected response, the note and all six headings. Export before closing the page. These checks cover the [workbook](../../experiments/mel-ui/Mel-Revisao-UI.html) itself. Observations from a phone are still needed.

## First visit

**Find the furniture editor.** The first hint teaches dragging. The central button opens room colors. The selected sofa exposes **Personalizar** at the right of the action row. Keep the approved tap and explicit action. Ask a first-time player to change the upholstery and record the first tap. Try **Toque num móvel para editar** as a first-visit hint if the wall palette draws the tap.

**Separate a bulk action from navigation.** **Guardar tudo** sits next to the two inventory tabs. It commits immediately. Undo works during the same visit and history resets on re-entry. Check whether the player can put away just the rug and recover it without assistance. Compare a short confirmation showing the affected count for the bulk action while keeping individual storage direct.

## Return from a story

**Mention only available supports.** In a new game the cabinet is stored. Returning from the lake with the figurine selected still offers both the shelf and cabinet. A second line asks for a room tap. Try a single instruction selected from the available surfaces. With one suitable shelf, show **Toque na prateleira**. When neither support is available, guide the player to a stored support. Include occupied surfaces when testing the fallback. Preserve the wall cue for the poster.

## Editing and viewing

**Preview versus commit.** Applying a swatch persists the change. Going to the village during a preview and returning opens the last committed room. Ask what the player expects before making that transition. Test a discard prompt only for a changed draft if the behavior is surprising.

**Room framing.** At 390 × 844 both views are width-limited. **Ver sala** hides the tray and recentres the diorama at approximately the same scale. Compare a quieter viewing mode that retains the entire room and a clear **Decorar** exit. Check both zoom controls at 320 × 568.

**Covered rug.** Select via **Na sala**, rotate, place under the sofa and select again. The furniture becomes translucent during rug selection. Keep this behavior and the shared item cards. Observe whether the player finds the page arrow and returns to the rug when the visible part is too small to tap.

## Evidence to collect

Record the phone model, browser, viewport, first action, expected result and any moment where help was needed. Distinguish a problem actually seen from an idea to test. The workbook exports a local Markdown file with the reader's choices and notes. It does not send feedback or persist responses across page closes.
