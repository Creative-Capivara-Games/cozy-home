# Technical architecture (proposed)

## Structure
```
project.godot
export_presets.cfg
firebase.json
.github/workflows/{ci,hosting}.yml
tools/{setup.sh,build.sh}
scenes/{shell,home,activities,minigames,ui}/
scripts/{domain,services,components}/
content/{items,rooms,activities}/
assets/{art,audio,manifest}/
tools/{art,audio}/
tests/
docs/
```
The self-contained Godot project lives at the repository root. CH-00A adds the bootstrap scene in `scenes/shell/`, a headless runner in `tests/`, and the shared scripts in `tools/`. CH-00B adds the browser harness and the static hosting workflow. Remaining gameplay directories are planned.

## Contracts
- ItemDefinition Resource: stable item_id, localized name key, texture, anchor/pivot, size, allowed surface types, memory text key.
- RoomDefinition: background, logical bounds, surface regions, starter item IDs. Surface regions have stable IDs, type and layer.
- ActivityDefinition: activity_id, NPC/dialogue, scene/template, typed configuration, reward item_id. Puzzle config includes piece/target positions; search config includes target regions and required IDs.
- SaveState: schema_version, owned_item_ids, completed_activity_ids, placements {item_id, room_id, surface_id, normalized/local coordinates, order}. Store no scene instances or Resource references.
- Minigame scene: configure(activity), completion/cancel signals; shell handles scene navigation. Progress service validates result, grants reward once and saves state before reward reveal.
- Inventory and placement are separate from visual nodes; authoritative placement validation checks ownership, compatible regions, bounds and stable layer. Decide overlap policy (allow intentional overlap within layer); do not require complex packing.
- Proposed first-slice scope: a fixed, non-removable shelf with a stable support region; five other objects movable. Confirm at creative gate. If a future slice supports movable shelves, use surface-local coordinates and update dependents.
- Local persistence via user:// with schema validation and recoverable defaults; test browser reload on same origin. Browser storage may be cleared; do not promise cloud sync.

## UI / platform
Control-based layout, stretch policy tested on phone; nearest filtering for pixel assets; keep text readable. Common pointer drag handling for touch and mouse; prevent duplicate synthesized input, distinguish drag from scroll, release/cancel safely. Compatibility renderer and early web export smoke test. Avoid unsupported native plugins and thread dependencies in prototype.

## Cloud delivery (accepted requirement)
Codex runs the pinned Godot toolchain from a clean GitHub checkout. GitHub Actions runs headless and Playwright checks once and uploads the validated static output and file checksums. A separate workflow on the default branch publishes that artifact to Firebase Hosting Spark over HTTPS. Google Workload Identity Federation authorizes only that workflow. Main uses the live channel. Each owner-authorized same-repository PR has a short-lived channel. The CI commit, run, channel URL, and checksums identify each release.

The live root and build metadata use `no-store`. Godot's original files are served from a content-addressed release directory with immutable caching. Each page loads its matching JS, WASM, PCK, and worklets. A navigation spanning a release change can get a missing old asset and recover by revisiting the root. Hosting serves the 2D Compatibility Web export with no application server. All Firebase Hosting URLs are public. See [cloud development](CLOUD_DEVELOPMENT.md) for authorization and verification.

## Tests
Logic: repeat reward, invalid placement, owned item restriction, save round-trip, missing/corrupt save, invalid IDs. Integration: both activities → rewards → placement → refresh; resize and touch cancellation. Export: Playwright mobile/desktop browser smoke, screenshots and console checks; actual Android browser and desktop (iOS when available). Record engine version, devices and test results. Reuse the headless runner and Playwright infrastructure. The current export preset selects the bootstrap scene, and current browser/headless assertions target its counter; CH-01 must explicitly transition export coverage and tests to the new shell without losing input/HTTPS/artifact checks. Preview policy excludes PRs changing tools/tests/workflows; agree a reviewed staged transition or owner-approved alternative before expecting a preview. No mandatory new dependencies.

## Scaling check
Add a third encounter using existing template and new Resources/assets only (registration via data/catalogue is allowed); document elapsed time and any core edits. Avoid a universal minigame DSL until real needs emerge.
