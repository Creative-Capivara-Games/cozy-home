# CH-03B — Touch placement and inventory return

Refs [#33](https://github.com/Creative-Capivara-Games/cozy-home/issues/33). The integration baseline is `cc875c4faf05a6602791646f51e013c2ee07a4d0`, verified by [Web CI #87](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48066257288) and [Firebase Hosting #114](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48068179258).

## Tuning

| Parameter | Default | Unit and location | Rationale |
| --- | ---: | --- | --- |
| Touch drag offset | 48 | Godot viewport units, `DecorationHome.touch_drag_offset` | Move the preview above the finger without changing the inventory or furniture anchor. |
| Snap tolerance | 14 | Godot viewport units, `DecorationHome.snap_tolerance` | Correct small misses at footprint and surface edges while keeping free placement. |
| Selection tolerance | 10 | Godot viewport units, `DecorationHome.selection_tolerance` | Give the figurine and narrow pieces a small fallback hit area. |
| Drag activation threshold | 8 | Godot viewport units, `DecorationHome.TAP_SLOP` | Preserve the existing distinction between a tap and a drag. Inventory scrolling retains its existing threshold. |
| Source ghost opacity | 22% | Per draw primitive, `DecorationRoom.SOURCE_OPACITY` | Keep the confirmed position recognizable while the prospective item is visually dominant. |

These distances use the 360-unit short side of the Godot canvas. For example, 48 / 14 / 10 units are about 43 / 12 / 9 CSS px at 320 × 568 and 52 / 15 / 11 at 390 × 844. The Home transforms the offset pointer into room space once and adds the grab delta measured in logical room units. Mouse drags and tap-to-place use the original pointer. The same screen-to-room transform converts selection and snapping distances. The centered room fit and the placement coordinate system stay the same across overlay states.

## Resolution and rendering

`PlacementResolver` first checks the requested anchor and preserves any valid direct placement. For each compatible surface it intersects the surface region with the legal anchor rectangle obtained from the room bounds, item dimensions and authored anchor. A candidate is the Euclidean projection into that rectangle. The surface's upper edges are exclusive for new interactions. A 0.0001 logical-unit inset keeps projection and the normalized save round trip on the legal side of open edges. The full footprint check still accepts closed room edges. The contender within tolerance with the least displacement wins. Candidates within 0.0001 logical units of that minimum use surface layer and then the stable surface ID. Direct placements retain the surface layer priority. Furniture overlap and original saved positions are preserved.

Home checks the actual pointer and effective requested anchor against the HUD and tray before resolution. The resolver accepts an anchor predicate and checks the projected anchor and its surface-normalized round trip. Each surface contributes a single geometric projection. A covered projection cannot move along that surface searching for a gap. The room draws the same result used on release, with a check for an exact valid result, a diamond for a snapped result, or a cross for a rejection. Legal anchor guides are drawn under the overlays and retain the existing distinction between authored surfaces and scenery.

Exact hit testing walks the same z-order the room draws. Only a miss can use the nearest eligible rectangle within the configured tolerance. An armed inventory item keeps tap-to-place priority. The selected placed item gets an outline and a contextual HUD action. A repositioning gesture fades only its confirmed source after crossing the threshold. The save uses the same pipeline again at the release position. During an unresolved write the room shows the confirmed snapshot and a saving status. Cancelled gestures clear their transient state, including in the Web template's capture-phase touch-cancel path. A failed write retains the confirmed room. A conflict redraws the winning snapshot or returns to the save menu when no active snapshot can be recovered.

## Inventory return

`GameSession.return_item()` requires an active session and an owned, placed, movable item. It removes that one placement without modifying ownership, activity completion or the remaining records and orders. Unknown, unowned and fixed IDs return `ERR_INVALID_PARAMETER`. An already unplaced item returns `ERR_DOES_NOT_EXIST` without writing. The usual `ERR_UNCONFIGURED` and `ERR_BUSY` guards apply. Return and placement share the existing validate-copy-and-commit flow and compare-and-swap recovery. Schema v1 represents unplaced inventory through ownership and the absence of a placement.

The HUD offers **Guardar no inventário** after a placed item is selected. It is an overlay and blocks placement under it. The inventory and the room are refreshed from the same authoritative snapshot. The fixed shelf remains a room fixture. Empty inventory continues to use the compact portrait or landscape tray, with a wrapped message in its bounded container.

## Validation

Both local checkouts used Godot 4.7.2 stable, Node 24.22.3, Chromium 151.0.7922.34 and the existing Tesseract pipeline. The export used the pinned single-threaded Web templates. Playwright used one worker and the existing 60-second scenario deadline.

```sh
./tools/setup.sh
sha512sum -c tools/godot.sha512
npm ci --ignore-scripts
./tools/build.sh all
node tools/hosting/artifact.mjs prepare
node tools/hosting/artifact.mjs verify
npm run test:web
npm run test:web -- --reporter=list,html,json
```

Artifact preparation uses the checkout commit, a local validation run ID and attempt, and the PR number when assigned. The browser runner uses the pinned Chromium binary through `PLAYWRIGHT_CHROMIUM_EXECUTABLE` and the available English and Portuguese Tesseract data through `TESSDATA_PREFIX`.

The protected-only checkout passed 277 Godot assertions, Web export, four artifact checks and 27 Playwright scenarios. Its five expected browser skips are four runtime-specific cases across the two projects and the desktop run of the touch-scroll case. The combined checkout passed 320 Godot assertions, Web export, four artifact checks and 31 Playwright scenarios. The sole skip was the desktop variant of the touch-scroll case. The longest scenario took 13.588 seconds and exercised the active snapped preview, distant rejection and direct placement on desktop. See the runtime PR for viewport evidence.

The empty-tray native fixture waits for the armed-item overlay to finish layout before input. The browser return test samples the contextual label in its actual HUD bounds and activates it by touch on mobile. Touch browsers need not emulate a mouse hover for that activation. The test then verifies the written snapshot and the returned item in the inventory.

## Review sequence

The protected tests must land first. The runtime PR is stacked on the test branch to keep changes to runtime and gameplay documentation only. After owner-approved test integration, retarget the runtime to main and rerun Web CI there. A physical-device follow-up should test how much of the top-anchored poster stays visible, precise shelf taps near edges, whether the three cue shapes read during fast drags, and whether the return affordance is discoverable in both orientations. The current snap aids apply only near legal anchors inside the existing 180 × 180 room. The more general layout, overlay occlusion and placement-space refinements belong to CH-13. Fullscreen belongs to CH-01A.
