# Vila do Ipê 0.3 · Diorama handoff

## Start here

Resume `feat/mel-decor`. The owner approved the Phase 3C mechanics at `5463614` on [PR #99](https://github.com/Creative-Capivara-Games/cozy-home/pull/99). UI and personalization remain open for review. [Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/53211080717) and [Firebase Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/53212545856) passed for that commit. The authorization covered one three-day preview. Do not merge, renew or publish another build without approval.

## Phase 3D

**Full UI and personalization review · planned.** Schedule this review after the Phase 3C mechanics playtest and before integrating Mel into the main game. The existing room and Mel are both playable, so the team can compare the same tasks before committing to final controls.

Prepare a side-by-side walkthrough of the current game and Mel. Cover the menu and settings, room navigation, inventory, decoration and customization, then follow a neighborhood activity through dialogue, minigame, reward and return home. Flag inconsistent actions, unclear selection states, legibility and touch reach. Compare phone layouts with desktop mouse input.

Bring two reported issues to the review.

- **Direct customization.** In Mel, tapping or clicking a piece no longer offers the previous customization path. Compare the same item in both rooms. Show how to reach its finishes and how selection, movement, rotation, cancel and undo interact. Include the separate **Cores da sala** flow for walls and flooring.
- **Rug in the tray.** The placed rug has its own **Tapete** bubble beside the inventory. Compare its presentation with other items when stored, placed and covered by furniture. Check that players can find and select it under the sofa.

Bring annotated screens and alternatives to the owner. Record decisions and follow-up work after review. The gesture, tray layout and visual treatment remain undecided.

## Phase 3C

Runtime commit `afab92a` builds on `90c8c58`. Follow the [playtest setup](mel-playtest.md) and [art recipe](../../art/diorama/README.md#mel--phase-3c-runtime-export). The original room, protected files, GameSession and save schema are unchanged. The playtest keeps the last 40 actions until reload.

1. Choose **Testar sala Mel**. Tap the sofa and use **Girar 90°**. Turn the rug with the **Tapete** shortcut, store it, then place it again. A piece near a wall shifts just enough to fit. A turn blocked by another piece should leave the selection, room and undo history intact. Try turning a stored item before placement.
2. Place the cabinet near the right wall. Transfer the books from the shelf and turn the cabinet four times. Check book orientation, contact, shadow, tapping through transparent margins, storage and undo. Transfer an object back to the shelf. Only the sofa, cabinet and rug have independent turns. The lamp stays upright, wall pieces keep their assigned wall and smaller items inherit the support orientation.
3. Clear the selection. Open **Cores da sala**, preview the left and right walls independently and choose a wood tone under **Piso**. Each surface has five choices plus the original finish. The circular arrow resets just that surface. **Cancelar** or Back discards the draft. **Aplicar** commits all changes as one undoable step. Check the trim, curtains, window and plank lines.
4. Move the sofa past the lamp and cabinet, then try selecting the rug underneath. Depth and picking use the same order, with the rug under furniture, floor pieces ordered by their projected footprints and supported objects drawn above their owner. Tall intersections, wall clearances and contact shadows remain approximations in this 2D playtest.

### Local validation

The Blender source check passed with 14 groups and 18 materials. The expanded layer comparison measured mean channel difference 7.10/255 on 864,526 opaque reference pixels. All 61 runtime PNG hashes matched. The project art review script also passed its existing master and SVG checks. Pending reviews include physical phone, artist acceptance and commercial rights.

Separate local probes exercised 4,608 rug placements (1,152 cell centres in each orientation), both pairs of carried props, transfers, blocked turns, walls, storage and undo. Chromium runs used emulated touch at 320 × 568 and 390 × 844 and a mouse at 1280 × 720. They checked four cabinet views, independent color previews, cancel, undo, rug interactions, interrupted drags, zoom and transfers. Frame comparisons confirmed the visible window stayed unchanged. These focused probes are outside the protected regression suite.

At `afab92a0a3b9ba831ff3eeeac7ba29112430cf04`, `./tools/build.sh all` passed 1,477 checks and exported Web. The local artifact used run ID 1 and attempt 1. `node tools/hosting/artifact.mjs prepare` and `verify` passed, including verification after the browser run. `npm run test:web` passed 4 artifact checks and 87 Playwright scenarios (36 desktop, 51 mobile, 15 desktop skips) in 11.5 minutes. The subsequent PR #99 run used the documentation commit `5463614` above.

- Content checksum `b9b621bfa11e1ed3fd4f8e315ef48ac56ee9666bb6a9591cd5edfd5911623a76`
- Hosting manifest SHA-256 `844d2dd18f8aa8996e7043255acb7183608c2a00cd4029efd385f4fc139af529`

To restore from the incremental bundle in a new checkout, fetch the Phase 3B base `90c8c581acb96877b31a5c8a4042e1229ab637c2` from `feat/mel-rug` first. With a clean tree and no existing branch of the same name, run the following from the repository root.

```sh
git bundle verify /path/to/Mel-3C.bundle
git fetch /path/to/Mel-3C.bundle refs/heads/feat/mel-decor:refs/heads/feat/mel-decor
git switch feat/mel-decor
git log -2 --oneline
```

## Earlier previews

The owner approved the [Phase 3A playtest](mel-playtest.md) on `feat/mel-playtest` at `f466cf7`. [Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/53172645733) and [Firebase Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/53174064187) passed. The preview authorization covered this candidate alone. Do not merge or renew.

## Phase 3B

The editable rug was implemented on `feat/mel-rug` at `c105a44`, based on the approved Phase 3A candidate. State remains disposable. No save or art format changed. Use the [playtest setup](mel-playtest.md) with this checkout. The PR #97 preview contains only Phase 3A.

1. Tap a visible part of the rug or the **Tapete** shortcut at the left of the tray. The selected rug is outlined and floor furniture becomes translucent. Tap the highlighted shortcut to cancel. Drag the rug or its shortcut, or tap a floor destination while selected. Check that the rug stays inside the room, including at maximum zoom.
2. Move the rug under the sofa. Select it again via the shortcut and use **Guardar**. The inventory opens on the page containing the rug. Leave the floor bare or drag the rug back into the room. Undo placement, storage and movement separately. The furniture should keep its original positions.
3. Check overlapping objects, interrupted touch, zoom, transferring books from the shelf to the cabinet and **Guardar tudo**. MelRoom caches sprite alpha masks for picking because Godot 4.7.2 does not expose the old texture opacity call to GDScript. Nearby selection only applies outside visible sprites.

Local checks covered the release Web export with Playwright Chromium on touch viewports of 320 × 568 and 390 × 844 and desktop mouse at 1280 × 720. A separate Godot probe checked all 1,152 floor cell centres for bounds, layer order, furniture independence, storage and undo. These probes are separate from the protected suite. The owner subsequently approved the Phase 3B preview on [PR #98](https://github.com/Creative-Capivara-Games/cozy-home/pull/98) at `90c8c58` after [Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/53205896901).

At `c105a44`, `./tools/build.sh all` passed 1,477 checks and exported Web. The local artifact passed prepare and verification. For `npm run test:web`, use a Tesseract data directory with English, Portuguese and the system TSV configuration. An initial run lacked that configuration. The complete run with it passed four artifact tests and 87 Playwright scenarios (36 desktop, 51 mobile) with 15 desktop skips. No protected files changed.

## Phase 2 source

The offline study lives on [feat/diorama-v03](https://github.com/Creative-Capivara-Games/cozy-home/tree/feat/diorama-v03) in Creative-Capivara-Games/cozy-home. Resume from its latest remote head. A clean checkout, Blender 4.3.2 and the repository instructions suffice. Previous chat, photographs, Blender scratch scripts and cloud workspace are unnecessary. Use Brazilian Portuguese with the owner and English for technical documentation.

```sh
git clone --single-branch --branch feat/diorama-v03 https://github.com/Creative-Capivara-Games/cozy-home.git
cd cozy-home
git status --short --branch
git log -3 --oneline
git diff --stat 7a8f833...HEAD
art/diorama/study.sh check
art/diorama/study.sh mel --quick
```

For an existing checkout, inspect local edits first, fetch the branch explicitly and switch to it without overwriting local work. Read [AGENTS.md](../../AGENTS.md), [the runbook](../IMPLEMENTATION_RUNBOOK.md), [the study guide](../../art/diorama/README.md) and [manifest](../../art/diorama/manifest.json). Use [production](../../.agents/skills/cozy-blender-production/SKILL.md), [review](../../.agents/skills/cozy-diorama-review/SKILL.md) and [export](../../.agents/skills/cozy-diorama-export/SKILL.md) for offline 0.3. The [0.2 direction](../V02_DIRECTION.md) still governs the game.

## Decisions and boundaries

The owner chose a separate branch in the same repository. Start point 7a8f83319476ce68a8a2b8761ade3c159439e01a is the [#95](https://github.com/Creative-Capivara-Games/cozy-home/pull/95) decoration candidate. The branch inherits its grid, tray, paint and v5 logic. Review the study against feat/home-decoration while #95 is open to isolate the art diff. Check upstream status before any future rebase. Earlier work on art/room-master is historical.

The owner approved starting the diorama direction and sharing its code, documentation and Blender studies on this public branch. Keep review in draft. No merge, Firebase publication, production rights approval, phone acceptance or replacement of the live room is authorized by this decision. Public visibility of a draft is intentional. On a low-token warning, prioritize saving scoped files, committing, updating this handoff and verifying the remote head. Leave no required sources exclusively in build/ or chat attachments.

The design is an original Brazilian living room from around the turn of the millennium. The player should eventually decorate an open corner like a page of movable stickers. Keep the Godot 2D Web shell, stories, minigames, earned keepsakes, music, touch and mouse controls. Blender supplies the art offline. The view is fixed and orthographic. The compact room is an experiment. It has much less floor area than #95's 5.60 × 4.80 m room. An undoable decorating experience, large touch targets and reachable overlapping objects matter more than filling every cell.

## Review checkpoint

Commit 5fd18d8 contains the self-contained [master](../../art/diorama/rooms/living_room.blend), hidden figures, material assets and review tools. See [the finish sheet](../../art/diorama/proofs/comparison.png) and [scale proof](../../art/diorama/proofs/scale.png). The independent radio and books travel with their supports in Blender. The framed stage recalls Davi's show. The other reward sits on the shelf. These are visual studies, not new inventory entries.

## Phase 2 checkpoint · Mel

The owner explicitly selected **Mel** from the sheets at 5fd01ea. Continue with the warm Cycles lighting and brown Freestyle outlines of the Blender master. The older Papel scale proof is a geometric reference with identical dimensions. The choice is recorded in the manifest. Keep it through future work unless the owner changes direction.

See [how the geometry and materials were built](../../art/diorama/proofs/materials.png) and the [empty, restored and moved layouts](../../art/diorama/proofs/layers.png). Rebuild all offline sprite assets using [Phase 2 commands](../../art/diorama/README.md#mel--phase-2-offline-export). The kit is a generated build output. No previous work directory is required. Use the tracked master and scripts. The full render includes bounced light and inter-object shadows, so the layered image is a visual approximation. The static proof measured a mean absolute RGB channel difference of 7.10 out of 255 across 864,526 opaque reference pixels in the initial build. Inspect the actual images as well as the numeric comparison.

An early swap hid the lake figure behind the cabinet. The proof now draws dependents after their current host. Verify that the plant is on the shelf, the figure and radio sit on the cabinet and no previous plant remains. Negative checks reject a floating or overhanging pot. The floor and two walls remain one image with the window. Materials and dimensions are reusable. No separate rooms or exterior have been built.

## Phase 2 backlog (see Phase 3A guide for implemented scope)

1. Inspect the Mel kit on both walls, especially the rotated shelf, carried pieces and posters. Check crops, paint masks on light and dark colours and hand-authored physical envelopes. The turned.png proof tests the cabinet, plant, radio and sofa in a second layout. Extend it to the wall shelf and its dependents. Keep the prototype isolated from player saves. The original frontal room and #95 controls remain operational.
2. The owner asked about future rooms and exterior views. A possible path is separate room-local layouts with shared item definitions and a house overview opening each room. For a cutaway house, specify transforms from each local floor to a common plan plus consistent door, window and wall positions. The current window is baked into the empty background. A connected layout would need modular walls or a matching exterior render. Confirm scope before adding rooms or persisted IDs.
3. Prototype in an isolated Godot scene with disposable state. Inspect [SurfaceGrid](../../scripts/domain/surface_grid.gd) and [RoomView](../../scenes/home/room_view.gd). Reuse placement rules, grid pitch, group actions and inverse input concepts. The current floor magnification and single wall are specific to the frontal room. Define both wall planes, rotation footprints and occlusion before changing any persisted pose. Preserve the original 0.2 path and avoid interpreting legacy cells as compact-room positions.
4. Check 320 × 568, 390 × 844 and desktop with the tray open and closed. Exercise a shelf transfer, moving and storing an occupied cabinet, undo, overlapping selection, cancellation and zoom. Keep touch regions at least 44 CSS px with assisted snapping. Plan save compatibility with the owner before any schema or geometry change. Follow the protected-test and serial Web process for gameplay integration.
5. Keep separate decisions for visual acceptance, physical-device review, licensing, publication and merge. No public preview is needed for an offline study.

Related work includes [#6](https://github.com/Creative-Capivara-Games/cozy-home/issues/6) and [#41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41). Neither issue is closed by these proofs.

## Verification from this study

- A fresh single-branch clone of 5fd18d8 passed the Blender check, reproduced the same numeric dimensions and rendered a new Papel quick proof without any previous project files. The material-only library reopened with 18 marked assets. The validator rejected a 3 cm hover, a 10% sofa stretch, a detached radio and a perspective camera in disposable in-memory tests.
- The v0.2 review checked 30 SVGs and six portraits. The inherited Godot runtime passed 1,477 local assertions and the Web export with Godot 4.7.2. No `art/diorama` paths were found in the PCK. On restricted Linux machines use writable XDG directories, for example `XDG_DATA_HOME="$PWD/.tools/data" XDG_CONFIG_HOME="$PWD/.tools/config" XDG_CACHE_HOME="$PWD/.tools/cache" ./tools/build.sh all`. The editor needs permission to open a local listening socket.
- No runtime code or protected paths changed. The Web CI workflow targets PRs into main. A stacked draft into feat/home-decoration has no Web CI or release gate evidence of its own. The offline check and static proof do not cover interaction, collision, occlusion order, memory, touch or real device performance. No physical phone or commercial approval is recorded.
