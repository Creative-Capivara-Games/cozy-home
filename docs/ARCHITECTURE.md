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

## Proposed narrative content and progression (CH-10–12)

Design contract for review under CH-09 (#35), **not** the current runtime or a schema migration authorization. Implement in dependency order only after the approved usability baseline (#32–34) and core encounters. See [the narrative bible](NARRATIVE_BIBLE.md) for the six-episode candidate and [backlog](BACKLOG.md#narrative-delivery-sequence-ch-0912) for estimates. Preserve the existing domain Resources, localization, GameSession, ActivityFlow, save repository and room geometry. Prefer adding small typed Resources to the current catalog instead of a new quest framework, independent persistence system or event bus.

### Declarative data model

The names below are proposed implementation identifiers, not newly registered Resources. Use stable English StringName IDs and translation keys; references below are stable IDs or typed Resource references, not strings displayed to the player.

| Resource | Minimum data | Responsibility |
|---|---|---|
| NpcDefinition | npc_id, name_key, optional approved portrait reference | One identity shared across stories; e.g., existing `davi` and `dona_nataliana` |
| StoryArcDefinition | arc_id, lead_npc_id, title_key, ordered episode_ids for display | Group a resident's episodes; one resident can lead many arcs. Order is presentation only, not an implicit unlock |
| EpisodeDefinition | episode_id, arc_id, host_npc_id, participant_npc_ids, title/summary keys, typed prerequisite lists, optional setup and resolution DialogueSequence references, optional activity_id | One entry in the hub; dialogue-only or activity-backed; may feature multiple residents |
| DialogueSequence / DialogueLine | ordered lines; stable speaker_npc_id, text_key, optional portrait/expression reference | Data for a reusable presenter; no scripts, rewards or state mutations inside lines |
| ActivityDefinition and ItemDefinition (existing) | activity_id → current minigame_scene/config/reward_item_id; item name/memory/placement metadata | Existing reusable gameplay and unique keepsake, unchanged; reward is derived from the activity rather than repeated independently on the episode |

Each activity-backed episode maps to exactly one existing/new valid ActivityDefinition, and each activity maps to at most one episode. In the narrative catalog, both original activities map to root episodes; do not leave a second bypass route through the hub. A dialogue-only episode has no activity and no item reward; it needs a nonempty sequence. An ActivityDefinition with an empty minigame_scene is still a preview, not a dialogue-only episode. A new puzzle/search uses the same Scene and typed config with distinct IDs and a distinct valid reward. Do not repurpose the original activity IDs, assign duplicate rewards, create synthetic activities for conversations, or add rewardless activities in this POC.

A prerequisite set is two typed arrays of completed episode IDs and completed activity IDs, evaluated with AND semantics against the authoritative snapshot. Empty means immediately available. There are no clock, item-placement, friendship, inventory-count or branch variables. Example: `episode_davi_rehearsal` requires `episode_davi_poster`; `episode_davi_premiere` requires rehearsal; `episode_davi_broadcast` requires both original roots. Either root may be played first.

Catalog validation at import/test and before use: reject duplicate/empty IDs, dangling or wrong-type references, mismatched arc membership, invalid host/participant/speaker, empty required sequences, missing localization keys, incompatible minigame configuration, nonunique reward/activity mappings, and invalid prerequisites/self-links. Normalize a prerequisite on a mapped activity to its equivalent episode edge when detecting cycles (including mixed episode/activity edges); a reference to an unmapped/nonplayable activity cannot be used as a required progression edge. Start with the fresh-save eligible roots and repeatedly add reachable episodes until a fixed point; reject any intended playable episode still unreachable. Validate independent roots, branches and cross-arc edges. No editor tooling/DSL required for the pilot.

### CH-10 presentation implementation

See [CH-10 implementation notes](gameplay/ch10-dialogue.md). `DialogueLine` and `DialogueSequence` are implemented as typed Resources; lines carry a stable speaker ID, localized speaker-name and line keys, and optional portrait texture. `DialoguePresenter` is a reusable, session-independent Control. The existing `ActivityDefinition` optionally references setup/resolution sequences, with its introduction key retained as fallback for compatible configurations. CH-10 only implements presentation and integrates the existing two activities. No NPC/arc/episode catalog, progression state or schema change is implemented.

### Presentation and state transitions

Neighborhood groups stories by host/lead resident and allows cross-character appearances. For a single snapshot, derive state in this order:
1. **Completed** if its backed activity ID or dialogue-only episode ID is committed; offer explicit Replay even if a later eligibility rule would otherwise lock it.
2. **Available** if not completed and every prerequisite is committed; make a new visit optional.
3. **Locked** otherwise; show a brief non-spoiler prerequisite hint, no pressure or countdown.
4. **Replay** is an ephemeral launch mode for completed content, not a stored status.

CH-10 presents ordered setup/resolution or standalone sequences with speaker names, optional portraits, explicit Advance/Back, variable-length localized lines and touch/mouse input. Keep current ActivityFlow as owner of minigame launch/cancel and reward result. It must not rely on rendered dialogue to determine a completed activity. Standalone dialogue presentation can be exercised in a test fixture before persistent progression exists. No line index, in-flight gesture, dialogue choice, arc flag or scene state is stored; reopening an unfinished visit starts from its beginning. Preserve cancellation on orientation, visibility or fullscreen transitions; no accidental advance, commit or duplicated reward.

New activity-backed episode: select available → setup → existing gameplay → await GameSession.complete_activity → after durable OK reveal reward/memory and closing dialogue → return. Activity completion and reward already commit atomically at the minigame boundary; that saved activity ID is the episode's completion. Closing dialogue is presentation, not another commit or prerequisite. If the player leaves before gameplay success, no write; if they leave after successful commit but before closing copy finishes, reward and unlock stay durable and closure is recoverable via replay. Failure or conflict retains the existing explicit retry/return paths; never imply success before durable commit. Recheck availability against the authoritative snapshot before a new launch/commit; after conflicts redraw from the latest valid snapshot and require an explicit player action. In CH-11, retain an explicit replay launch mode: when completion is still present, replay is read-only (the existing activity already-owned check may reread storage). If a concurrent replacement/reset removes that completion, return to the hub and re-evaluate eligibility; never turn replay into a new completion/reward through Retry. A fresh available visit must be selected explicitly. Re-present memory/closing copy without implying that a second item was granted.

Dialogue-only episode: select available → ordered conversation → explicit Finish/last-line acknowledgement → await a session-owned completion operation → confirm completion only after successful commit → return. Back/reload before the acknowledgement/commit leaves progress unchanged. Block duplicate taps and navigation while saving; failure permits explicit retry or safe exit, no premature unlock. Conflict reloads the winning snapshot; retry revalidates prerequisites and completion (already completed is idempotent), never auto-applies stale writes. Replay of a completed dialogue is read-only; if external replacement/reset removes the recorded completion, return to the hub as for activity replay. If a conflict leaves no usable session, return to the save menu as today. Do not gate story completion on placing an object.

### CH-11 persistence decision gate

Current schema-v1 (`scripts/domain/save_state.gd`) serializes only revision, owned_item_ids, completed_activity_ids and placements in addition to schema_version. Its decoder rejects unknown/duplicate activity IDs and enforces reward ownership iff activity completion. GameSession.complete_activity always grants that activity's unique reward. Therefore new standalone conversations cannot be represented as fake activities or unversioned extra fields that an old writer could silently discard.

Proposed for owner/architecture review in CH-11: a versioned envelope (candidate schema-v2) appends a typed `completed_dialogue_episode_ids` list containing only completed dialogue-only episode IDs. Activity-backed episode completion is always derived from completed_activity_ids, including legacy saves; do not store a second copy. No narrative rewards for that list. Persist no arc/availability cache; calculate from validated catalog and current snapshot.

Compatibility design to review before implementation:
- Continue must accept valid v1 saves via an explicit decoder path, preserving both existing activity IDs, each owned item, normalized placements/room IDs/surface IDs/orders, revision and starter state. Map the two original activities to their completed episodes automatically. Initialize the dialogue completion set empty; never grant/revoke/backfill an item or require repeating a finished activity to unlock its continuation.
- Decode compatible v1 data into the upgraded in-memory model without a blind write on load. A successful later mutation should use the same native/IndexedDB repository and CAS against the exact observed slots, increment revision exactly once, and retain the last valid compatible snapshot as backup. Review mixed v1/v2 slots, recovery of corrupt primary, previous-version rollback/future-schema blocking, and replacement-confirmation behavior explicitly. A newer-than-supported schema must still block Continue and preserve both stored bytes. Do not silently downgrade or discard narrative progress.
- Validate v2 dialogue IDs, uniqueness and dialogue-only membership independently of existing activity/reward and placement invariants. Preserve completion across legitimate catalog extensions; no retroactive prerequisites on existing roots or removal/renaming of released IDs without reviewed migration. Reject incompatible saves without mutation.
- Completion writes belong to GameSession/SaveRepository (including the proposed dialogue-only transaction). Snapshot comparisons, single in-flight save, conflict reread, explicit retry and error paths remain shared. No side storage, alternate save owner, ambient write, auto-replay of commands or new backend.

Exact schema shape, migration/recovery algorithm and test plan require the owner's explicit CH-11 review/approval before code. CH-09 leaves schema-v1 and all runtime files unchanged; CH-10 introduces no persistent narrative state.

### Test and delivery contract

CH-10: preserve both existing loops and reward/error/retry/replay tests; add ordered multi-speaker advance, Back/resize/rotation, long pt-BR text, before/after activity and standalone presentation, and rename checks (see narrative bible). CH-11: validate the graph and fresh/legacy save mappings; test both root orders, independent choices, cross unlock, multiple arcs per resident, dialogue-only completion/replay/no reward, failed/conflicting write and reload before/after commit, replay interrupted by external replacement/reset, future schema and backup handling, existing rewards/placements and reset confirmation. CH-12: validate the actual configured stories, reuse search with its valid distinct reward, first/last dialogue and human readability/interest. Test every new path with headless/domain and rendered Web assertions where applicable; cover the shared critical paths on desktop and mobile. Stage required protected test changes separately, keep one Playwright worker, deadlines, sequential CI and trusted hosting intact. Any preview and physical phone acceptance are separate owner gates. The independent #8 third activity template experiment remains unchanged.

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
