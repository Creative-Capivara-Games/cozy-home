# CH-10 — Reusable dialogue presentation

Refs [#36](https://github.com/Creative-Capivara-Games/cozy-home/issues/36), [CH-09 narrative proposal](../NARRATIVE_BIBLE.md) and [architecture](../ARCHITECTURE.md#proposed-narrative-content-and-progression-ch-1012). This change implements the presentation layer only, on the approved CH-01A baseline.

## Content and presentation
- `DialogueLine` is a typed Resource: stable speaker ID, localized speaker name and text keys, optional portrait texture (including expression-specific variants). `DialogueSequence` owns ordered nonempty lines; required fields cannot be blank. Dialogues contain no executable game commands.
- `DialoguePresenter` presents one line at a time with an explicit advance button. It can be instantiated without an ActivityDefinition, GameSession or reward. A host supplies an optional final action key and handles `finished` / `cancelled` signals; `present`, `reset`, `cancel` and `cancel_interaction` have no save side effects. Standalone multi-speaker use is exercised in a test fixture, not a new neighborhood story.
- The speaker/name and wrapping text use the existing cozy shell theme; long dialogue can scroll without moving the advance action outside the available viewport. The host header provides Back. Focus moves to Advance; a held advance press is canceled by resize, visibility/focus loss, touch cancellation or the existing fullscreen transition notification. No auto-advance, branching or line-index persistence.
- Davi and Dona Natalina have two short localized setup lines and one neutral closing line each, linked through optional `setup_dialogue` and `resolution_dialogue` on their existing ActivityDefinitions. A compatible activity without dialogue can still use the existing introduction key. Invalid configured sequences fail closed before launching the minigame.
- No new art entered the runtime. The name-only presentation is the temporary no-portrait fallback. CH-06 should review portrait/expression textures, source/licensing/provenance and in-game legibility (including 48-unit portrait slot); no artwork or identity likeness is approved by this change. CH-12 owns final writing/expanded arcs.

## Activity lifecycle

| State | Action / transition | Durable effect |
|---|---|---|
| Setup | Advance through lines; final action **Jogar** opens existing minigame; Back returns to Neighborhood | None |
| Gameplay | Existing success or cancel signals | Cancel: none. Success: existing GameSession.complete_activity transaction |
| Saving | Existing busy state; Back not available | Existing single in-flight save, CAS and conflict recovery |
| Error | Existing explicit retry or safe return | No new write until retry; no resolution or reward claimed |
| Reward / already acquired | Reveal only after OK or confirmed ERR_ALREADY_EXISTS; offer **Continuar conversa**, or Back | Existing activity/reward completion; replay does not duplicate reward |
| Resolution | Neutral closing dialogue, **Concluir** or Back returns to Neighborhood | None; a reload or exit retains already committed activity/reward |

The old schema-v1, owned item/activity IDs, storage layers, reward IDs, revision, minigame configs, geometry and existing explicit conflict retry remain unchanged. As in the current baseline, an explicit retry can award the item after a competing replacement invalidates a stale replay; the explicit replay launch-mode policy described for CH-11 is not implemented here. No episode records, graph, standalone story progression, schema migration or hub change. After browser reload, dialogue starts at the first line when the encounter is reopened, while previously committed rewards remain.

## Approved display name
Only the four visible localized values are renamed to **Dona Natalina** (speaker, memory, fallback introduction, search instructions). Preserve `dona_nataliana`, `nataliana_lake_creature`, `vintage_figure`, `SHELL_NATALIANA`, existing paths, activity and reward definitions' stable IDs, and all save data. The protected tests verify the precise display name against each runtime revision; no migration or rename of internal identifiers.

## Review gates
Separate protected tests cover baseline compatibility and the matching dialogue runtime. Run the full existing build/export/artifact/serial desktop-mobile validation on both applicable candidates before any publish or merge. New cases must remain within the existing 60-second scenario and 15-minute job limits. After approval of the protected PR, update the runtime against the new main and revalidate. Preview only after separate owner authorization. Physical phone review: verify setup, Back/reopen, both orientations, actual touch, minigame reward and optional closing dialogue/replay; record device and preview identity. CH-11 remains deferred.
