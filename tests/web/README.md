# Web gameplay test fixtures

## Vila do Ipê v0.3 · integrated Mel

The integrated game opens Mel through the shell. The previous Phase 3D sandbox also contains diorama assets. Distinguish it by the integration-specific `scenes/mel/menu_vignette.gd` marker, checked against the exported pack directory. Verify the packed Mel scene, absence of the frontal scene, portraits, finishes, quarter turns and activity art. Hosted smoke tests select the controls from the served pack. The earlier room retains its own scenarios on the pre-cutover checkout.

Run the protected changes independently and on the matching runtime. After importing and building with the pinned tools, prepare the versioned hosting artifact once. Use one worker, the existing 60-second scenario deadline and the same artifact for desktop and mobile.

- `ch02-storage.mjs` defines the v6 starting snapshot independently of Godot. Read the Mel profile in `cozy-home-mel`. Exercise both current and backup slots, future versions, blocked access and recovery. Verify the previous database remains byte-exact across a fresh game.
- `mel-decoration.spec.mjs` checks both walls, flooring, upholstery, a covered rug, paging, an empty tray, collision rejection, grip offsets, cancellation, occupied supports, a small earned souvenir, conflicting writes and reload. Read actual frames via the shared fixture. Compare saved millimetres and the visible changed regions independently. A selected piece can still have an outline after an invalid release. Close its selection before comparing with the original image.
- `mel-home.spec.mjs` exercises the complete paint, turn, store and undo sequence in one visit. `gameplay-mechanics.spec.mjs` keeps the shared puzzle, search and dialogue paths including replay. `narrative-progression.spec.mjs` checks story unlocks and a room preserved through dialogue completion.
- `mel-camera.mjs` locates two painted silhouettes in the room. Verify fitting, zoom buttons, wheel, pan limits, cancellation on second contact, display reset and the overview. Mel pages cards using an arrow. Pinch and swipe expectations from the old camera and scrolling drawer remain specific to those controls.
- `viewport.spec.mjs` keeps all six sizes, the rotation prompt, fullscreen interruption during a real drag, denied fullscreen and safe insets. Scale widget clips from the current canvas. Verify all three dark strokes on the settings button as separate bands so antialiasing on a narrow phone cannot hide a visible control.

The sections below document the historical controls and the shared capture and transport contracts.

## Vila do Ipê v0.2 is portrait only

On touch devices, a landscape screen must display the rotation prompt, cover the canvas and block input. The viewport matrix checks the blocked state before returning to portrait to read and activate controls. Rotating mid-gesture must cancel the interaction. A wide desktop window keeps a centered portrait canvas. The exported game and the HTTPS smoke tests select this behavior from the verified pack.

Keep all six viewport sizes. They exercise resizing and recovery. No landscape screenshot of gameplay is an acceptance target for v0.2. The historical layout branches below still run against earlier releases. Standalone Godot layout tests also pass wide rectangles directly to components to catch clipping independently of the browser. Those fixtures do not enable landscape play.

The headless assertions cover placement, navigation during a suspended save, conflict recovery and target region validation. The Web mechanics scenarios exercise the actual canvas, mouse and touch gestures, rotation and IndexedDB. They skip in the protected-tests PR until the matching runtime is present.

Each worker keeps at most 256 Tesseract word maps, keyed by language, segmentation mode and the SHA-256 digest of the complete OCR input. A repeated crop can reuse the same words. Every observation still checks the newly captured pixels or a crop of the same confirmed frame, matches all requested labels again and verifies the actual interaction. Timings count Tesseract invocations.

## Illustrated Home controls

The approved dock is identified by the exact Godot directory entry `assets/ui/home/decorate.svg.import`. Local checks require the pack and source to agree. Hosted checks follow the served pack, including previews and older deployments. The previous header, inventory and bootstrap paths remain testable from the protected branch.

* Read Vila, Decorar and Ver sala inside the bottom bar. Check the slider icon at the top right, then open Settings to verify its effect. All crops follow the portrait playfield and safe insets.
* Open the tray explicitly before using inventory, colors or zoom. At five visible items, the scroll test uses both earned rewards to exercise overflow, swipes a tile, rotates and verifies the original order and unchanged save.
* The tray also displays placed items. Check the stored plus badge, the projection of each thumbnail, the item in the room and the corresponding save. A room landmark must never resolve to a thumbnail.
* Preserve both covered-anchor rejection under the zoom controls and placement at that same point in overview. Use Pronto to close the tray while retaining zoom for the lower-floor test.

## Home surface grid and v5 saves

The grid scenarios check for `scripts/domain/surface_grid.gd` in the checkout and in the actual Web pack. A pack containing the grid also needs `scenes/home/grid_backdrop.gd`. When testing a protected-only branch, the normalized placement and camera assertions remain active.

The placement canvas fits 240 × 254. The legacy surface still maps normalized floor coordinates from y=127 to 180. Compare the anchors on screen using the front contact row and the room camera transform. The expanded grid reaches y=247.4. Reserve the drawer height before fitting the camera, including when the drawer is closed. An action in the tray must never satisfy a rendered assertion about a room object.

On the first valid grid move the save adopts schema 5. Check the previous slot unchanged, the incremented revision and the moved ID in `grid`. Each record has `surface_id`, `column` and `row` in 10 cm units. Floor and wall indices must be even. Unmoved normalized records retain their coordinates. Check the rendered position after reload, cancellation and orientation changes, both foreground corners, shelf and cabinet transfers, and a child's position after moving its support. The native suite also tests conflicting revisions and undo across the first migration.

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

The puzzle gesture fixture expects a six-piece 3 × 2 grid. The search gesture fixture expects the three normalized scene regions from Dona Natalina's placeholder activity (legacy internal activity ID unchanged). When CH-06 changes the palette, layout or image regions, update the protected fixture to locate the new artwork and update any affected gesture coordinates. Verify the three gameplay scenarios in desktop and mobile Chromium. Keep the checks for rejected moves, cancellation, persisted placements and claimed rewards.

The POC polish keeps the room, seam and furniture probes. Outside the fitted room, the backdrop probe selects the exact approved Azulejo palette when the checkout and exported pack contain the authored tile resource. The camera probe distinguishes the warm window ink from the new footer and HUD colors. The unchanged baseline still requires the earlier solid gutter sample. If the Portuguese canvas OCR misses light labels on a petrol-blue action, read its text again from the same rendered frame using the high-contrast button interior. Keep the pointer check and the same observation budget.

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

## CH-10 dialogue and name transition

This protected fixture precedes the runtime. The local checkout marker is `scenes/ui/dialogue_presenter.tscn`; headless tests dynamically load the presenter and typed line/sequence Resources only when that scene exists. The pre-CH-10 activity path still exercises its original introduction, Play action, cancellation, retry, conflict, completion and replay. In CH-10, every registered activity introduction advances its ordered setup lines, verifies the existing Play action, and executes the same gameplay assertions. Activities with omitted optional dialogues still exercise the original path; a configured invalid sequence must fail instead of becoming a silent fallback. No saved IDs or schema fields change.

The sole additional runtime marker selects one exact name expectation, not an either-name OCR tolerance. The local fixtures verify the exported resource path matches the checkout; hosted smoke reads the actual already-verified standalone PCK directory and checks for the presenter scene or its remap, since trusted main may verify a different source revision. The Neighborhood must show `Dona Nataliana` for a pre-CH-10 artifact or `Dona Natalina` for a CH-10 artifact. Headless tests also verify all four exact affected localized strings. The original encounter and reward IDs, localization keys, artifact checks and transport assertions are unchanged.

Headless standalone coverage dynamically assembles two speakers and a long pt-BR line, a test-only optional portrait, and no activity or save owner. It verifies invalid data, ordered explicit advances, portrait clearing, scrolling with the final control inside portrait/short landscape bounds, stale-release cancellation, one final signal, and idempotent cancellation/reopen. Integrated headless cases verify setup Back/reopening/reload, failure and retry, durable reward before the resolution, optional closure Back/Finish and read-only acknowledged replay, alongside the existing conflict paths.

Web mechanics retain completion, save and gesture evidence, then confirm rendered reward/closing dialogue. The new dialogue scenario uses a real CDP touchCancel (mobile), held input across viewport change, matched first-line frames before/after release, explicit advance, Back and reopening; both save slots remain unchanged. The replay fixture loads a saved search completion, replays the real search and renders the existing-reward message and closing line without a revision or slot change. The six-viewport matrices still inspect the Play action and gameplay Back at all six sizes. No gameplay sleep, retry, new capture path, worker or deadline was introduced. Standalone long-copy/portrait tests are headless fixtures; physical-phone readability still awaits owner validation.

### CH-11 narrative and schema-v2 contract

The protected-test PR is reviewed and validated before the narrative runtime.
`narrative-fixture.mjs` checks a structural runtime marker (the episode
resource), and reads its exact path from the verified PCK directory. Schema
assertions select the corresponding exact version, not either schema. Legacy
v1 fixtures are retained; read-only navigation/replay/recovery checks preserve
both slots and the original version. Only a successful mutation writes v2 with
`completed_dialogue_episode_ids` (an empty array before dialogue completions).

`narrative-progression.spec.mjs` adds rendered mouse and touch checks for:

- v1 Continue without migration, two available continuations, an explicit
  dialogue acknowledgement, exact v2 revision/ownership/placement bytes and
  previous primary backup;
- v2 reload and read-only dialogue replay with both slots unchanged;
- the cross-character prerequisite remaining locked after one root, actual
  disabled-button input, responsive rotation, and cancellation in dialogue.

The storage suite also checks future or incompatible backup slots block both
Continue and New Game, preserving the raw current and backup strings. Existing
activity, placement, cancellation, storage and rotation assertions remain in
place. In the CH-11 compact hub, OCR may miss text in bordered cards; the
viewport test retains the original stage clip and all six viewports, using a
same-frame interior inset for missing text. Result and Back button observations
use the appropriate stage region while retaining rendered labels and actual
input. No delays, increased timeouts, additional workers or retries.

The CH-11 headless suite uses the same runtime marker and checks the authored
narrative graph, migration and backup pairs, invalid dialogue IDs, both root
orders, rewardless dialogue progression, failed and conflicting writes, and
read-only replay after an external reset. Controlled press/release fixtures
exercise the same cancellation guards as the runtime. New CH-11-only cases
skip on the earlier protected-test-only baseline; all existing baseline checks
still execute. Full validation of the matching runtime is required separately.

CI #175 (CH-11) failed only on the final rotated search return OCR: the recorded 740×320 frame shows "Casa" and the focused "A criatura do lago" button fully visible; whole-stage OCR missed the title. The actual runner frame reads the complete title with a root-card crop (Tesseract PSM 6). The CH-11-only return observation now checks Casa and the selected root in bounded regions of the same confirmed frame. Both labels, six viewport observations, actual Back action and unchanged-save assertions remain mandatory; the pre-CH-11 path retains its original scan.


## CH-13B room geometry and camera validation

The protected CH-13B tests are staged independently of the feature runtime. The
exact `scripts/domain/room_camera.gd` marker selects the authored room
contract; the PCK directory marker must match the checked-out runtime. Until
that runtime lands, all existing CH-11 browser tests and their original CH-03
room expectations execute on the protected-only baseline. New CH-13B-only
scenarios explicitly skip on the earlier baseline and in hosted smoke tests.

The historical native CH-03/03A/03B numerical fixtures retain their original
180×180 room, item extents, surfaces and overview scale in a synthetic catalog
when run with CH-13B, executing the same new production resolver, Home and
session methods. This keeps prior precise snapping, touch-lift, tolerance,
overlay, cancellation, return, CAS and restored-layer assertions meaningful.
The only intentional contract adjustment is the formerly writable normalized
end edge (e.g. floor `y = 1`): it remains decodable, but CH-13B new writes
must reject it just as direct/snap interactions already did. CH-13B checks
the near-edge successful replacement and the exclusive-edge rejection.

The dedicated native CH-13B suite uses the actual authored 240×180 catalog:
it checks exact item bounds and pivots at 2× density, contact support and
selection geometry, all six compatible pairs and their direct/snap/normalized
write agreement, v1 and v2 incompatible legacy records (byte-exact loads,
read-only and explicit backup recovery, unrelated mutations, explicit
reposition/return), CAS, camera bounds and touch/mouse interactions at all
six existing viewports. It reports sampled accessible anchors and landmarks in
edit and overview modes; these are provisional tuning measurements, not a
claim of final visual acceptance.

The rendered mechanics scenarios use the explicit revised geometry only on
the CH-13B artifact, preserving the earlier normalized placement, adaptive
touch-clearance, visual cue, cancellation, overlay and storage assertions.
The expected affine camera transform is computed independently from the
provisional authored values and actual viewport geometry. `room-camera.spec.mjs`
adds real pan, desktop wheel/touch pinch, viewport-transition cancellation,
overview/remembered edit position, stationary HUD, screenshot evidence and
legacy inventory return with exact IndexedDB bytes. Camera evidence uses the
existing canonical CDP canvas fixture; no sleeps, fallback screenshots,
additional workers or altered scenario/job deadlines. Physical-device review
and final artwork/geometry tuning remain owner gates.

The local first matched run reproduced five observation/input-fixture failures in
three new camera cases, not in the retained decoration scenarios. The actual
frames show the overview Edit button and legacy Return button fully visible;
OCR of the whole floor or both the return label and its warning missed the
complete label. Bounded button-interior crops read the original full labels;
reuse the confirmed overview frame, then activate the real control. The large
wheel delta also correctly reached bounded zoom but clipped the window chosen
as measurement landmark; focus a modest wheel gesture on that visible landmark
and retain the same magnification and rotated-frame assertions. Pinch/rotation
already passed unchanged. The local browser uses the pinned Chrome executable;
compare results against the official runner rather than altering OCR contracts.

`tests/ch13b_viewport_report.gd` is an optional native diagnostic for the six
viewports and three overlay states. Run it on the verified baseline and matched
runtime with a disposable `COZY_HOME_TEST_PROFILE` / `XDG_DATA_HOME`; it
reports actual anchor-area and landmark occlusion without mutating its save.

### CH-13B portrait physical-device follow-up

The initial decoration camera now fits the complete 240×180 room at 1.0×
in both orientations, rather than defaulting to 1.5× portrait. The native
matrix checks the exact complete-fit rectangle, no pan at minimum zoom,
unchanged save, and all sampled portrait landmarks and anchors accessible
in edit. The browser camera observation verifies the two complete landmarks
before any input and explicitly zooms with the real wheel or two contacts
before panning; it still confirms stationary HUD, the overview fit, restored
edit transform, save bytes and gesture cancellation. Placement fixtures
project independent authored bounds at the new default fit, with both edges
of the snapped sofa checked. The original geometry and all existing coverage
remain in force, including the protected-only historical baseline.

At 1.0×, the first mobile snap fixture exposed a fractional CSS-pixel
anchor-offset error (normalized Y difference 0.00535 versus the unchanged
0.005 precision requirement). Compute grab offsets from the unrounded
independent projection of the saved normalized coordinates, not the rounded
click target. The existing precision checks, visual preview, and rejection
assertions remain unchanged; both affected desktop and mobile placement
cases passed the focused follow-up.

### CH-13B owner-approved furniture proportions

The protected-only baseline retains the historical 180×180 fixtures. The
matched CH-13B candidate asserts the exact approved visual, pivot, support,
selection and compatible surface types. The independent browser literals
use the approved sofa edge at x=34 and the 22×54 lamp, preserving the
outside-edge snap, distant rejection, preview/commit agreement, lower-floor
reach and top-grab clearance. The figurine tap stays three logical units
outside its direct hit rectangle. The CH-13B outline check projects the
expected figurine center, top and height at the current viewport. The
historical outline checks, explicit inventory return and reload stay active.

### CH-13C Home presentation

The protected-only candidate keeps running CH-13B. The matched candidate
also verifies a 568×320 landscape canvas with an open left tray, visible
landmarks, no camera shift on toggle, Web zoom-button input and byte-identical
save slots. Existing tests assert the rendered left tray or historical right
tray according to the matching runtime and retain cancellation, scrolling,
effective-anchor blocking, compact empty state, tolerant selection and
exactly-once return coverage.
The fullscreen scenarios explicitly open the tray before a browser display
transition, then verify the same rendered and persisted outcomes.
