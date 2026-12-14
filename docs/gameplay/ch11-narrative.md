# CH-11 — Narrative hub and save migration

Refs [#37](https://github.com/Creative-Capivara-Games/cozy-home/issues/37), [CH-09 narrative bible](../NARRATIVE_BIBLE.md), [CH-10 dialogue](ch10-dialogue.md), and [architecture](../ARCHITECTURE.md#proposed-narrative-content-and-progression-ch-1012). Approved baseline `74d8f53da670eac8620d325827cae28ee49e370a` includes the isolated CH-06E/CH-07D1 pipelines. This delivery does not promote art/audio, change logical room geometry or implement the future CH-13 map. Physical-phone, exposure and merge gates remain separate.

## Content contracts

`ContentCatalog` references typed `NpcDefinition`, `StoryArcDefinition` and `EpisodeDefinition` Resources. One NPC identity may host or participate in multiple arcs. An arc has a lead and ordered episode list for display only. Episodes declare host, participants, localized title/summary, AND prerequisites, optional setup/resolution DialogueSequence and optional activity ID. Activity-backed episodes reuse ActivityDefinition dialogue/config/reward; dialogue-only episodes require a sequence, no activity/reward. Existing DialoguePresenter/ActivityFlow own presentation and minigame lifecycle; GameSession alone owns durable mutations. No new quest DSL, timed gates or scripted dialogue mutations.

| Episode | Host / arc | Prerequisites (all) | Completion |
|---|---|---|---|
| `episode_davi_poster` | `davi` / `arc_davi_show` | none | `davi_show_poster`, existing `framed_show_poster` |
| `episode_natalina_lake` | `dona_nataliana` / `arc_natalina_lake` | none | `nataliana_lake_creature`, existing `vintage_figure` |
| `episode_davi_rehearsal` | `davi` / `arc_davi_show` | poster episode | explicit final acknowledgement, no item |
| `episode_davi_broadcast` | `davi` / `arc_davi_broadcast` | poster and lake episodes | explicit final acknowledgement, no item |

Supporting Tita, Roberto and Dona Bia are shared NPC identities, not additional playable arcs. The four configured episodes validate mechanics using approved CH-09 beats. CH-12 owns final copy, premiere, portrait search and remaining expansion. Preserve historical `dona_nataliana` and activity IDs; display name is Dona Natalina.

Catalog validation before shell use covers unique IDs, typed references, arc membership, participant/speaker identity and translation keys (Portuguese catalog), minigame config, reward/activity mappings, prerequisites and normalized mixed activity/episode edges. Fixed-point reachability from roots rejects cyclic/unreachable content. Completion is checked first, then prerequisites; no arc-order gates, placement or countdown. Empty legacy synthetic catalog fixtures are allowed for domain tests, not production hub.

## Hub and presentation

Neighborhood uses the existing responsive native character cards. Initial root buttons remain accessible in either order. Compact “Mais histórias” header exposes other episodes with availability count, locked prerequisite hints or completed/replay status. Disclosure is ephemeral UI state. Completed entries offer explicit Rever; selecting captures mode once. The hub refreshes read-only authoritative snapshots on entry, selection and exit, blocks interaction during storage reads, preserves disclosure/focus where possible, and redirects to save menu if invalidated. Actual button activation is guarded against canceled touch, viewport/visibility transition and stale release. The future CH-13 map can consume the same catalog/status API.

Activity setup → Play (authoritative recheck) → existing minigame → GameSession completion → durable reward/memory → optional closing dialogue. Leaving before commit is read-only; leaving after commit preserves reward and unlock. Dialogue-only sequence → explicit final acknowledgement → GameSession completion → confirmed result → return. Back before commit never writes; busy state prevents double acknowledgement and exit during a transaction. Failed new visits offer explicit retry or exit; conflict rereads winning slots, not automatic retry. A now-locked episode must be selected again. A replay is fixed read-only: reset/external replacement invalidating its completion leaves safe Back to refreshed hub and **no retry that can grant a new reward**. A fresh available visit requires separate selection. Cancellation never manufactures completion.

## Approved migration

`SaveState.SCHEMA_VERSION = 2`: retain `revision`, `owned_item_ids`, `completed_activity_ids`, `placements`, add only `completed_dialogue_episode_ids` (unique valid dialogue-only IDs; reject unknown, duplicate, activity-backed or wrong-type entries). Existing activity/reward equivalence is preserved; activity-backed episode completion derives from completed activity. Decode valid v1 into upgraded memory with empty dialogue list; no migration-only write. Next successful mutation persists v2, observed revision + 1, stable IDs, ownership/normalized placement and previous valid compatible snapshot as backup. New Game confirmation still binds both slots. No new storage or IndexedDB changes.

| Primary | Backup | Result |
|---|---|---|
| valid v1 | missing/corrupt/valid v1 | Continue in memory as v2; no migration write |
| valid v2 | missing/corrupt/valid v1/v2 | Continue, no write |
| missing/corrupt | valid v1/v2 | Recover exact bytes/revision; read-only inspection never repairs |
| valid v1 | valid v2 | Block as rollback protection, preserve slots |
| any | future recognized schema in either slot | Block Continue/New Game/writes and preserve both bytes |
| both invalid, no future schema | invalid | Existing corrupt/reset confirmation contract |

Writes compare exact slot values via existing CAS; failed writes do not adopt candidates. Conflict reloads the authoritative snapshot read-only and requires explicit action. Dialogue completion appends no reward. Replay rereads persisted completion, even after reset, and never commits. Loading/replaying does not silently backfill or discard data. Never add retroactive prerequisites to released content or remove/rename released IDs without reviewed migration.

## Validation and gates

Protected tests are staged separately and use exact structural runtime markers, not tolerant schema checks. Matched validation covers migration, both root orders, dialogue-only/cross unlock, failure/conflict/replay/reload, actual interaction and six viewports; see draft PRs for exact revisions, runs, limitations and workflow trial metrics. Review protected and runtime work separately, then rebaseline and validate runtime independently after authorized protected merge. No public preview or merge before owner clearance. Physical-phone portrait/landscape dialogue, hub interaction and narrative experience remain owner gates.
