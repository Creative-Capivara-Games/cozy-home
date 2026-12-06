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
The self-contained Godot project lives at the repository root. CH-00A adds the bootstrap scene in `scenes/shell/`, a headless runner in `tests/`, and the shared scripts in `tools/`. CH-00B adds the browser harness and the static hosting workflow. CH-01 starts at `scenes/shell/game_shell.tscn`, with separate menu, Home, Neighborhood and Settings scenes. CH-02 injects `content/first_slice.tres` into the shell. The catalog declares the room and its surfaces, four starter items, two keepsakes, and two activities with typed puzzle and search configurations. Dimensions and coordinates are provisional. The shared theme is under `scenes/ui/` and the source-language catalog is under `content/ui/`.

## Contracts
- ItemDefinition Resource: stable item_id, localized name key, texture, anchor/pivot, size, allowed surface types, memory text key.
- RoomDefinition: background, logical bounds, surface regions, starter item IDs. Surface regions have stable IDs, type and layer.
- `ActivityDefinition` links stable activity, NPC and reward IDs to a typed `config` and an optional `minigame_scene: PackedScene`. The scene root extends `Minigame` and accepts that config in `configure(activity)`. An empty scene means the activity remains a preview. The activity launcher reads the scene from the definition and uses a shared template for any activity with compatible config.
- SaveState schema v1 stores a revision, owned item IDs, completed activity IDs, and placements. A placement contains `item_id`, `room_id`, `surface_id`, normalized surface-local `x` and `y`, and nonnegative integer `order`. The codec checks references, ownership, surface compatibility, and the relationship between unique reward ownership and completion. CH-03 will use these fields when it adds placement.
- Minigames use `Minigame.configure(activity)` and emit either `completed(activity_id)` or `cancelled(activity_id)` once per instance. CH-04 assigns its puzzle template to `davi_show_poster` and accepts `PuzzleConfig`. CH-05 assigns its search template to `nataliana_lake_creature` and accepts `SearchConfig`. A template rejects incompatible data at configuration time, before play begins. Each minigame owns its mechanics and emits completion after validating its objective. The caller awaits `GameSession.complete_activity(activity_id)` and reveals the reward when the operation returns `OK`. Cancellation leaves the save alone.
- Inventory and placement are separate from visual nodes; authoritative placement validation checks ownership, compatible regions, bounds and stable layer. Decide overlap policy (allow intentional overlap within layer); do not require complex packing.
- Proposed first-slice scope: a fixed, non-removable shelf with a stable support region; five other objects movable. Confirm at creative gate. If a future slice supports movable shelves, use surface-local coordinates and update dependents.
- `SaveRepository` persists validated snapshots. Native saves use `user://` with a previous valid snapshot and a temporary file renamed into place. Web saves use the same envelope in IndexedDB on the current origin. One read-write transaction compares the original slots and commits both updates before reporting success. A conflicting commit returns `ERR_BUSY`. Before returning, `GameSession` rereads storage without a write or replay. An active session adopts the latest valid snapshot, and the caller should redraw from `snapshot()` before a new player action. If no readable snapshot remains, the active state is cleared and the caller can return to the menu. A repeated completion against the updated state returns `ERR_ALREADY_EXISTS`. Another request arriving while this session is already saving returns `ERR_BUSY` immediately and leaves the in-flight request alone. Opening an ordinary save repairs a corrupt primary from a valid backup at its original revision. A newer schema blocks Continue and preserves the stored bytes.

## Activity integration

`content/first_slice.tres` indexes the individual activity definitions in `content/activities/`. The Neighborhood renders cards from the catalog. A card with an empty `minigame_scene` is a preview. CH-04 owns `davi_show_poster.tres` and CH-05 owns `nataliana_lake_creature.tres`, including the scene reference and typed configuration in each definition. CH-03 owns the Home scene, placement commands, and the initial room and items in the catalog. Add UI keys to the corresponding section in the existing `pt_BR` catalog.

The shell resolves an available activity and its reward from the catalog and opens `ActivityFlow`. The flow configures the `Minigame` root before attaching it to the scene tree. Templates can use the typed config in `_ready()` after validating it in `configure(activity)`. The player returns to the Neighborhood on cancellation. Completion sends the activity ID through the existing session command. The flow shows the reward and its memory after `OK`. Before returning `ERR_ALREADY_EXISTS`, the session rereads storage without writing and confirms that the latest valid save still contains the reward. If a replacement save removed it, the session returns `ERR_BUSY`. The flow keeps the activity ID for an explicit retry when a conflict or write failure leaves a valid active save. When conflict recovery leaves no active snapshot, Back opens the save menu.

## UI / platform
Control-based layout, stretch policy tested on phone; nearest filtering for pixel assets; keep text readable. Common pointer drag handling for touch and mouse; prevent duplicate synthesized input, distinguish drag from scroll, release/cancel safely. Compatibility renderer and early web export smoke test. Avoid unsupported native plugins and thread dependencies in prototype.

The shell uses a 360 × 360 logical base with `canvas_items` and `expand`. It stacks content in portrait and switches to columns on wider or shorter viewports. With a 50-unit navigation button, the 360 × 640 candidate produced a 30.5 CSS px hit height at 844 × 390. The square base produced 54.2 CSS px there and 44.4 CSS px at 320 × 568. These are layout measurements from the Godot stretch transform. Physical-phone review remains part of CH-01.

The shell owns screen navigation and Settings focus. It instantiates a session and repository for New Game and Continue, and opens Home after the session succeeds. Replacing a save requires confirmation bound to both slots the menu observed before opening the dialog. Cancelling discards the authorization. A change in either slot invalidates the authorization at commit time, refreshes the menu and requires a fresh confirmation. The Home room illustration, inventory slots, encounter cards and audio section are placeholders. The Neighborhood card selection stays in the current session's UI. The shell includes no experimental assets.

## Language and localization (accepted direction)
Brazilian Portuguese (`pt_BR`) is the source and default language. The shell selects it at startup independently of the browser locale. UI, dialogue, activities, item names and player-facing messages resolve through stable translation keys. Internal identifiers and technical documentation use English. Additional translations and language selection are deferred to the final localization stage. Keep layouts flexible and avoid concatenating translated sentence fragments. The English bootstrap remains a headless fixture.

## Cloud delivery (accepted requirement)
Codex runs the pinned Godot toolchain from a clean GitHub checkout. GitHub Actions runs headless and Playwright checks once and uploads the validated static output and file checksums. A separate workflow on the default branch publishes that artifact to Firebase Hosting Spark over HTTPS. Google Workload Identity Federation authorizes only that workflow. Main uses the live channel. Each eligible non-draft same-repository PR containing approved public content has a short-lived channel after successful CI. The CI commit, run, channel URL, and checksums identify each release.

The live root and build metadata use `no-store`. Godot's original files are served from a content-addressed release directory with immutable caching. Each page loads its matching JS, WASM, PCK, and worklets. A navigation spanning a release change can get a missing old asset and recover by revisiting the root. Hosting serves the 2D Compatibility Web export with no application server. All Firebase Hosting URLs are public. See [cloud development](CLOUD_DEVELOPMENT.md) for authorization and verification.

## Tests
Logic: repeat reward, invalid placement, owned item restriction, save round-trip, missing/corrupt save, invalid IDs. Integration: both activities → rewards → placement → refresh; resize and touch cancellation. Export: Playwright mobile/desktop browser smoke, screenshots and console checks; actual Android browser and desktop (iOS when available). Record engine version, devices and test results. The Web preset selects only the game shell scene and includes its runtime catalog. The bootstrap remains a headless fixture outside the Web package. Playwright selects the shell suite using the verified entry in the PCK. Preview policy excludes PRs changing tools/tests/workflows. No mandatory new dependencies.

## Scaling check
Add a third encounter using existing template and new Resources/assets only (registration via data/catalogue is allowed); document elapsed time and any core edits. Avoid a universal minigame DSL until real needs emerge.
