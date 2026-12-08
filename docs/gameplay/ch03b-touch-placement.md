# CH-03B — Touch placement and inventory return

Refs [#33](https://github.com/Creative-Capivara-Games/cozy-home/issues/33). The integration baseline is `cc875c4faf05a6602791646f51e013c2ee07a4d0`, verified by [Web CI #87](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48066257288) and [Firebase Hosting #114](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48068179258).

## Tuning

| Parameter | Default | Unit and location | Rationale |
| --- | ---: | --- | --- |
| Preferred touch lift | 48 | Godot viewport units, `DecorationHome.touch_drag_offset` | Keep the established interior feel for small objects and center grabs. |
| Desired finger clearance | 10 | Godot viewport units, `DecorationHome.TOUCH_CLEARANCE` | Leave a modest gap between the pointer and the projected bottom of taller pieces. |
| Snap tolerance | 14 | Godot viewport units, `DecorationHome.snap_tolerance` | Correct small misses at footprint and surface edges while keeping free placement. |
| Selection tolerance | 10 | Godot viewport units, `DecorationHome.selection_tolerance` | Give the figurine and narrow pieces a small fallback hit area. |
| Drag activation threshold | 8 | Godot viewport units, `DecorationHome.TAP_SLOP` | Preserve the existing distinction between a tap and a drag. Inventory scrolling retains its existing threshold. |
| Source ghost opacity | 22% | Per draw primitive, `DecorationRoom.SOURCE_OPACITY` | Keep the confirmed position recognizable while the prospective item is visually dominant. |

These distances use the 360-unit short side of the Godot canvas. For example, 48 / 14 / 10 units are about 43 / 12 / 9 CSS px at 320 × 568 and 52 / 15 / 11 at 390 × 844. Home converts the adjusted pointer to room space, then adds the original grab delta in logical room units. Mouse drags and tap-to-place use the original pointer. The same screen-to-room transform converts selection and snapping distances. The centered room fit and the placement coordinate system stay the same across overlay states.

## Geometry-aware touch lift

Home first computes the unadjusted logical anchor as `room_point(pointer) + grab_delta`, with a zero grab delta for an inventory grip. Subtracting the authored anchor gives the logical upper-left corner of the item. Home projects that corner and the opposite corner using the same transform as the renderer. The resulting rectangle includes the current item scale and the portion of the item below the finger. With unconstrained interior space, an inventory poster uses its full projected height in the lift calculation. An existing lamp grabbed near its top includes almost its full height. A lamp grabbed near its base or a small figurine typically uses the preferred lift.

For viewport pointer Y `p`, projected unadjusted footprint top `t` and bottom `b`, and viewport limits `T` and `B`, the calculation is:

```text
D = max(preferred_lift, b - p + clearance)
s(u) = 3u² - 2u³, with u limited to [0, 1]
d = D * s((t - T) / (2D)) * s((B - p) / (2D))
adjusted pointer Y = p - d
```

Every term in the calculation is in viewport units except the dimensionless ramp. Over a single drag, `b - p` and `t - p` are constant because the underlying footprint follows the pointer with a fixed grab. Each ramp has slope magnitude at most `0.75/D`. The slopes have opposite signs. The adjusted pointer is therefore continuous and increases by between 0.25 and 1.75 viewport units per unit of pointer motion. At the top, the first ramp limits the lift to the headroom above the unadjusted footprint. At the lower viewport edge, `d` tends to zero, so the reachable lower anchor tends to the unadjusted lower anchor for the same grab. Inventory drags can therefore approach floor Y 180 in a landscape viewport with the room fitted to its short side. The old fixed lift placed the same limiting anchor at Y 156. Placement arbitrarily close to the bottom still follows the existing exclusive surface boundary.

The solver receives `room_point(pointer - (0, d)) + grab_delta`. It applies the same checks for the actual pointer, effective anchor, snap candidate and normalized coordinate round trip on every motion and on release. A viewport edge can reduce clearance to zero. Ramps operate on the physical stage and projected footprint. HUD and inventory obstruction remains an independent input rule. If an open tray covers the actual pointer required for a lower anchor, the player can place at a nearby exposed point and reposition with the tray closed.

## Resolution and rendering

`PlacementResolver` first checks the requested anchor and preserves any valid direct placement. For each compatible surface it intersects the surface region with the legal anchor rectangle obtained from the room bounds, item dimensions and authored anchor. A candidate is the Euclidean projection into that rectangle. The surface's upper edges are exclusive for new interactions. A 0.0001 logical-unit inset keeps projection and the normalized save round trip on the legal side of open edges. The full footprint check still accepts closed room edges. The contender within tolerance with the least displacement wins. Candidates within 0.0001 logical units of that minimum use surface layer and then the stable surface ID. Direct placements retain the surface layer priority. Furniture overlap and original saved positions are preserved.

Home checks the actual pointer and effective requested anchor against the HUD and tray before resolution. The resolver accepts an anchor predicate and checks the projected anchor and its surface-normalized round trip. Each surface contributes a single geometric projection. A covered projection cannot move along that surface searching for a gap. The room draws the same result used on release, with a check for an exact valid result, a diamond for a snapped result, or a cross for a rejection. Legal anchor guides are drawn under the overlays and retain the existing distinction between authored surfaces and scenery.

Exact hit testing walks the same z-order the room draws. Only a miss can use the nearest eligible rectangle within the configured tolerance. This fallback also applies with a placed item selected. A tap on empty space repositions that selected item. An armed inventory item keeps tap-to-place priority even over existing furniture. The selected placed item gets an outline and a contextual HUD action. A repositioning gesture fades only its confirmed source after crossing the threshold. The save uses the same pipeline again at the release position. During an unresolved write the room shows the confirmed snapshot and a saving status. Cancelled gestures clear their transient state, including in the Web template's capture-phase touch-cancel path. A failed write retains the confirmed room. A conflict redraws the winning snapshot or returns to the save menu when no active snapshot can be recovered.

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

The native reachability matrix tests all six compatible item/surface combinations at six viewport sizes. It samples monotonicity and footprint limits with three grab heights. It drives real projected inventory-grip and motion events to the 2%, 50% and 98% points of the legal vertical interval. Of 108 sampled destinations, 105 were open and previewed directly. The three exceptions were the lowest sofa, plant and lamp floor destinations at 320 × 568 with the portrait tray open. Their release pointer crosses the tray. Each combination committed from its last exposed preview and advanced the save by one revision.

The Chromium Web export captures place the landscape sofa with the pointer at (422, 386) CSS px on an 844 × 390 viewport. The rendered preview estimates logical anchor (90.0, 177.85) and the save records (90.0, 178.05). At pointer Y 314, 350 and 386, the observed gap below the sofa was approximately 43, 18 and 1 CSS px. On 390 × 844, the inventory poster saves at (94.62, 64.46) from pointer (205, 449), and the repositioned lamp saves at (76.57, 137.15) from its near-top grab and pointer (166, 535). Those are the active, rendered footprints measured before release. Pixel estimates include rasterization of the placeholder fills and outlines. Exact test and export results are recorded on the two PRs.

The empty-tray native fixture waits for the armed-item overlay to finish layout before input. The browser return test samples the contextual label in its actual HUD bounds and activates it by touch on mobile. Touch browsers need not emulate a mouse hover for that activation. The test verifies that switching from the sofa to the figurine leaves the saved snapshot intact, then checks the written return and the restored inventory.

## Review sequence

The protected tests must land first. The runtime PR is stacked on the test branch to keep changes to runtime and gameplay documentation only. After owner-approved test integration, retarget the runtime to main and rerun Web CI there. A physical-device follow-up should test how much of the top-anchored poster stays visible, precise shelf taps near edges, whether the three cue shapes read during fast drags, and whether the return affordance is discoverable in both orientations. The current snap aids apply only near legal anchors inside the existing 180 × 180 room. The more general layout, overlay occlusion and placement-space refinements belong to CH-13. Fullscreen belongs to CH-01A.
