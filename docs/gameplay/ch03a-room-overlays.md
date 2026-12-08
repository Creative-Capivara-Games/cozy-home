# CH-03A — Room-first decoration

Refs [#32](https://github.com/Creative-Capivara-Games/cozy-home/issues/32). The approved starting point was `6c468d98d13cf0219056f82b08b22f88d47fd4f6`, verified by [Web CI #73](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47964157316) and [Firebase Hosting #97](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47965235037).

## Edge-to-edge presentation

The first CH-03A implementation fitted a visible square room inside an ambient backdrop. The revised Home projects one continuous placeholder wall, horizon and repeating floorboard pattern to the viewport edges. It uses the same colors, line spacing and scale throughout, with no frame or decorative inset. The 180 × 180 logical room uses a centered, uniform fit with no artificial padding. The window, shelf, furniture and saved anchors use that same transform. Independent overlays float above the scene. Their visibility does not change the transform.

The fixed aspect ratio preserves the existing wall, floor and shelf. Extra wall or floor pixels beyond the fitted 180 × 180 area are scenery. With an item armed, the placement guide outlines the anchors that accommodate its footprint on a compatible surface. A placement attempt in the scenery gives feedback. Removing that visual and interactive mismatch entirely would require a product decision about logical room expansion. One option for owner review is to keep the current surfaces and their coordinate systems intact, add authored adjacent surfaces with new stable IDs, and validate portability between existing and expanded layouts before proposing any schema or coordinate migration. Final pixel-art composition and any pixel-grid policy belong to CH-06.

## Input, feedback and persistence

- The inventory has horizontal scrolling in portrait and vertical scrolling in landscape. The item name arms a placement and the grip starts a drag. Collapsing the tray or entering Room View preserves an armed item and cancels active gestures. Resize, focus loss and touch cancellation also discard active gestures.
- Selection checks the pointer against visible overlays. Placement preview and release use the same checks on the pointer, the projected effective anchor after applying the grab offset, and the item's footprint and compatible surfaces. This protects an anchor under the HUD even when its pointer is clear. Furniture can still overlap intentionally.
- Room View keeps an Edit Room control. Its compact feedback panel shows pending saves until they resolve. Invalid drops and success messages clear after 3.5 seconds. Save failures and recoverable conflicts clear after 5 seconds. Selection prompts stay hidden in this mode.
- Placement still goes through GameSession. Schema-v1 coordinates, item IDs, ownership, layering and compare-and-swap behavior are preserved. A failed write retains the previous placement. Conflicts adopt the winning snapshot or return to the save menu when recovery cannot produce an active session.

## Viewport measurements

Stage coverage is the projected visual viewport. Usable area is the union of anchors that fit at least one movable catalog item on a compatible surface, minus the visible blocking overlay rectangles in each idle state. Shelf anchors overlapping wall anchors count once. Temporary feedback can occlude a small additional area. While repositioning, both the pointer and effective anchor must be clear. Values are rounded CSS px² from the actual Control layout, including Godot's viewport rounding. The editable percentages refer to the Room View column divided by total stage area.

| CSS viewport | Visual stage | Projected logical room | Anchors, tray open | Anchors, tray collapsed | Anchors, Room View | Stage editable in Room View |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 320 × 568 | 181,760 (100%) | 102,400 | 90,027 | 90,027 | 90,027 | 49.5% |
| 390 × 844 | 329,160 (100%) | 152,115 | 133,734 | 133,734 | 133,734 | 40.6% |
| 844 × 390 | 329,160 (100%) | 152,115 | 128,189 | 128,189 | 133,734 | 40.6% |
| 740 × 320 | 236,800 (100%) | 102,462 | 87,314 | 87,314 | 90,081 | 38.0% |
| 768 × 1024 | 786,432 (100%) | 589,824 | 482,727 | 518,554 | 518,554 | 65.9% |
| 1366 × 768 | 1,049,088 (100%) | 590,112 | 457,410 | 482,380 | 518,807 | 49.5% |

The room is continuous visually in every state. At the widest phone ratio, most of the screen remains scenery by anchor area, a limitation of retaining the original coordinates and furniture sizes.

## Validation and delivery

Native interaction tests select, place and reposition all six valid item/surface combinations at all six viewports, for 36 placement and 36 reposition checks. They also check effective-anchor blocking, resize, inventory scrolling in both orientations, Room View feedback, save failures and conflict recovery. Browser scenarios use real mouse, touch and keyboard input to exercise the overlay states, compare rendered landmarks, reject a covered offset anchor, and verify cancellation before releasing an active drag.

The local Web export rendered the scene continuously in all 18 viewport/state combinations. The checks confirmed wall and floor coverage, a continuous horizon, unchanged furniture and shelf bounds, and matching pixels across former room seams in Room View. Six captures from that export show portrait and landscape with the tray expanded, collapsed and in Room View.

The combined checkout passed 274 Godot headless assertions, single-threaded Web export, artifact preparation and verification, and 4 artifact checks. The final Chromium 151.0.7922.34 run passed 25 Playwright scenarios. The touch-only case was skipped on desktop as expected. The suite used one worker and retained the 60-second scenario limit. Its longest case took 13.8 seconds.

The [protected-tests PR #39](https://github.com/Creative-Capivara-Games/cozy-home/pull/39) targets main and remains valid on the original runtime. The [runtime PR #40](https://github.com/Creative-Capivara-Games/cozy-home/pull/40) targets the tests branch so its diff contains runtime and documentation only. Web CI listens for PRs targeting main, so the combined suite runs locally while these PRs are stacked. Retarget after owner-approved tests integration and verify the runtime's own CI. Public preview authorization, physical-device review and explicit merge approval remain pending.
