# Technical architecture (proposed)

## Structure
```
project.godot
export_presets.cfg
Dockerfile
railway.toml
.github/workflows/ci.yml
tools/{setup.sh,build.sh}
scenes/{shell,home,activities,minigames,ui}/
scripts/{domain,services,components}/
content/{items,rooms,activities}/
assets/{art,audio,manifest}/
tools/{art,audio}/
tests/
docs/
```
The self-contained Godot project lives at the repository root. CH-00A adds the bootstrap scene in `scenes/shell/`, a headless runner in `tests/`, and the shared scripts in `tools/`. The rest of the structure is planned.

## Contracts
- ItemDefinition Resource: stable item_id, localized name key, texture, anchor/pivot, size, allowed surface types, memory text key.
- RoomDefinition: background, logical bounds, surface regions, starter item IDs. Surface regions have stable IDs, type and layer.
- ActivityDefinition: activity_id, NPC/dialogue, scene/template, typed configuration, reward item_id. Puzzle config includes piece/target positions; search config includes target regions and required IDs.
- SaveState: schema_version, owned_item_ids, completed_activity_ids, placements {item_id, room_id, surface_id, normalized/local coordinates, order}. Store no scene instances or Resource references.
- Minigame scene: configure(activity), completion/cancel signals; shell handles scene navigation. Progress service validates result, grants reward once and saves state before reward reveal.
- Inventory and placement are separate from visual nodes; authoritative placement validation checks ownership, compatible regions, bounds and stable layer. Decide overlap policy (allow intentional overlap within layer); do not require complex packing.
- If shelf is movable with placed objects, use surface-local coordinates and update dependents; if not needed for POC, fix shelf region explicitly.
- Local persistence via user:// with schema validation and recoverable defaults; test browser reload on same origin. Browser storage may be cleared; do not promise cloud sync.

## UI / platform
Control-based layout, stretch policy tested on phone; nearest filtering for pixel assets; keep text readable. Common pointer drag handling for touch and mouse; prevent duplicate synthesized input, distinguish drag from scroll, release/cancel safely. Compatibility renderer and early web export smoke test. Avoid unsupported native plugins and thread dependencies in prototype.

## Cloud delivery (accepted requirement)
Codex Cloud executes pinned headless Godot setup/import/tests/export from clean GitHub checkouts. GitHub Actions validates and runs Playwright; Railway serves static Web export over HTTPS from a multi-stage Docker build, with stable main and isolated PR previews (or CI-gated fallback). Require commit identity, protected preview access, secrets management and cleanup. Initial export is single-threaded; no local editor or PC dependency. See [cloud development](CLOUD_DEVELOPMENT.md) for Phase 0 gates and owner steps.

## Tests
Logic: repeat reward, invalid placement, owned item restriction, save round-trip, missing/corrupt save, invalid IDs. Integration: both activities → rewards → placement → refresh; resize and touch cancellation. Export: Playwright mobile/desktop browser smoke, screenshots and console checks; actual Android browser and desktop (iOS when available). Record engine version, devices and test results. Use a minimal headless test runner or existing compatible test framework; no mandatory new dependencies.

## Scaling check
Add a third encounter using existing template and new Resources/assets only (registration via data/catalogue is allowed); document elapsed time and any core edits. Avoid a universal minigame DSL until real needs emerge.
