# Sala Mel · Phase 3A (archived)

These instructions apply to PR #97 only. For the integrated home, see the [Mel handoff](diorama-handoff.md#mel-cutover).

The owner authorized one three-day public Firebase preview of this playtest after successful Web CI. Use the existing trusted workflow on the same-repository PR from `feat/mel-playtest` to main. No merge, live publication, renewal, save migration or physical-device acceptance was granted. The PR includes #95's frontal candidate and #96's Blender study. Use 73eddc3 as the review base for the playtest alone.

## Run and review

1. Use the pinned setup and `./tools/build.sh all` as in [cloud development](../CLOUD_DEVELOPMENT.md). The committed room works without Blender. Serve the Web export with `node tests/web/serve.mjs`. For a raw local export, visit `http://127.0.0.1:8766/index.html?sala=mel`. For a published preview, append `?sala=mel` to the versioned HTML entrypoint from build-info.json. The root opens the usual menu. Choose **Testar sala Mel**.
2. Drag the cabinet to the floor beside the right wall. Tap the plant in the tray and then the cabinet top. Move the cabinet. The plant should follow. Move a shelf object to the cabinet. Dragging into invalid space must leave the previous arrangement intact.
3. Place the picture on the right wall. Try putting the clock on the window. It should be refused. Tap repeatedly to select overlapping objects. Use **Guardar** on an occupied support, then undo at top right. Both support and contents should return. **Guardar tudo** opens up three inventory pages. Use the arrow to cycle through them.
4. Use + and −, then drag the background while zoomed in. Check portrait at 320 × 568 and 390 × 844 plus desktop mouse. Check touch cancellation, resize and reentry. Back returns to the menu. The layout lasts only in the running scene. Reload resets it. No items, settings or progress are granted through this test.
5. On a real phone, check startup, finger occlusion, control reach, small items, legibility of outlines and clipping. Compare with the existing room through the normal menu. Record device, browser and specific awkward actions. The general CI suite exercises the original path. It does not provide specific Mel or physical-device acceptance.

## Source and limitations

- For Phase 3C and later, use the [expanded runtime export](../../art/diorama/README.md#mel--phase-3c-runtime-export). On the Phase 3A branch, follow [the Mel layer process](../../art/diorama/README.md#mel--phase-2-offline-export) through pack and comparison. Then run `node art/diorama/scripts/runtime.mjs` from the root. Review the tracked PNGs and hashes under assets/art/mel and the generated scenes/mel/mel_art.gd together. No runtime 3D engine or AI image generation is involved.
- MelLayout projects metric poses using the Blender camera basis. Floor and wall snaps use 10 cm increments with edge clamping. Contact centres handle offset origins. Supported objects use a single row on the shelf or cabinet. Only the plant can also move to the floor. Undo keeps up to 40 edits. The scene is isolated from GameSession and save coordinates.
- This slice has fixed orientations and a baked window. Depth sorting, contact shadows, physical clearances and assisted picking are approximations. Check unusual overlaps, especially tall objects at wall edges. Rotation, paint, other rooms, exterior, story integration and persistence remain separate work. No changes to protected tooling or tests belong in this preview PR.

## Browser review evidence

Local Godot Web export in Chromium at 390 × 844 with emulated touch. The books moved from the shelf to the cabinet. Storing everything exposes the empty room and the inventory pages. The browser dispatches a normal release for a cancelled touch in the pinned template, so the scene intercepts DOM touchcancel first. Recheck this by interrupting an inventory drag over a valid floor tile. The cabinet should remain in the tray and undo should stay disabled.

[Books on the cabinet](mel-transfer.png) · [Empty room](mel-empty.png)
