# Mel · Integrated home UI review

Local runtime `a4eab79` · First pass on the playable diorama, including the route back from the village. The offline workbook `Mel-Revisao-UI.html` presents the same build at 320 × 568 and 390 × 844 in Chromium touch emulation. The questions below need observation on a physical phone. No final UI choice has been made.

## Touch review

Start with the [six-task phone session](../../experiments/mel-ui/Teste-Celular.html) and an initial Mel room in a test profile. Show the illustrated workbook only after recording the first actions. The form records device details, first touch, help and expectations locally in memory. Export the Markdown or copy the summary before closing. All six tasks, backward navigation and both download actions passed Chromium checks at 320 × 568, 390 × 844 and 1280 × 800.

Two exploratory touch runs used the verified Web build over loopback, one per phone size. The observations below are reproducible input checks. Actual player intent and ease of use still need a physical phone.

- **Sofa selection.** Starting on the sofa at the same relative point, send a touch start, a horizontal touch move to the right and a release. Check the controls and the current IndexedDB revision, then close the selection or undo the move before repeating. At 320 × 568, 4 CSS pixels selected the sofa, while 6 and 8 moved it. At 390 × 844, 4 and 6 selected it, while 8 moved it. A move wrote (600, 1700) mm from (524, 1632) mm. The drag threshold in `MelRoom._track` uses six logical units. Observe whether an intended tap moves the sofa and whether intentional small drags remain easy before changing the threshold.
- **Shelf and books.** From the initial room, choose **Na sala → Prateleira → Guardar**. Both the shelf and books leave the room. Stored count increases from three to five. The shelf is the fourth card and the books appear on the second page. Undo restores the pair in the same visit. Repeating storage and reloading preserves both in storage and clears undo history. Ask the player to predict the effect first. Consider a contextual notice naming the supported pieces if the result surprises them.
- **Rug.** Selecting the third card in **Na sala** exposes the rug through translucent furniture. Storing it leaves five pieces in place. Undo restores the full layout. The page arrow cycled back to the first page. Storing all six and undoing also restored the original layout.

The workspace also contains a convenience file, `Mel-Jogar.html`, with the same packed game and WebAssembly as the tested export. Its loader reads embedded compressed files, bundles the audio worklets and skips the PWA update check on local file URLs. Separate Chromium file-mode runs at both sizes covered sofa customization, undo, the above interactions, reload and Continue. Local HTML execution and storage vary by phone browser. Use the original verified artifact for hosting and release checks. The illustrated touch findings are in `Mel-Revisao-Toque.html` in the same workspace.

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
