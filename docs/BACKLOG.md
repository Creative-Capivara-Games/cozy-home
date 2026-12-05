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
