# Web gameplay test fixtures

The headless assertions cover placement, navigation during a suspended save, conflict recovery and target region validation. The Web mechanics scenarios exercise the actual canvas, mouse and touch gestures, rotation and IndexedDB. They skip in the protected-tests PR until the matching runtime is present.

## Placeholder dependencies for CH-06

`gameplay-mechanics.spec.mjs` uses exact RGB samples to locate canvas geometry. It does not compare whole-screen screenshots. Keep these probes in sync with the visible art when replacing the placeholders. Screenshots use CSS-pixel coordinates and are decoded and scanned in the Node test worker with the PNG decoder bundled by the pinned Playwright version. Room and sofa bounds come from the same screenshot. Each required color must match more than 20 exact pixels. The five-second visual convergence budget governs additional observations, while an in-flight observation is governed by the scenario deadline. When upgrading Playwright, verify the bundled decoder import and rerun the canvas mechanics scenarios.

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

[Web CI #62](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47922168985) demonstrated a race after New Game: completion of the click did not imply that a save had committed or that the room had rendered. [Web CI #109](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48675833090/attempts/1), [#118](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48916626441) and [#119](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48916684608) exposed a different repeatable mechanism: the conventional page screenshot fallback in the storage test aborted after five seconds even though Home had opened. The #118/#119 failing clipped captures took 5.24/5.29 seconds including protocol overhead. The same fallback was used by the hosted smoke tests.

### Capture policy

All Web specs import the shared test fixture from `canvas-frames.mjs`. The capture audit covered both direct and indirect calls:

| Entry point | Canonical observation |
| --- | --- |
| CH-02 storage | `visual.labels` with persisted-state readiness and post-render save assertions |
| Mechanics | `visual.bounds` for exact pixels and `visual.labels` for actual text and pointer interaction; CDP touch uses the same session |
| Fullscreen and viewport matrices | The same fixture, using actual canvas bounds for fullscreen and CSS clips for the matrix |
| Local and hosted Web export smoke | `visual.labels`, including bootstrap and older English/Portuguese shell branches |
| Explicit checkpoints and failures | Reuse the successful frame when possible; explicit captures use `visual.capture`; retained traces and canonical failure frames |

There is one lossless, on-demand PNG path through `Page.captureScreenshot`. A single page-bound DevTools session is reused across navigation, reload, resize, fullscreen and input, then detached in fixture teardown. Read the browser's actual CSS layout metrics for a full frame and translate viewport-relative clips into document coordinates. Validate PNG dimensions before using CSS input coordinates. Do not infer canvas geometry from device-pixel backing sizes or the configured viewport during fullscreen. Color checks, OCR crops and attachments can share a full frame, and the same PNG is reused for all OCR fallback passes.

Functional readiness and paint readiness are separate. Wait for the real Godot loading overlay to disappear and, where relevant, the committed IndexedDB state or browser fullscreen/canvas geometry. Advancing animation frames is only a preparation step; the expected rendered text, exact colors, presence/absence, bounds and cursor still establish readiness. A mismatch starts another observation only inside the existing convergence budget (five seconds for pixel checks, twenty for OCR, including loader readiness), with Playwright's existing mismatch-poll pacing. Complete an in-flight observation under the unchanged 60-second scenario deadline; do not abort a valid CDP response at five seconds or silently switch capture APIs. A transport error still fails the scenario. No gameplay waits are based on arbitrary sleep or retry.

The controlled capture regression delays one real response by 5.25 seconds in the synthetic CSS-coordinate/reload contract and one in the real CH-02 Home transition. These are deterministic test-only transport delays, never readiness mechanisms. The config-load capture guard rejects conventional screenshots, new capture/session call sites outside the fixture, direct calls to the OCR matcher and specs bypassing the shared fixture. Automatic Playwright screenshots and screencasts are disabled; action traces remain retained on failure, the last available canonical frame is attached, and a fresh failure frame is collected when no capture is already in flight. Teardown first marks the observation session closed, so a timed-out test cannot start a new capture while evidence is collected. If the page is gone or a capture is pending, the previous frame/trace and timing data remain the evidence.

The fixture records capture count, total/longest capture latency, OCR passes/time, exact pixel scans and named stages; Playwright supplies per-scenario duration. Keep explicit full-frame evidence from the same successful observation by using `fullFrame` with a crop or reusing the matched image. Repeated input, changed geometry and navigation require a fresh observation. The empty inventory and contextual reward label checkpoints reuse the same frame, and the hosted smoke reuses its matched final frames. The long placement-assistance scenario isolates direct placement from the snap/reject transaction with the exact expected post-snap fixture, retaining preview, revision and position assertions. Settings and Home cover the four phone sizes and two larger tablet/desktop sizes in independent scenarios. The compact group finishes with the original rendered-coordinate navigation, while the large group checks all the corresponding labels/geometry, save and errors with a fresh context. Other matrices retain all six sizes in a scenario: the measured durations were below 42 seconds, and partitioning every matrix added avoidable setup cost to the mobile job. The reset-dialog matrix uses its starting portrait observation as the corresponding size; a separate dialog/activities scenario retains the safe-area and browser-chrome transitions. This maintains 54 viewport observations and isolates the measured high-risk stages without an unnecessarily expensive build of every test context. [Web CI #126](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48921810018) demonstrated a distinct cumulative deadline: Settings completed all six sizes, including approximately 33 seconds in the two large sizes, but ran out of scenario time during the final Home observation. Its trace also showed why the fixture must close before collecting failure evidence.

Keep one worker, the sequential CI jobs, the existing scenario and job deadlines, transport assertions, the pinned toolchain and trusted Firebase workflow. Runner and software WebGL latency still vary. An unresponsive compositor or a real visual mismatch must fail; traces, screenshots and timing reports explain the result. The controlled delay proves the removed five-second capture failure mechanism, not an unlimited rendering budget. Changed art must update the explicit placeholder probes through a protected test change.

## Independent artifact probes

Web CI #134 failed before gameplay: its first `GET /build-info.json` returned no HTTP response (`socket hang up`, Node `Socket.socketOnEnd`, 2.2 ms in the trace). Subsequent tests passed, and the slow-capture checks passed. Playwright shares a keep-alive HTTP agent across request contexts. A controlled separate-process HTTP fixture with an abbreviated idle lifetime and advertised persistent connection reproduced this race locally (1/300 trial pairs with pooled requests; 0/300 with explicit connection close). The trace establishes the transport failure but does not prove the precise runner socket lifecycle. All seven independent Node-side artifact probes now use `getArtifactResource`, which sends `Connection: close` and does not retry. Chromium navigations and asset requests, gzip/cache headers, transfer metrics, HTTPS identity and 404 assertions are unchanged. A local HTTP contract observes two distinct sockets and both successful responses across idle connection cleanup. It is not a hosted-only check.
