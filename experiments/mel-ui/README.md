# Mel · Phase 3D design review

[Annotated walkthrough in Brazilian Portuguese](Revisao-Sala-Mel.pdf) · [Handoff](../../docs/gameplay/diorama-handoff.md#phase-3d)

This offline review compares four control combinations. The owner approved the Phase 3C mechanics and chose A + C for the Phase 3D Godot playtest. The PDF and prototype preserve the original alternatives for comparison. The final UI, integration and physical-device acceptance remain open. The study lives outside the Godot import path. It uses the project's original Mel renders and two upholstery masks. It has no network calls, game save access or external fonts.

## Archived frontal review

This material describes the retired frontal home at `cb9bdb1`. Its proposals are out of scope for Mel. See the [current direction](../../docs/gameplay/diorama-handoff.md#mel-cutover).

Open [flow/index.html](flow/index.html) locally for seven comparisons. The left side shows the existing main game. The right side adds HTML UI mockups to the same frames. Click a frame to enlarge it. Decisions stay in memory and can be downloaded as text. This page runs offline, has no save access and lives outside the Godot import path.

Run `node experiments/mel-ui/flow/pack.mjs` at the repository root to generate `build/Vila-do-Ipe-UI.html` with embedded PNGs. Print the page in Chromium with background graphics, CSS page sizes and no browser headers for the seven-page PDF. The offline artifact was checked at 320 × 568, 390 × 844, 900 × 720 and 1280 × 840. Checks covered image loading, navigation, enlargement, choices and a text download with accented notes.

### Captured evidence

The 20 selected frames are original canvas captures of the local Cozy Home runtime `6c54b6f`. Only documentation changed up to the [PR #100](https://github.com/Creative-Capivara-Games/cozy-home/pull/100) head `78656a7`. Use the project's single-worker Chromium setup with the local Web artifact. Each of these five probes ran in a fresh profile with touch emulation at 390 × 844 and 320 × 568 and mouse at 1280 × 720. They are separate from CI. The compact run used the visible Vila button coordinates after OCR missed its small label.

| Probe | Result |
| --- | --- |
| New game, Vila, A criatura do lago, complete search and dialogue, Concluir, Casa, Decorar | The figure was owned once. Selecting its card and tapping the shelf placed it at column 3, row 0. The saved grid and rendered item survived reload. |
| Same story, choose Decorar em casa instead | One tap from the final speech instead of three. The tray and reloaded room matched the corresponding frames from the longer route byte for byte at each size. |
| Place the sofa, then drag it over the wall immediately | The previous success notice and the invalid X appeared together. The invalid frame was captured 349–455 ms after the saved frame in these runs. Releasing restored the sofa and left the current save byte for byte unchanged. |
| Toggle music mute, restore it, mute effects, close and reopen settings | The controls retained the effects mute state. Both rows use the same Mudo label. This was a visual check. Audio output was not measured. |
| Complete O cartaz do espetáculo | Alternating two taps and dragging placed all six pieces and opened the reward screen. The search activity also showed a check and text count after finding the first object. |

The task scripts used known targets. These results establish reachable paths and visible states. Player comprehension, physical accuracy and perceived comfort still need human observation.

## Open the prototype

The delivered `Mel-3D.html` opens directly in a browser. To reproduce it, generate the expanded Mel kit through the packing step in the [Phase 3C art recipe](../../art/diorama/README.md#mel--phase-3c-runtime-export) and run `node experiments/mel-ui/pack.mjs` from the root. Open `build/Mel-3D.html`. The source template needs the embedded layers from the packer.

The four pieces use fixed placements. Only the sofa has upholstery swatches. The sofa and rug alternate between two orientations. The rug can move between the center and a spot partly under the sofa. This review isolates selection and the tray. Free placement, zoom, room colors, progression and persistence stay in the game.

## Original comparison script

1. Keep C fixed. Select the sofa, preview Lilás, cancel, apply, then rotate. Repeat with A and B. A restores a dedicated **Personalizar** action. B shows swatches immediately. Observe if users can still find rotation and storage.
2. Keep the paint option fixed. Find the partially covered rug using only the tray. Store it, retrieve it and undo. C splits stored and placed items into tabs. D keeps a stable card position with a state label. Verify both a familiar item and an unfamiliar reward with a larger inventory before deciding.
3. Combine the preferred options and repeat without coaching. Record the first missed action and whether the player could identify the selected piece, the editing target and the effect of cancelling. Review the result with the owner before implementation.

## Evidence

The game captures come from the Phase 3C Web export at `afab92a` and the matching Playwright report. Only documentation changed through the verified PR #99 head `5463614`. A seeded single-sofa save isolates the previous room's selection controls. A separate new game followed **Vila → A criatura do lago → reward → dialogue → Casa → Decorar**. Mel remains a separate temporary room. The PDF labels prototype screens on pages 3 and 5. The original room's invalid-drop capture on page 11 shows a previous save notice alongside the invalid destination. Check timing during real use before assigning a fix.

Local Chromium checks covered the game at 320 × 568 and 390 × 844 with emulated touch and at 1280 × 720 with mouse. The standalone HTML was exercised at the same phone sizes and 1280 × 800 with mouse. All four combinations passed selection, preview, cancel, apply, rotation, storage, retrieval and undo checks. Prototype buttons were checked for at least 44 CSS pixels in both dimensions and horizontal overflow in the tested states. Human discoverability and physical touch accuracy remain unverified.
