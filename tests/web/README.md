# Web gameplay test fixtures

The headless assertions cover placement, navigation during a suspended save, conflict recovery and target region validation. The Web mechanics scenarios exercise the actual canvas, mouse and touch gestures, rotation and IndexedDB. They skip in the protected-tests PR until the matching runtime is present.

## Placeholder dependencies for CH-06

`gameplay-mechanics.spec.mjs` uses exact RGB samples to locate canvas geometry. It does not compare whole-screen screenshots. Keep these probes in sync with the visible art when replacing the placeholders. Screenshots use CSS-pixel coordinates and are decoded and scanned in the Node test worker with the PNG decoder bundled by the pinned Playwright version. Room and sofa bounds come from the same screenshot. Each required color must still match more than 20 exact pixels before the five-second polling deadline. When upgrading Playwright, verify the bundled decoder import and rerun the canvas mechanics scenarios.

| Probe | RGB | What the test locates |
| --- | --- | --- |
| `roomFrame` | `#6e4a3d` | Visible room bounds |
| `sofa` | `#b66664` | Sofa in inventory and in the room after reload |
| `lamp` | `#e6b866` | A later inventory item after a touch scroll |
| `puzzleSolution` | `#70515e` | Puzzle solution grid |
| `puzzleTray` | `#765246` | Puzzle tray grid |
| `puzzleSelection` | `#75432e` | Outline of the selected or dragged puzzle piece |
| `searchFrame` | `#69483c` | Search image bounds |

The puzzle gesture fixture expects a six-piece 3 × 2 grid. The search gesture fixture expects the three normalized scene regions from Dona Nataliana's placeholder activity. When CH-06 changes the palette, layout or image regions, update the protected fixture to locate the new artwork and update any affected gesture coordinates. Verify the three gameplay scenarios in desktop and mobile Chromium. Keep the checks for rejected moves, cancellation, persisted placements and claimed rewards.

## Rotation diagnostics

The mobile puzzle test sees the active piece over the solution before rotating. While the finger is still down, one matched landscape frame verifies the side-by-side grid and tray and the absence of the drag outline. The test reuses that frame for the next gestures and the screenshot attachment. After releasing, it places the other five pieces and checks the visible `5 de 6` progress and unchanged save before placing the canceled piece on purpose.

The Web smoke test records startup, Home navigation, portrait Neighborhood, return-control lookup after rotation and return-to-Home durations in its browser evidence. OCR invokes Tesseract with one OpenMP thread per invocation. The portrait attachment comes from the same capture that matched the expected labels. The matcher keeps its text and pointer checks, and the test configuration retains one Playwright worker and the 60-second deadline.

## Synchronization and captures

[Web CI #62](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47922168985) demonstrated a race after New Game. A completed click did not imply that the new save had committed or that the room was painted. The desktop trace requested its first capture immediately after the click and captured the menu in 1.89 s. The second capture took 2.64 s. The combined poll crossed its five-second deadline, although the failure frame contained 2,976 exact room-frame pixels and 816 sofa pixels. The mobile placement scenario ran in 52.1 s, leaving 7.9 s in its 60-second budget. See [the original report and trace](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47922168985/artifacts/16106896731).

The shared mechanics fixture waits for the starter save to commit before probing the new room. After an action or resize it lets the browser advance two animation frames, then requires the expected colors in the captured frame. Animation frames are a readiness boundary; the exact-pixel check still confirms what actually rendered. During engine startup the OCR poll waits for the generated Godot loading overlay to be removed before requesting a screenshot. That wait stays inside the existing OCR deadline.

The fixture requests one lossless, speed-optimized PNG from Chromium on demand and checks its CSS dimensions before using coordinates. It uses one DevTools session for captures and touch events, locates related objects in the same frame, and attaches already matched puzzle/search frames. The OCR fallback crops the PNG already in memory. A rejected drop can reflow the Home layout, so the fixture takes a new measurement after it. A canceled drag only clears its preview, so it reuses those bounds. The numbered test steps and the attached `canvas-frame-timings` JSON separate input, persistence and visual work, including capture count, capture time, pixel scan time and exact pixel matches.

A fixed delay or a larger poll timeout would leave the redundant captures in place. A continuous screencast would add encoding work while waiting for a single frame. The on-demand capture preserves exact PNG colors and the existing five-second probe, the 60-second scenario limit, and one Playwright worker. The browser fixture and decoder run only in tests.
