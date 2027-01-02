# Mel · Phase 3D design review

[Annotated walkthrough in Brazilian Portuguese](Revisao-Sala-Mel.pdf) · [Handoff](../../docs/gameplay/diorama-handoff.md#phase-3d)

This offline review compares four control combinations. The owner approved the Phase 3C mechanics and chose A + C for the Phase 3D Godot playtest. The PDF and prototype preserve the original alternatives for comparison. The final UI, integration and physical-device acceptance remain open. The study lives outside the Godot import path. It uses the project's original Mel renders and two upholstery masks. It has no network calls, game save access or external fonts.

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
