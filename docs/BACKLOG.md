# Week-one backlog — proposed 50 team-hours

Estimates are timeboxes, not commitments; assumes two developers and one artist with the aggregate availability in the research. Parallelize art with implementation; use clearly marked placeholders until review. No assignees or calendar dates set without team agreement.

| ID | Task | Hours | Dependency |
|---|---|---:|---|
| [CH-01](https://github.com/Creative-Capivara-Games/cozy-home/issues/1) | Bootstrap Godot web project, shell, mobile navigation | 5 | — |
| [CH-02](https://github.com/Creative-Capivara-Games/cozy-home/issues/2) | Define content Resources, reward service and local save | 5 | CH-01 |
| [CH-03](https://github.com/Creative-Capivara-Games/cozy-home/issues/3) | Build room placement and inventory UI | 10 | CH-01, CH-02 |
| [CH-04](https://github.com/Creative-Capivara-Games/cozy-home/issues/4) | Implement reusable puzzle template | 4 | CH-01 |
| [CH-05](https://github.com/Creative-Capivara-Games/cozy-home/issues/5) | Implement reusable hidden-object template | 4 | CH-01 |
| [CH-06](https://github.com/Creative-Capivara-Games/cozy-home/issues/6) | Establish visual pipeline and approve MVP assets | 12 | parallel from day 1 |
| [CH-07](https://github.com/Creative-Capivara-Games/cozy-home/issues/7) | Produce procedural retro SFX/music and controls | 3 | CH-01 |
| [CH-08](https://github.com/Creative-Capivara-Games/cozy-home/issues/8) | Integrate, test Web/touch/save, scale check and playtest | 7 | CH-02–07 |
| | Total | 50 | |

Sequence: day 1 bootstrap + art reference; days 2–4 core placement, data, minigames in parallel; day 5 integrate rewards and approved assets; day 6 audio/save/web; day 7 QA, playtest, expansion test and decision. If behind, cut animation polish, elaborate dialogue, music complexity or map illustration before cutting the two activity-to-reward-to-decoration paths. Preserve quality gate and real mobile testing.

## Go/no-go
- Both minigames complete and directly grant distinct keepsakes; repeat does not duplicate rewards.
- Six coherent objects available, placement/repositioning works with touch and mouse, persisted after reload.
- Actual web build tested on phone and desktop; known defects recorded.
- No unapproved assets or unresolved commercial-use license for any proposed release asset.
- Third encounter configured without edits to core systems; actual effort recorded.
- Team assesses decoration enjoyment and motivation to collect; record findings, not assumed success.

Month-one target (tentative): 3 rooms, ~40 objects, 10–15 activities from 3–4 templates; re-estimate after week one.
