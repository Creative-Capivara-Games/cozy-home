# CH-13B — Room geometry, placement and camera

Refs [#41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41), [approved contracts](ch13-approved-contracts.md), [CH-03B](ch03b-touch-placement.md) and [CH-11](ch11-narrative.md). Approved integration baseline `dea7fb12f602d9df9cfee5f33c3d97e457c6e797`: [Web CI #182](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/49374904715), [Hosting #237](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/49378600806). This delivery is geometry, camera, interaction and persistence eligibility only. The current original procedural placeholders retain their palette; no CH-06E reviewed raster, new neighborhood map, CH-13C skin, CH-07D1 audio or narrative content is promoted.

## Authored geometry

The logical room is 240 × 180 and the compatible native room art is 480 × 360 (density 2). `RoomDefinition` owns bounds, horizon (127), density, typed fixtures, protected landmark rectangles and `SurfaceDefinition` resources. The fixed shelf pivot is (184, 62); the window landmark is (19, 18, 46, 43). The shelf's visual landmark is (161, 62, 46, 12). The original v6 360 × 360 room is not stretched or loaded; the provisional procedural wall/floor extends continuously outside the fitted logical room. Final CH-06 artwork must use the expanded native grid. Room and item textures are only drawn when their exact density dimensions match, with nearest filtering, and inventory icons preserve aspect ratio. Mismatched textures fall back to the provisional silhouettes; the future reviewed integration must replace them explicitly and validate identity/dimensions, not rely on fallback as artistic acceptance.

`ItemGeometry` defines the visual rectangle, pivot, support/contact rectangle and selection rectangle independently in item-local logical coordinates. All placements reference the pivot world position. `ItemDefinition` exposes those rectangles and the expected art size. Historical synthetic definitions continue to use the legacy size/anchor properties.

The owner approved the revised furniture proportions on 2026-12-15 after comparing CH-13B at 1.0× with the [owner-approved stable 180×180 build](https://cozy-home-b3df0.web.app/versions/63e23f6cb53febde593463a88e4316a7abbbd367889a8d99233b39c56f997e2c/index.html), source `9ad995b5bafae2216e6fd73b824484701eb5f611`. The four revised rows below supersede the historical v6 catalog values. Poster, fixed shelf, surfaces and landmarks retain their authored definitions. The procedural placeholders use these rectangles directly. Future CH-06 artwork must verify the visible silhouette and transparent padding at both phone widths, align contact pixels to the pivot and support region, and verify selection against the actual rendered shape. Preserve the [historical v6 manifest](../../experiments/ch06e/v6-manifest.json) as an art reference.

| Item | Visual bounds | Pivot | Contact region | Selection region | Texture at 2× |
| --- | --- | --- | --- | --- | --- |
| sofa | (0,0,68,34) | (34,34) | (5,28,58,6) | (1,1,66,33) | 136×68 |
| fixed_shelf | (0,0,46,12) | (23,0) | (0,0,46,2) | (0,0,46,12) | 92×24 |
| plant | (0,0,22,32) | (11,32) | (5,30,12,2) | (0,0,22,32) | 44×64 |
| floor_lamp | (0,0,22,54) | (11,54) | (2,49,18,5) | (0,0,22,54) | 44×108 |
| framed_show_poster | (0,0,29,37) | (14.5,0) | (5,0,19,37) | (0,0,29,37) | 58×74 |
| vintage_figure | (0,0,16,18) | (8,18) | (2,16,12,2) | (0,0,16,18) | 32×36 |

| Stable surface | Normalized coordinate region | Actual support region | Layer |
| --- | --- | --- | ---: |
| floor | (0,127,240,53) | (3,131,234,49) | 2 |
| wall | (0,0,240,127) | (0,0,240,127) | 0 |
| shelf | (161,62,46,8) | (163,62,42,8) | 1 |

The solver intersects the anchor-region rectangle, the room bounds eroded by visual bounds, and the support surface eroded by the local contact patch. Only the contact patch belongs on a floor or shelf; a tall item may visually overlap the wall. The poster's mounting patch spans its height so it cannot extend into the floor. The exact legal anchors are shown below (surface end edges are exclusive, normalized round-trip checks apply).

| Pair | Legal x | Legal y |
| --- | --- | --- |
| sofa / floor | 34–206 | 137–<180 |
| plant / floor | 11–229 | 133–<180 |
| lamp / floor | 12–228 | 136–<180 |
| poster / wall | 14.5–225.5 | 0–90 |
| plant / shelf | 169–199 | 64–<70 |
| figure / shelf | 169–199 | 64–<70 |

Direct placement is preserved when eligible; otherwise projection to the nearest eligible compatible anchor within the existing screen-space snap tolerance wins, with layer/stable-ID tie-breaking. `PlacementResolver.is_eligible()` checks both the requested anchor and normalized round-trip; `is_eligible_coordinates()` is the same authoritative normalized predicate used for session writes and restored rendering. The UI independently blocks actual pointers and requested/projected anchors under overlays. Guide outlines are derived from legal anchor rectangles; the existing check, diamond and cross convey direct/snapped/invalid feedback independently of color. Layer and saved order remain deterministic; selection walks the separate authored hit area in the rendered order, then the existing nearest tolerance fallback. The fixture shelf stays fixed. No collision packing or occlusion-driven relocation is introduced.

## Camera and interaction

`RoomCamera` is a pure uniform transform. The complete overview fits the 4:3 logical room in the viewport without crop (scale = min(viewport / room)), and its surrounding stage remains continuous. The decoration camera initializes to 1.0× (complete fit) in both orientations after the owner’s physical-device framing feedback, and preserves its relative zoom and clamped center across responsive resize. Overview temporarily uses its centered fit; returning to edit restores the prior edit transform. Min/max zoom 1.0/2.5× are tuning values. Smaller axes remain centered, while larger axes clamp at logical boundaries. No HUD/tray position depends on camera state, selected item or mutable placements. Selection and tray toggles never pan or zoom.

Empty-stage drag pans after the existing 8-unit slop; a tap still selects or places, and grip/placed-furniture drags retain CH-03B adaptive touch lift from the actual projected visual bounds, unchanged 48-unit preference, 10-unit clearance, 14-unit snap and 10-unit selection tolerances. A pan that crosses a HUD/tray does not consume that blocked delta. Mouse wheel on exposed stage zooms around its pointer (1.15× per step); wheel over inventory scrolls intake as before. Two exposed contacts track the logical midpoint/focal position through scale and pan until camera bounds intervene. A second contact cancels an active placement; crossing an overlay or a third contact stops pinch and drains remaining fingers, which cannot become a placement. HUD-owned touches do not concurrently initiate a room gesture. Resize, focus/visibility loss, tray/mode transition and DOM touchcancel clear gestures with no commit. Camera state is ephemeral, not stored. The established Room View placement/tap actions are retained; its camera is fixed full-fit and does not pan/zoom. Final compact zoom controls and visual hierarchy belong to CH-13C.

## Compatibility and durability

Schema-v2 and CH-11 completion, rewards, revisions, CAS and recovery remain unchanged. A structurally valid normalized legacy record (including old inclusive 1.0 edges) is decoded without applying new geometry eligibility and without writes. Its normalized x/y resolve against the revised surface identified by the same stable ID. If the revised support/visual/round-trip predicate fails, that record is absent from rendered placements but remains owned and byte-preserved, available from inventory; selecting it explains the old position and provides explicit reposition or return. An unrelated mutation keeps unresolved records intact. A valid new placement replaces only that item's record with a new eligible coordinate and next revision; explicit return removes only its record, not ownership. No automatic snap, discard, schema bump or eager migration. Existing backup recovery still restores the source bytes (legacy v1 upgrade in memory only), and conflicts adopt the winning persisted snapshot.

Each revised legal anchor rectangle contains its previous CH-13B rectangle. Existing normalized coordinates and their world contact points stay fixed. Structurally valid formerly unresolved records that now meet the predicate render at their saved positions. Records still outside the accepted region remain available for repair. Loading either case preserves the current and backup bytes.

## Viewport measurements and limits

The matrix below records the initial full-fit correction using the previous furniture sizes. Furniture tuning retains the same projection and overlay positions.

Optional reproducible diagnostic in the protected tests: from each clean checkout with the pinned toolchain imported, run

```sh
profile=$(mktemp -d)
COZY_HOME_TEST_PROFILE="$profile" XDG_DATA_HOME="$profile" \
  .tools/godot/godot --headless --path . --script res://tests/ch13b_viewport_report.gd
```

Copy the protected diagnostic into the historical baseline for the comparison. It partitions actual Control-layout rectangles at projected legal-anchor/landmark/overlay edges, computes union areas against the authoritative blocking rule and preserves an isolated save. Percentages below are the **open union of anchors / stage**, not the fraction of sprite pixels, nor the reachability of every object from the initial camera. Initial edit and overview both use the centered complete fit; manual zoom may crop the room, which can be panned to its bounds. All six item/surface combinations remain independently reachable via overview and/or bounded camera movement. The more restrictive support geometry and larger art proportions intentionally reduce some instantaneous anchor areas compared to the old permissive square; camera movement and overview provide access rather than silently relaxing placement eligibility.

| CSS viewport | Historical 180×180 open / collapsed / Room View (%) | Original CH-13B 1.5× portrait open / collapsed / overview (%) | Corrected 1.0× open / collapsed / overview (%) | Corrected initial-edit projected room (%) |
| --- | ---: | ---: | ---: | ---: |
| 320×568 | 49.5 / 49.5 / 49.5 | 48.2 / 48.2 / 28.3 | 28.3 / 28.3 / 28.3 | 42.3 |
| 390×844 | 40.6 / 40.6 / 40.6 | 39.6 / 39.6 / 23.2 | 23.2 / 23.2 / 23.2 | 34.7 |
| 844×390 | 38.9 / 38.9 / 40.6 | 38.2 / 38.6 / 41.3 | 38.2 / 38.6 / 41.3 | 61.6 |
| 768×1024 | 61.4 / 65.9 / 65.9 | 51.3 / 60.5 / 37.7 | 37.7 / 37.7 / 37.7 | 56.3 |
| 1366×768 | 43.6 / 46.0 / 49.4 | 42.4 / 45.5 / 50.2 | 42.4 / 45.5 / 50.2 | 75.0 |
| 740×320 | 36.9 / 36.9 / 38.0 | 36.6 / 36.6 / 38.6 | 36.6 / 36.6 / 38.6 | 57.7 |

The original 1.5× portrait fit projected only 54.3% of the window and 84.8% of the shelf (camera clipping, not HUD coverage). The corrected 1.0× portrait initial edit projects 100% of both landmarks without HUD obstruction, and all 150 sampled eligible anchors are open in initial edit at each of the three portrait viewports (320×568, 390×844 and 768×1024). This trades instantaneous projected anchor area for complete framing and reachability; manual zoom recovers magnification on demand. At initial landscape edit the window is fully projected but 75.5% clear of the HUD; the shelf is 100% clear. Both landmarks are fully projected and clear in overview at all six sizes; pan reveals regions that are clipped after manual magnification. The existing tray/header placement, temporary feedback, future art and room-specific preferred HUD positions remain tuning/CH-13C concerns. The 4:3 room is not stretched to fill the viewport. These are idle measurements; during a drag pointer and prospective anchor must also be clear and the preview valid. Actual CSS rendering, responsive matrix, cancellation and physical device input still need their own verification.

## Physical-device feedback correction (PR #71)

The owner reported excessive initial portrait magnification, clipped landmarks and furniture that appeared too large. Compared the exact previous runtime head `e33026a393c78cd8d498a9f105e9992d01374fb9` (1.5×) with 1.0× using the same 240×180 geometry, HUD, assets and schema-v2 saves. Four empty and four furnished CDP captures (320×568 and 390×844, before/after) used the same normalized placements and byte-checked both save slots. At 320×568 the sofa's measured fill width was 232→154 CSS pixels; at 390×844 it was 282→188 CSS pixels. The window glass bounds move away from the clipped left edge (x=0) to x=29 and x=36 respectively; the shelf and edge furniture are fully framed. The relative in-room furniture proportions are unchanged. Manual wheel/pinch/pan, maximum zoom, remembered edit framing and overview remain unchanged. No room, item, placement or storage changes are needed. Initial edit no longer requires an immediate zoom-out; the smaller projected playfield remains a trade-off to assess on the next authorized physical-phone preview.

## Owner-approved furniture proportions

The visual review used the stable hosting artifact with content SHA-256 `63e23f6cb53febde593463a88e4316a7abbbd367889a8d99233b39c56f997e2c` and the [previous CH-13B](https://github.com/Creative-Capivara-Games/cozy-home/commit/bd0f2c49371509acca90f70d6132319ba7ab475f) at the same initial fit as the revised catalog. The approved experimental catalog patch has SHA-256 `486bcf155e41f43f7dff0e1e92d0fec697a467c98ba4fc418726b5784adf5056`. In the 390×844 comparison, the sofa silhouette was 112 CSS px wide on stable, 195 on the previous CH-13B, and 110 in the approved proposal. The playable floor is shallower in portrait under the 4:3 room projection. A representative three-item floor arrangement occupied 16.4%, 44.0%, and 22.8% of its visible floor pixels, respectively. These proportions measure the procedural art and the specific arrangement.

## Delivery and follow-up

Protected tests retain historical geometry coverage with explicit synthetic fixtures and test the new authored resources and camera separately. The matching browser export uses unchanged placeholder colors and actual rendered observations for the expanded geometry. Review both draft PRs independently; validate exact artifacts and record CI links, screenshots and device findings on the PR. Before final asset promotion, reconcile raster/pivot/support data against the versioned CH-06 revisions (including the revised horizontal poster). Evaluate on a real phone the max zoom, touch lift for tall lamps, narrow shelf reachability, visual occlusion and selection margins. No CH-13C redesign or publication is included in this task.
