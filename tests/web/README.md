# Web gameplay test fixtures

The headless assertions cover placement, navigation during a suspended save, conflict recovery and target region validation. The Web mechanics scenarios exercise the actual canvas, mouse and touch gestures, rotation and IndexedDB. They skip in the protected-tests PR until the matching runtime is present.

## Placeholder dependencies for CH-06

`gameplay-mechanics.spec.mjs` uses exact RGB samples to locate canvas geometry. It does not compare whole-screen screenshots. Keep these probes in sync with the visible art when replacing the placeholders. Screenshots use CSS-pixel coordinates and are decoded and scanned in the Node test worker with the PNG decoder bundled by the pinned Playwright version. Room and sofa bounds come from the same screenshot. Each requested color must still match more than 20 exact pixels before the five-second polling deadline. When upgrading Playwright, verify the bundled decoder import and rerun the canvas mechanics scenarios.

| Probe | RGB | What the test locates |
| --- | --- | --- |
| `roomFrame` | `#6e4a3d` | Visible room bounds |
| `sofa` | `#b66664` | Sofa in inventory and in the room after reload |
| `lamp` | `#e6b866` | A later inventory item after a touch scroll |
| `puzzleSolution` | `#70515e` | Puzzle solution grid |
| `puzzleTray` | `#765246` | Puzzle tray grid |
| `searchFrame` | `#69483c` | Search image bounds |

The puzzle gesture fixture expects a six-piece 3 × 2 grid. The search gesture fixture expects the three normalized scene regions from Dona Nataliana's placeholder activity. When CH-06 changes the palette, layout or image regions, update the protected fixture to locate the new artwork and update any affected gesture coordinates. Verify the three gameplay scenarios in desktop and mobile Chromium. Keep the checks for rejected moves, cancellation, persisted placements and claimed rewards.

## Rotation diagnostics

The Web smoke test records startup, Home navigation, portrait Neighborhood, return-control lookup after rotation and return-to-Home durations in its browser evidence. OCR invokes Tesseract with one OpenMP thread per invocation. The portrait attachment comes from the same capture that matched the expected labels. The matcher keeps its text and pointer checks, and the test configuration retains one Playwright worker and the 60-second deadline.
