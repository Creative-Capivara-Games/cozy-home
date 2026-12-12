# Backlog — Phase 0 and week-one gameplay (proposed 50 team-hours)

Estimates are timeboxes, not commitments; assumes two developers and one artist with the aggregate availability in the research. Parallelize art with implementation; use clearly marked placeholders until review. No assignees or calendar dates set without team agreement.

## Phase 0 — cloud-first prerequisite

| ID | Task | Hours | Dependency |
|---|---|---|---|
| [CH-00A](https://github.com/Creative-Capivara-Games/cozy-home/issues/9) | Codex Cloud setup, pinned Godot, minimal interactive Web scene | TBD | — |
| [CH-00B](https://github.com/Creative-Capivara-Games/cozy-home/issues/10) | CI, Playwright, Firebase Hosting Spark stable/preview deploy | TBD | CH-00A |
| [CH-00C](https://github.com/Creative-Capivara-Games/cozy-home/issues/11) | End-to-end phone feedback and redeploy validation | TBD | CH-00A, CH-00B |

Creative gate: approve the consolidated scope in GAME_DESIGN.md and SLICE_DESIGN.md, including the fixed shelf proposal, review the A.9 handoff and approve a revised estimate. Merge only after human review. See IMPLEMENTATION_RUNBOOK.md.

Operational gate accepted in #11: real phone preview, stable deploy and cleanup verified. Same-preview feedback/redeploy deferred to CH-01 by owner; actual quota counters and other residual checks remain in #10. See [cloud development](CLOUD_DEVELOPMENT.md) and the superseding [hosting decision](HOSTING_DECISION.md). Track Phase 0 effort separately; re-estimate gameplay after the gate. Art reference planning can run in parallel; avoid double-counting the minimal bootstrap.

## Week-one gameplay (after Phase 0)

| ID | Task | Hours | Dependency |
|---|---|---:|---|
| [CH-01](https://github.com/Creative-Capivara-Games/cozy-home/issues/1) | Build game shell and mobile navigation on validated cloud project | 5 | CH-00C |
| [CH-02](https://github.com/Creative-Capivara-Games/cozy-home/issues/2) | Define content Resources, reward service and local save | 5 | CH-01 |
| [CH-03](https://github.com/Creative-Capivara-Games/cozy-home/issues/3) | Build room placement and inventory UI | 10 | CH-01, CH-02 |
| [CH-04](https://github.com/Creative-Capivara-Games/cozy-home/issues/4) | Implement reusable puzzle template | 4 | CH-01; shared CH-02 contract |
| [CH-05](https://github.com/Creative-Capivara-Games/cozy-home/issues/5) | Implement reusable hidden-object template | 4 | CH-01; shared CH-02 contract |
| [CH-06](https://github.com/Creative-Capivara-Games/cozy-home/issues/6) | Establish visual pipeline and approve MVP assets | 12 | reference planning parallel with Phase 0; production from day 1 |
| [CH-07](https://github.com/Creative-Capivara-Games/cozy-home/issues/7) | Produce procedural retro SFX/music and controls | 3 | CH-01 |
| [CH-08](https://github.com/Creative-Capivara-Games/cozy-home/issues/8) | Integrate, test Web/touch/save, scale check and playtest | 7 | CH-02–07 |
| | Total | 50 | |

Sequence after Phase 0: day 1 shell + art reference; days 2–4 core placement, data, minigames in parallel; day 5 integrate rewards and approved assets; day 6 audio/save/web; day 7 QA, playtest, expansion test and decision. If behind, cut animation polish, elaborate dialogue, music complexity or map illustration before cutting the two activity-to-reward-to-decoration paths. Preserve quality gate and real mobile testing.

## Go/no-go
- Both minigames complete and directly grant distinct keepsakes; repeat does not duplicate rewards.
- Six coherent objects available, five movable if the fixed shelf proposal is approved; placement/repositioning works with touch and mouse, persisted after reload.
- CI passes; actual Firebase Hosting Web build tested on phone and desktop, preview and commit recorded; known defects documented.
- No unapproved assets or unresolved commercial-use license for any proposed release asset.
- Third encounter configured without edits to core systems; actual effort recorded.
- Team assesses decoration enjoyment and motivation to collect using PRODUCT_VALIDATION.md; record findings, not assumed success.

Month-one target (tentative): 3 rooms, ~40 objects, 10–15 activities from 3–4 templates; re-estimate after week one.

## Narrative delivery sequence (CH-09–12)

Proposed after CH-03/04/05 and usability refinements CH-03A/B and CH-01A (#32–34) are integrated and accepted. CH-09 design can proceed in parallel; no runtime work on an unapproved dependency. The original 50-hour estimate above is a historical gameplay timebox, not remaining effort; estimates below are additional scoped active team-hours, not deadlines. Re-estimate after owner review of this design and the explicit CH-11 migration decision.

| Issue | Deliverable and completion gate | Proposed active team-hours | Depends on |
|---|---|---:|---|
| [CH-09 / #35](https://github.com/Creative-Capivara-Games/cozy-home/issues/35) | Narrative bible, episode model, validation proposal, staged implementation plan, display-name decision and rename handoff; documentation-only owner review | Actual design effort tracked in delivery PR | Current approved main |
| [CH-10 / #36](https://github.com/Creative-Capivara-Games/cozy-home/issues/36) | Typed dialogue sequences and shared responsive presenter, multi-speaker pre/post/minigame and standalone presentation, approved display-name update in pt-BR; protect existing completion/retry/replay and stage affected OCR/tests separately. No permanent episode state | 8–12 (3–4 model/UI; 2–3 activity integration/localization; 3–5 tests/review) | CH-09 approved, #32–34 and core integrated |
| [CH-11 / #37](https://github.com/Creative-Capivara-Games/cozy-home/issues/37) | Typed NPC/arc/episode catalog and graph validation; character/story hub and unlock/replay states; compatible dialogue-only persistence under approved migration; recovery/conflict/reload/legacy tests | 14–22 (4–6 graph/model; 3–5 hub; 4–6 persistence/recovery; 3–5 tests/review) | CH-10 accepted; separate explicit persistence design approval |
| [CH-12 / #38](https://github.com/Creative-Capivara-Games/cozy-home/issues/38) | Review/rewrite two existing roots; configure four proposed new episodes (six total), including cross-character dialogue and search-template reuse with unique approved keepsake; authoring/scaling and mobile playtest evidence | 8–14 (3–5 writing/review; 2–4 data/config; 3–5 validation/rework) | CH-11 accepted; coordinate approved #6 art/portrait pipeline and #8 |
| | Total CH-10–12 (initial planning range) | 30–48 | |

Assumes one reusable portrait/background presentation, existing minigame templates, no new music system, no new room geometry and placeholder/approved assets. Ranges include routine protected-test review and integration work, but exclude CI queue/runtime waiting, owner review/device acceptance, major rework, final asset/portrait production and separate #8 acceptance. Record actual work and uncertainty, not assumed speedups. No capacity or dates are committed. Re-estimate if migration/recovery, layout or asset requirements grow.

CH-12 is a bounded candidate, subject to owner approval of content count/assets/rewards. If needed, stage the two original roots before enabling additional stories so CH-08 independently validates the original two gameplay-to-reward loops and separate Dona Bia dream-house puzzle configuration experiment. Do not substitute narrative authoring evidence for that experiment. After CH-10/11 establish the reusable model, compatible extra episodes should need Resources/localized text/approved assets, not core changes. Further arcs, additional rooms and new templates remain optional expansion after measured POC results. See NARRATIVE_BIBLE.md, ARCHITECTURE.md and PRODUCT_VALIDATION.md.
