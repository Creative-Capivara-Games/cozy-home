# Vila do Ipê · Portrait living room plan and progress

**Placement review** — The owner selected **20% perspective** and a **20 cm grid**. Use the [open floor, captures and audio diagnostic](https://github.com/Creative-Capivara-Games/cozy-home/tree/2eb6177f93d6f525edf97d9d28493ca4c0617d76/experiments/home/grid) at 2eb6177 on `study/surface-grids`. The prototype extends the visible floor independently of the live game and #89. The comparison controls are study-only. The runtime branch `feat/home-grid` (837b846) integrates this model with #89. See [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90) for the protected tests and [#91](https://github.com/Creative-Capivara-Games/cozy-home/pull/91) for combined validation only.

**Status** — [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90) landed in [main](https://cozy-home-b3df0.web.app/build-info.json) at 87d1b37. The [grid preview](https://cozy-home-b3df0--pr-92-uqahxuyh.web.app/) for [#92](https://github.com/Creative-Capivara-Games/cozy-home/pull/92) at 837b846 is temporary. Its scheduled expiry is 2026-12-30 18:53:01 UTC. Production retains the previous interface and placement model.

## Resume here

For #41 read [checkpoint 45](room-art-handoff.md#placement-checkpoint-45), entry 48 and the [approved decoration batch](home-decoration/README.md) first. The global color tab and placed-item tray described in older studies are superseded.

1. Check `git status -sb`, #41, main, #92 and [live build identity](https://cozy-home-b3df0.web.app/build-info.json). Preserve local work. Read AGENTS.md, README.md, docs/IMPLEMENTATION_RUNBOOK.md, docs/V02_DIRECTION.md and tests/web/README.md at the target revision.
2. Use #92 at `837b846` as the implementation reference. Keep new work separate from the ready-for-review branch to avoid automatic publication. Keep protected test changes separate. See [checkpoint 44](room-art-handoff.md#placement-checkpoint-44) for CI, preview expiry and the outstanding physical review.
3. Keep this file as the handoff. For each work session update the checklist, next step, outstanding decisions and append a row with evidence. Distinguish local, PR, merged, deployed and device-accepted states. Never infer approval from a passing test. Keep technical documentation in English and player-facing text in Brazilian Portuguese.
4. Preserve the approved room, support furniture, 240 × 180 placement bounds and v1–v4 saves. Do not create worktrees, merge changes or republish without explicit owner authorization.

## Baseline verified against the live version

[PR #84](https://github.com/Creative-Capivara-Games/cozy-home/pull/84) · [source 48a84b2](https://github.com/Creative-Capivara-Games/cozy-home/tree/48a84b2abbfcccebf50da0a1ef59d3aed0e9297d) · [Web run 50628318850, attempt 1](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50628318850) · content checksum `000c8451114ae8408c19511a13c59efe3f562b7be6ec9f1c4221fb217121102e`.

- [v0.2 direction](https://github.com/Creative-Capivara-Games/cozy-home/blob/48a84b2/docs/V02_DIRECTION.md) defines a frontal illustrated room, 38 units per metre and 4× art. Keep the 68 × 34 sofa (about 1.79 m wide), 65-unit adult reference, window at (19,45) and original shelf pivot at (184,62) for legacy layouts. Depth moves contact points. It does not resize individual objects.
- `content/first_slice.tres` defines a 240 × 180 room. Floor starts at y=127 and spans 53 units. Its support rectangle is (3,131,234,49). Valid anchors depend on item footprints, occupied space and input access.
- `scripts/domain/room_camera.gd` fits the whole room at 1× and supports up to 2.5×. `scenes/home/room_view.gd` draws the wall mask, wall and floor inside the same bounds. Zoom enlarges furniture and crops sides. It adds no legal placements.

| Phone field | Original room at 1× | Original room at 1.35× | Sofa width at 1× → 1.35× |
| --- | --- | --- | --- |
| 320 × 568 | 240 px tall (42%) | 324 px (57%) | 91 → 122 px |
| 390 × 844 | 293 px tall (35%) | 395 px (47%) | 111 → 149 px |

These are ideal full-width projections before UI and safe areas. Room height equals field width × 180/240 × zoom. At 1.35× about 74% of the width remains visible. Filling 390 × 844 by zoom alone would require about 2.89× and hide about 65% of the width. Measure actual drawn bounds separately.

## Approved direction and experimental values

Owner approved the combination of continuous art, a full overview, closer editing and more usable floor while retaining physical scale. Zoom 1.35× and 40 extra units are study values. Keep the focus on one room. Further finishes, stories and room expansion remain future work.

The companion offline study `sala.html` uses #84 SVG layers, sample placements and schematic extensions. It omits HUD and collision logic. The second plant marks a possible placement, with no inventory change implied.

| Study | What the player sees | Decision |
| --- | --- | --- |
| A · Encaixe atual | Entire room at 1×, centered in a portrait field | Reference for fit, not a screenshot |
| B · Arte contínua | Ceiling, pendant light, floor and foreground rug continue to both screen edges. Keep the full room visible. | Recommended opening view. Give the top and bottom a purpose without making scenery look like empty drop targets. |
| C · Decorar | Try 1.35× around the selected item. Pan to either edge and return to the full view in one action. | Optional edit framing. Preserve manual zoom and focus. Avoid forced motion, clipped targets and camera jumps under a finger. |
| D · Piso maior | Extend the floor toward the viewer by 40 units with the wall and furniture unchanged. Compare a second row of objects with the current layout. | Preferred experiment for real capacity. Requires explicit geometry and persistence review. |

D adds about 1.05 m of illustrated floor at the current scale. The nominal depth grows from 53 to 93 (+75%). That is not a claim about usable placements. Measure valid sofa, lamp and plant anchors independently with the tray open and closed. Check that front objects do not hide the ones behind. If the extra depth feels empty, test a smaller extension. A lower-risk alternative for personal expression is choosing a rug pattern or curtain color. These require separate art and save review and add no floor capacity.

## Furniture in inventory · owner requirements

All owned furniture belongs to inventory, including the formerly fixed shelf. The player places, repositions and stores it freely within compatible areas. Do not require preset slots. Furniture can itself provide support for compatible decorations. Begin with a wall shelf and a freestanding cabinet. A placement uses an owned item once. Moving or storing it must never grant another copy.

| Item | Placement | What it supports in the study |
| --- | --- | --- |
| Shelf | Wall, clear of protected features | Plant and lake miniature |
| Cabinet | Floor | Plant and lake miniature on top |
| Plant | Floor or compatible top | Nothing |
| Lake miniature | Compatible top after earning it | Nothing |

The inventory requirement also covers existing movable furniture. Keep the sofa and floor lamp on the floor and the poster on the wall. Preserve progression. The owner approved one cabinet in the inventory of every new and returning player. The existing shelf starts mounted. The lake miniature still requires its activity reward.

### Approved interaction direction · offline study moveis.html

- Under [entry 48](home-decoration/README.md), select stored items in the tray and placed items in the room. Show compatible destinations during placement. In the game support direct selection, tap placement and dragging with equivalent mouse behavior. Keep the support selectable when an ornament covers it.
- Decorations follow their support with the same relative offsets. Moving one decoration separately can transfer it between compatible supports. Initially limit nesting to a single layer of objects on furniture.
- Check the entire group before committing a move. Include support footprint, edges, clearance, neighboring items and protected features. Reject an invalid move with a reason and preserve the prior layout. Guide the player toward available positions without relying on color alone.
- Approved storage rule for a loaded piece — list the affected objects and request confirmation before returning all to inventory. Cancel leaves everything intact. Undo in the study illustrates recoverability. Keep both operations atomic and prevent undo from rolling back unrelated rewards or edits.
- The standalone study uses a simplified room crop, schematic cabinet and broad target bands. It supports tap placement, group movement, transfer, storage and undo in memory. It does not model Godot input, precise collision geometry, acquisition, actual saves or final art.

### Engineering handoff · historical baseline and design rationale

At 48a84b2, `content/first_slice.tres` lists `fixed_shelf` among starters and fixed fixtures. Its `shelf` surface uses a room-space region (161,62,46,8) with 42 units of support. The plant already accepts floor and shelf. The lake miniature accepts shelf. `scripts/domain/save_state.gd` rejects fixed-item placements and expects a room-defined surface ID. Adding an inventory button alone cannot move the support.

1. Separate the owned furniture item, its wall/floor placement and its local support areas. Retain stable item IDs. Resolve each support from its owner and local geometry. Bind a decoration to an unambiguous owner and support with local coordinates. Avoid cycles, duplicates and orphan references. Recompute dynamic landmarks and guides when the shelf moves so its old location is free.
2. Preserve the previous shelf position and contents for v1–v3 profiles. Distinguish a legacy implicit shelf from a deliberately stored shelf. Keep the original normalized mapping when resolving legacy decorations. Define the default shelf state for new profiles separately. Test absent, empty and occupied shelves, old floor positions, malformed references, rewards and color overrides. Do not silently drop invalid items.
3. Validate all affected placements together and save them in one revision. Test preview, cancel, failed writes, stale revisions, two tabs, backup recovery and reload. Require no partial updates or duplicated rewards. Agree the compatibility strategy before changing any schema or coordinates.
4. Compare the live placement resolver, surface and item definitions, room camera, drawing order, inventory and input handlers. Prototype the shelf first, then demonstrate reuse with the cabinet. Keep protected test changes separate according to AGENTS.md.

## Godot study · run independently

From the project root after import, run `.tools/godot/godot --path . res://experiments/home/shelf_preview.tscn` in a graphical environment. Tap the wall or drag the shelf to move it with its plant and miniature. The cross indicates an invalid location. Releasing on an invalid target or canceling restores the last confirmed position. The scene uses an isolated sample and never loads the player profile. It does not change the game entry scene or enable shelf movement in the published build.

`FurnitureLayout.preview_move` returns a room projection for the candidate or null on failure. The authored shelf fixture binds the wall mount and shelf surface. Only the pivot, landmark and surface resources need to move. The child records use the same saved fractions. The runtime now also uses the projection for save validation and display. Check sibling clearance and access to covered supports again when adding the cabinet. The initial study preserves the relative arrangement of existing children.

## Surface grid in Home · v5 decision

The local candidate keeps the 240 × 180 catalog unchanged. A separate 240 × 254 camera frame covers the projected foreground. Grid destinations use integer `column` and `row` offsets in units of 10 cm, indexed by item ID in `grid` alongside `surface_id`. The wall and floor advance by two units, the supports by one. Floor projection scales the sofa from 0.90× to 1.08×. The 20% setting is fixed.

A valid first grid move writes v5 in the existing revision-checked transaction. The moved item leaves legacy `placements` or `furniture`. Other entries retain their original meaning. An untouched support and its children keep their original anchors. Opening, previewing, canceling, rotating or rejecting a move does not write. Undo never downgrades a migrated profile. Before distribution, verify both primary and backup slots on a physical phone and retain a compatible build for v5 players.

## Shelf in Home · v4 decision

The owner explicitly authorized v4 on the first successful move or storage of a support. Prior builds cannot open v4. Reading an old profile writes nothing. New profiles start in v3 with the existing shelf mounted at (184,62). An ordinary mutation on a legacy profile follows the existing v3 path. An invalid or unchanged shelf position leaves both slots untouched.

- A v4 `furniture` dictionary maps each changed fixture ID to either a mounted pose (surface_id, x and y on the mount) or an explicit stored flag. Missing overrides mean the authored initial state, mounted for the shelf and stored for the cabinet. Decorations keep their prior shelf-local fractions. A stored shelf supplies no surface, landmark or hit target.
- Tap the board and then tap a wall destination, or drag the shelf. The shelf remains owned while mounted. In keeping with the existing tray, the inventory lists available items. Select the shelf to store it. Occupied storage lists the contents and requires a second action. The entire group returns in one write. Select the shelf from inventory to mount it again.
- One-step undo applies to the most recent support mutation in the active session. It writes a new revision through the same compare-and-swap path. A later save or reload invalidates it. Undo and confirmed reset after a v4 change keep v4 so the newer backup cannot strand the profile.
- For combined testing apply only the companion cabinet test diff over the runtime after #85. Reverse that temporary diff before committing runtime changes. Focused scenarios include `occupied shelf`, `a plant transfers`, `last object` and `small placed reward`. Test both branches independently.

## Cabinet in Home · implementation

The cabinet is a floor-mounted fixture, 50 × 36 room units (1.32 × 0.95 m). The top is a distinct surface named `cabinet_top` of type `shelf`. Its 44-unit contact region accepts the plant and the earned miniature. The authored origin is a reference for translating the top. It never occupies space before placement.

- The tray derives the unplaced starter from `RoomFixture.starts_stored`. The first valid placement adds one ID and its pose to the same v4 transaction. Legacy starter lists, ordinary v3 writes and backups keep their existing contract. A stored or unplaced support has no active surface, hit target or obstacle.
- Resolve all poses before testing groups against each other. Reject invalid mounts, overlapping siblings, blocked landmarks and orphaned decorations. A child keeps its local fractions as the furniture moves. A transfer changes the child's surface ID and coordinates in one revision. Use the board or door to select the support independently.
- Validate the reference plate with `node .agents/skills/cozy-art-review/scripts/review.mjs`. The illustration is a technical draft. Approval of the final art and review on a physical phone are pending.

## Portrait comparison · furnished room

Use the project Godot version after import. Open `experiments/home/portrait_study.tscn` directly with a portrait window. The sample uses Home with the same sofa, floor lamp, cabinet, plant and shelf in each view. Its repository reads and writes only its own memory. Restarting resets the session. The Web preset still selects the normal game shell.

- Default B uses the real room renderer. The full-height original covers y=−220 through 400. The continuous floor begins at y=127, passes through y=180 and carries the rug beyond the placement area. Only the original 53 units of depth are playable.
- Append `-- --closer` to the launch command for 1.35×. Historical comparison A is available at 52486cd. Use the existing zoom controls and pan gestures. **Ver sala** shows the whole room and **Editar sala** restores the chosen edit view. Additional launch options are `--overview`, `--closed` and `--paint`. This comparison leaves the game's startup camera unchanged.
- Run the measurement script without study options. It samples the center of each cell in a 5 × 5 grid over six legal anchor regions and a 3 × 3 grid over each landmark. It counts visible positions before panning. Existing objects may already occupy those positions. In paint mode it measures visibility above the panel only.

```sh
.tools/godot/godot --path . --resolution 390x844 res://experiments/home/portrait_study.tscn
.tools/godot/godot --headless --path . --script res://experiments/home/measure_portrait.gd
```

| Portrait field | Fitted room height | Paint mode top edge | 1.35× height | Horizontal crop on each side |
| --- | ---: | ---: | ---: | ---: |
| 320 × 568 | 240 | 157.6 | 324 | 56 |
| 390 × 844 | 292.5 | 275.75 | 394.9 | 68.25 |
| 405 × 720 inside 1280 × 720 | 303.75 | 200.25 | 410.1 | 70.9 |

Measurements in projected CSS pixels from the native scene. All three fields exposed 150/150 sample points at fit with the tray open, tray closed, overview and paint. At 1.35× the centered view exposed 17/25 sofa, 21/25 lamp, 21/25 floor plant and 25/25 for each of shelf plant, cabinet plant and cabinet miniature. Shelf visibility was 9/9. Window visibility fell from 9/9 to 6/9. Keep close framing optional and retain one-action overview. Review edge reach on a phone before promoting a camera change.

## Delivery checklist

- [x] Record owner approval of [per-piece decoration, filtered tray and floor scale](home-decoration/README.md) with the five boards and offline prototype.
- [ ] Implement tap selection without interrupting drags, then individual color preview, apply, cancel and original finish. Start with sofa and wall.
- [ ] Review four new paint regions, compatibility and color retention through storage, replacement and reload.
- [ ] Show only stored items. Verify empty tray, obscured targets, group confirmation, undo and write failure.
- [ ] Test 14 × 80 cm floorboards at three depths without changing projection or snapping. Review on a real phone.

- [x] Merge only #90 after approval, update the implementation baseline, validate #92 and verify the authorized three-day preview over HTTPS.

- [x] Verify 35 desktop and 50 mobile cases and the release gate on each draft at the exact tested commit.
- [x] Push separate runtime, protected, combined and handoff branches. Verify that the combined files match both source branches.
- [x] Validate the protected tests on main and measure the drag and mute controls separately on the local combined build.
- [ ] Check audio and thumb reach on a phone running a verified grid build. Record the exact build, device, browser, display mode and result.

- [x] Prototype a thumb-reachable Home action bar and combined furniture and color tray in an isolated browser study.
- [x] Record owner approval of design 784fc5a and authorization to begin implementation.
- [x] Implement the approved controls and check interactions in Godot and Web.
- [x] Merge the authorized protected tests in #88 and open #89 on the updated baseline.
- [x] Verify main deployment and the independent Web checks for #89.
- [x] Obtain owner authorization for the public #89 preview.
- [x] Verify the #89 preview against the fresh CI artifact and HTTPS checks.
- [ ] Check thumb reach, rug clearance and tray navigation on a physical phone.

- [x] Confirm the published commit, current direction, issue scope, projection and placement model.
- [x] Compare A–D in an isolated study. Check both phone proportions and controls in Chromium.
- [x] Record owner approval of B/C/D and the inventory and support requirements.
- [x] Demonstrate inventory and group moves in a standalone study.
- [x] Verify occupied shelf load fixtures for v1, v2 and v3 and movement in an isolated Godot scene.
- [x] Cover v1–v3 opening, v4 opt-in movement, confirmed storage, reload, invalid poses, stale writes, remount, undo and reset.
- [x] Integrate shelf movement, inventory return and remounting in Home.
- [x] Verify independent CI for both shelf drafts and check the combined occupied shelf scenario locally.
- [x] Obtain approval for #85, integrate the tests and update #86.
- [x] Verify combined shelf CI on #86 at 7d6f41c.
- [x] Owner approved a stored cabinet for new and existing saves without rearranging the room.
- [x] Implement the cabinet locally and verify empty and occupied movement, transfers and group validation with the protected test diff.
- [x] Integrate #87 and sync the room candidate with main.
- [x] Confirm the #86 preview identity and merge into main.
- [x] Verify the main release gate, Firebase Hosting, live identity and HTTPS results.
- [ ] Confirm retirement of the #86 preview channel. The close workflow failed to start and the preview was still accessible after HTTPS validation.
- [x] Record owner visual approval of the furnished portrait room and its four architectural layers.
- [ ] Review remaining assets and commercial rights separately.
- [x] Compare the same furnished Home locally in baseline, edit, closer, overview, paint and closed-tray states at three sizes. Record visible sample points and landmarks.
- [ ] Recheck the final approved candidate on a real phone and measure usable capacity after obstacle rejection.
- [x] Prototype B and optional C in an isolated scene with a retractable tray, uniformly scaled ceiling and foreground, and the original placement bounds.
- [x] Inspect the fitted room with real controls and measure the close crop. Keep the 1× default.
- [ ] Obtain owner feedback on the rug and lower controls on a real phone.
- [ ] Before D, approve geometry and save handling separately. Changing the normalization height would silently move old items. Compare retaining the original surface mapping with an extension against explicit coordinate conversion. Prove old world positions, boundary placements and cross-boundary moves before choosing. Preserve existing IDs, colors, v1/v2/v3 loads, IndexedDB revisions, backups and conflict recovery. No write on preview or cancel.
- [ ] Verify 320 × 568, 390 × 844, desktop 1280 × 720, browser chrome changes, safe areas and landscape prompt. Require ≥44 CSS px touch targets, mouse and touch parity, pan, pinch, edge drops, cancel, reload and recovery. Check a real phone with a furnished save. Test whether someone can place and retrieve an item without guessing which floor is usable.
- [ ] Follow the current runbook including separate protected-test review, art review when applicable, native tests, export, artifact identity and complete sequential desktop/mobile validation. Keep one worker, 60-second scenarios and 15-minute jobs. Record candidate, evidence, exceptions, human review and deployment separately. No publishing or commits without authorization.

## Progress log

| Checkpoint | Completed and evidence | Open / next |
| --- | --- | --- |
| 01 · Discovery | Matched live build-info.json to main at 48a84b2. Reviewed #41, v0.2 direction, camera, room layers and surfaces. | Local 2718cd4 is historical. Recheck source before implementation. |
| 02 · Study | Offline sala.html compared four modes at two simulated phone sizes in two browser widths. Chromium smoke checks covered mode switching, layer counts and page width. No game tests or physical-device checks in this planning pass. | Owner review of B/C/D, then baseline measurements. No runtime changes. |
| 03 · Owner decision | Approved continuous art, full overview, closer editing and deeper floor exploration. Requested movable inventory furniture and decoration support for shelves and cabinets. | Preserve proportions and free positioning within valid regions. No fixed wall shelf requirement going forward. |
| 04 · Inventory study | Offline moveis.html passed Chromium touch checks at 320, 390 and 1100 px widths. Tested shelf movement with miniature, invalid group rejection, transfer to cabinet, storage confirmation and undo. | Capture actual #84 or newer baseline and legacy saves, then resolve architecture. Game remains unchanged. |
| 05 · Execution authorized | Owner approved the furniture study, requested a commit and authorized starting execution. Checked out the verified #84 main baseline on a dedicated feature branch. | Start with the shelf support model and save compatibility. No merge or deployment authorized. |
| 06 · Native study | 8d205c9 adds a read-only room projection and a standalone Godot scene. [Test draft #85](https://github.com/Creative-Capivara-Games/cozy-home/pull/85) at 2cd36f0 passed 1,060 checks alone and 1,085 with this implementation using `./tools/build.sh test`. The combined check applied only the protected test diff temporarily. | Review the isolated PRs. Gameplay, persistent moves, cabinet, inventory and room expansion remain pending. |
| 07 · Shelf integration | Owner approved conditional v4. Runtime f4189c2 plus protected tests 3bfe281 passed 1,139 native checks, Web export, four artifact tests and desktop/mobile movement and reload with real IndexedDB. | Separate drafts #85 and #86. Check head CI and real phone behavior before acceptance. |
| 08 · Resumed validation | Main and live match 48a84b2, run 50628318850. [#85 at 3bfe281](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50632458804) passed 34 desktop and 49 mobile cases. [#86 at 817bba5](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50632683742) passed 33 desktop and 48 mobile cases. With the two #85 test files temporarily applied to #86, `./tools/build.sh all` passed 1,139 native checks and exported Web. All four artifact checks and both occupied shelf browser cases passed. The temporary diff was reversed. | Both PRs remain drafts. Combined CI, merge approval, cabinet acquisition, physical device review and publication remain open. |
| 09 · Approved shelf baseline | Owner approved merging #85 and supplying one cabinet to new and returning players. [Run 50636073471](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50636073471) passed through the Web gate. Verified bcf2d57 against the protected tree and synced #86 at 7d6f41c. | [Combined shelf CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50637470668) started. Check Hosting separately. No runtime merge. |
| 10 · Shelf verified | Web CI passed for #86 at 7d6f41c and [main bcf2d57](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50637415964). [Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50638607463) passed publication and HTTPS checks. Live build-info matched main run 50637415964, attempt 1, checksum 110bfd934d23e0773fa68aeed82dc9d930cc09e0513f42d0782510a8998c4e8a. | Only tests landed. No shelf or cabinet movement in live. |
| 11 · Local cabinet | [Protected #87](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50637673100) passed CI independently. Local aa3da2a on main passed 1,060 checks and the furnished browser case in both projects. Applied its exact diff temporarily over b87bdf4. Fixed a one-frame 630 px feedback panel blocking rapid input. `./tools/build.sh all` passed 1,159 checks and exported Web. Four artifact checks passed. One worker ran desktop (35 passed, 15 project skips, 5.1 min) then mobile (50 passed, 8.4 min). Reversed the temporary diff. | Combined checks are local, without a Hosting identity. Await separate approvals. No physical review. |
| 12 · Isolated comparison | Local study/home-portrait includes the separate paint icon fix 6815059 and the illustrative camera study. 27 SVGs passed technical review. In an isolated export with the study as its entry point, captured six states at 320 × 568, 390 × 844 and desktop 1280 × 720. Rechecked the selected paint icon on all three. Native measurements above reproduced the 1.35× crop. | At this zoom the bottom controls can cover some floor and part of the window is cropped. Keep the full view available. Neither study art nor extra floor geometry has shipped. |
| 13 · Single portrait master | [Handoff and captures](room-art-handoff.md). Runtime 9879f94 includes the cabinet, the full-height master and configurable architectural colors. Godot passed 1,160 checks with protected head 901fd4f. The Web export and four artifact tests passed. Furnished saves resumed at three sizes with the stock shell. | Check both serial projects, then seek owner review. The portrait runtime is on art/room-master, separate from #86. |
| 14 · Integrated portrait candidate | Runtime 9879f94 with #87 d330c42 passed all 35 applicable desktop and 50 mobile cases locally on one verified export. [Independent #87 CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50663536141) also passed. The temporary test diff was removed. | [Resume from checkpoint 10](room-art-handoff.md#checkpoints). Owner review, integration approval, combined CI, physical acceptance and publication are separate. |
| 15 · Room visuals approved | Owner approved the portrait room shown at 9879f94. Master and four in-game architectural layers marked approved in the manifest. | [Resume at checkpoint 11](room-art-handoff.md#checkpoints). Physical-phone review, rights, merge and publication remain separate decisions. |
| 16 · Firebase authorization | Owner authorized the protected integration and Firebase publication. Merged #87 at 8344223 and verified its tree against d330c42. | Check #86 on its own preview channel. Keep physical acceptance and the final merge separate. |
| 17 · Main integrated | Verified both merges and main cc8f179. [CI 50674530944](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944) started. | Follow automatic Hosting through HTTPS validation. |
| 18 · Preview cleanup | [Close workflow](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530927) failed before jobs started. Preview returned HTTP 200 for 9f4ff72 on 2026-12-20 at 20:19 UTC. | Recheck after the live rollout. No manual deletion or republish authorized. |
| 19 · Main artifact | [Build](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944/job/156365942542) passed 1,160 native checks and four artifact tests. Desktop passed 35 applicable scenarios. The full checksum is in handoff checkpoint 16. | Verify mobile, the release gate and Hosting against that content. |
| 20 · CI passed | [50674530944](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944) passed build, desktop, 50 mobile scenarios and the release gate. | Automatic [Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857) selected the main artifact. |
| 21 · Published | [Publish job](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857/job/156369880719) matched the CI manifest. The [live identity](https://cozy-home-b3df0.web.app/build-info.json) showed cc8f179, 50674530944, attempt 1. | HTTPS verification follows. Preview cleanup remains separate. |
| 22 · HTTPS verified | [Hosting 50675768857](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857) succeeded with eight HTTPS checks. Reconfirmed live cc8f179 and the content checksum after completion. | Preview still returned HTTP 200 on 2026-12-20 at 20:29 UTC. See handoff checkpoints 15 and 19. Await further direction. |
| 23 · Home UI proposal | [Desktop comparison](../../experiments/home/ui-review/overview.png) and [small phone paint state](../../experiments/home/ui-review/compact.png). Offline prototype checked in Chromium at five phone sizes and 1280 × 720. | Owner review pending. Preserve room geometry, supports, all game actions and v1–v4 saves. No runtime change or release. |
| 24 · Home UI approved | Owner approved the study at 784fc5a and authorized implementation after documentation. Main confirmed at cc8f179. | Start the Godot implementation, isolate protected coverage and verify locally. No merge or publication authorized. |
| 25 · UI study recovered | Rebuilt the approved offline prototype from design/home-ui at 457e4dc. Five touch sizes and desktop passed. Both screenshots matched exactly. [Checkpoint 22](room-art-handoff.md#checkpoints) maps the runtime and test differences. | Implement the resting controls and view transitions from main, then the unified tray. Keep protected coverage separate. Godot integration and device acceptance remain pending. |
| 26 · Illustrated controls in Godot | Runtime 725a932 paired with the protected tests passed 1,237 native checks and exported Web. [#88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88) covers main independently. | Verify smaller screens, fullscreen, desktop and mobile. See guide checkpoint 23. |
| 27 · Home controls verified locally | [Runtime fa6539a](https://github.com/Creative-Capivara-Games/cozy-home/tree/fa6539a) with tests 7c5feda passed 1,237 native checks, Web export, artifact verification and 85 browser scenarios (35 desktop and 50 touch). [Web captures](../../experiments/home/ui-review/README.md) document both phone sizes. [CI 50710637257](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50710637257) passed for #88 against main. | See guide checkpoint 24. Await explicit approval to merge #88. Update the runtime baseline after integration, revalidate and open the runtime draft. Phone review and publication remain pending. |
| 28 · Protected coverage integrated | Owner authorized #88 and automatic main deployment. Main 7614324 matches the tested tree. [Draft #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) at 7703e96 passed local native checks and export. Both CI builds passed. | See guide checkpoint 25. Verify main HTTPS and the draft checks separately. Keep #89 in draft. |
| 29 · Production verified | [Main CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50774420732) passed. [Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50776137883) published 7614324. All eight HTTPS checks passed. | See guide checkpoint 26. The old #86 preview still served 9f4ff72. |
| 30 · UI draft verified | [#89 CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50774640825) passed 1,237 native checks, 35 desktop and 50 mobile scenarios, and the release gate. Hosting skipped publication. | Guide checkpoint 27. Keep #89 in draft pending preview authorization. The phone check and merge need separate review. |
| 31 · Public preview authorized | The owner authorized a preview for #89 at 7703e96. Marked ready for review. [Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50779159465) started. | Guide checkpoint 28. Verify the PR channel, then review on a phone. No merge authorization. |
| 32 · UI preview verified | [Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50779159465) passed on 7703e96. [Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50781230060) published the [PR channel](https://cozy-home-b3df0--pr-89-hv8xz3j1.web.app/), and all eight HTTPS checks passed. Production remains 7614324. | Guide checkpoint 29. Record [phone observations](room-art-handoff.md#physical-phone-review). Keep #89 open pending owner feedback and separate merge authorization. |
| 33 · Placement diagnosis | [Guide checkpoint 30](room-art-handoff.md#checkpoints) records three reproduced cases on 7703e96. The owner requested analysis. | Evaluate the study below before changing production rules. #89 remains separate. |
| 34 · Study approved | Owner approved the proposal. Isolate the Godot prototype on study/surface-grids from main 7614324. | Compare usable placements and depth cues before integrating. No release or merge. |
| 35 · Godot comparison ready | Study 97bdf05 passed 1,160 local native checks. See guide checkpoint 32 for offline evidence. | Compare 10 cm and 20 cm on a physical phone with both scale modes. Review before integration. |
| 36 · Owner review | Approved prototype, 20 cm pitch. Remove the baked rug and extend usable floor. Music stutters while dragging, particularly at 10 cm. | Measure Web audio under load, cache occupancy and validate the enlarged floor before production integration. |
| 37 · Extended floor | Study e69a2a0 has 672 floor cells and no baked rug. Local music probe found zero starved blocks during 120 moves. | Guide checkpoint 34. Listen on a phone, check the front corners and preserve old saves during integration. |
| 38 · Open floor approved, perspective under review | Owner accepted e69a2a0. Guide checkpoint 35 explains depth scaling and the constant grid footprint. | The toggle works but the owner could barely see the change. Evaluate strength before integration. Preserve legacy placements and keep camera zoom independent. |
| 39 · Perspective comparison | Study 2eb6177 exposes fixed scale, 10%, 20% and 30% while preserving each placement. 20% is the trial default. | Guide checkpoint 36. Compare growth during travel, especially at the back. Keep final strength and physical-device audio open. |
| 40 · Perspective selected | The owner chose 20% after comparing the four modes at 2eb6177. Guide checkpoint 37. | Preserve the 28 × 24 floor, 20 cm wall and floor pitch, 10 cm supports and 1.08× foreground cap. Integrate without a strength selector. |
| 41 · Home preview in local checkout | Guide checkpoint 38. Projection, drawing, inventory and pointer previews run in the #89 Home scene under the grid fixture. The default placement path and v1–v4 format remain unchanged. | Obtain the save-format decision before committing new cells. Retain the original floor mapping, add reload, undo and conflict tests, then enable and verify the grid on Web and phone. |
| 42 · Grid active in Home with v5 | Owner authorized incremental v5. Guide checkpoint 39. Combined local candidate 3d6ca30 uses the #89 drawer, approved projection and v1–v4 restoration. | Complete browser and phone acceptance. Keep protected tests separate and avoid publishing the open interface PR. |
| 43 · Desktop coverage and camera checks | Guide checkpoint 40. Local combined candidate dca2298, protected tests 723d7ad. | Complete the mobile suite, repeat the serial gates on one candidate and verify reach, rotation and music on a phone. |
| 44 · Mobile coverage and audio under load | Guide checkpoint 41. Local combined candidate a3cb2e1, protected tests 6c1d8fe. | Profile music on physical hardware, review the serial CI budget, then validate the same candidate through both browser jobs. |
| 45 · Reuse snapped previews during sub-cell motion | Guide checkpoint 42. Local combined candidate 6f0c0f9, protected tests 201b3f0. | Investigate 1,142 missed blocks across cells and verify audio on a phone, run the protected tests on main and the serial desktop and mobile jobs on the same candidate. |
| 46 · Independent and combined validation | [Guide 43](room-art-handoff.md#placement-checkpoint-43). Protected draft [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90) at 201b3f0 and validation-only draft [#91](https://github.com/Creative-Capivara-Games/cozy-home/pull/91) at 6f0c0f9. Both CI runs passed all 85 applicable scenarios and the release gate. | Check audio continuity, mute response, foreground reach and cancellation on a physical phone using an authorized grid build. Keep #90 pending owner review and #91 for validation only. |
| 47 · Authorized grid preview | [Guide 44](room-art-handoff.md#placement-checkpoint-44). Production 87d1b37 after [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90). [#92](https://github.com/Creative-Capivara-Games/cozy-home/pull/92) preview 837b846. Both CI and HTTPS workflows passed. | Record physical phone results on the [preview](https://cozy-home-b3df0--pr-92-uqahxuyh.web.app/). No implementation merge authorized. |
| 48 · Approved decoration plan | [Guide 45](room-art-handoff.md#placement-checkpoint-45) · [Five boards and offline prototype](home-decoration/README.md). Owner approved the design. Local mockup interactions passed at 320 × 568, 390 × 844 and desktop. | Begin with contextual actions and per-piece color, then filter the tray and refine floor scale. Game validation, device review and final art remain open. No new release. |

## Surface grids and depth study

**Superseded comparison at checkpoint 35.** Try 10 cm placement with stronger guides every 20 cm. A regular empty floor fits six sofas with either pitch. At 10 cm it fits sixteen identical cabinets versus twelve at 20 cm because the coarser pitch consumes an extra 10 cm per row. These are hypothetical arrays. The furnished trial uses one of each item. A sofa grows 9.8% between its back and front limits with its world footprint unchanged. Check touch precision and the apparent scale against the room before adopting these settings.

**Current direction.** Apply the approved 20% sofa growth over its full travel. Use 20 cm placement on wall and floor and 10 cm slots on supports. The owner approved the larger floor and rug removal. Keep the ceiling decorative. The isolated study extends the floor to y=247.4 and keeps 1× framing on tall phones. Retain the original 240 × 180 coordinate meaning for v1–v4. Treat production placement, save migration and #89 integration as remaining work. Test sustained music playback under drag load as well as visual performance.

### Integration sequence

1. Start from the current main. Check the status of #89 before touching the Home controls. Reuse the shared tray and gestures when available. Keep the study toolbar isolated.
2. Cover old saves and new placements in the protected test change. Loading, previewing and canceling must preserve v1–v4 positions. Verify old and expanded floor bounds, both front corners, support transfers, undo, reload and revision conflicts. Any persistent format change needs a separate decision.
3. Use the same grid and projection for placement, drawing, contact shadows and touch targets. Validate the game against the protected tests, including mobile rotation and rapid drags with music. Confirm actual phone audio and edge reach. Keep merge and hosting subject to separate authorization.

### Earlier study notes


- Distinguish physical occupancy, support contact, visual bounds and selection geometry. Give each surface its own local origin, cell spacing and reserved cells. Use a wall grid around trim and openings, a depth-aware floor grid, and smaller local divisions on the shelf and cabinet. Child items move with their support. Check vertical clearance and sibling spacing. The floor should reserve the parent footprint once.
- Keep input continuous. For a selected item, derive the same candidate for highlighting, snapping, drop and commit. Exclude its prior occupancy during movement. Mark the footprint and exact conflicts with shape and color. Block an invalid release without a write. Keep partially hidden objects selectable in the room without listing them in the stored-item tray. Check reach at both lower corners and with the tray open.
- Compare a coarse grid with finer subcells to limit wasted strips. A 20 cm module and a 9 × 4 sofa are illustrative, with an assumed 0.8 m depth. The 68 × 34 illustration and 58 × 6 contact strip do not establish that depth. Measure useful arrangements and edge reach with identical inventories before selecting a resolution.
- Compare fixed scale with roughly 10% apparent sofa growth from the backmost to frontmost placement. Preserve dimensions in world space. Project floor cells, anchors, art, contact shadows, support groups and hit regions together. Use the inverse projection for input. Keep camera zoom separate. Sort floor groups by depth with a stable tie break. Test alignment against the floorboards, seated and standing references, and wall-mounted items. Evaluate this as a proposed change to the frontal projection rule, not an approved art direction.
- Loading or canceling must never snap, drop or rewrite an old placement. Keep normalized surface mappings stable. Reconstruct occupancy for old arrangements and allow local recovery where they overlap. Check round trips, invalid previews, reload, group transfers, rotation, pinch, undo and storage conflicts. Validate an isolated study before any runtime or persistence decision.
