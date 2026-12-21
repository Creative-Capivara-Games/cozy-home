# Portrait room art · resume here

**Start from [main](https://github.com/Creative-Capivara-Games/cozy-home/tree/main).** The approved room landed at cc8f179. The protected tests for its new interface landed at 7614324. Continue UI work from [draft #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) on `feat/home-controls-review`. See [the Web captures and original study](../../experiments/home/ui-review/README.md) on design/home-ui. The new controls await integration. Read the latest checkpoint and [the plan](home-portrait-plan.md). Leave the old room branches and overlays retired. Preserve the approved composition, the 240 × 180 placement area, the movable shelf and cabinet, and save compatibility from v1 through v4.

## Owner direction

The owner approved the single original furnished composition and the derived architecture. Preserve its lighting, proportions and perspective. Use the production and review skills for future approved changes. Update this guide and the plan at each milestone. Do not create worktrees, merge changes or publish again without explicit authorization.

## Constraints and decisions

* Use a single editable vector master. Keep trim, material direction, light, scale and occlusion in registration. Extract approved geometry mechanically. Test the actual phone composition with the sofa, cabinet, current HUD, and seated and standing adults on a separate proof. The evidence and the menu may show furniture. Runtime architecture must remain empty.
* Keep 240 × 180 playable coordinates, 38 units/m, 4× density, window (19,45,46,43), floor y=127, all contact patches, zoom gestures and save versions. Extending artwork does not authorize an expanded playable floor. Wall color remains editable. No new persistence options.
* Both integrations are complete. #87 landed at 8344223 and #86 at cc8f179. Keep physical review and commercial rights separate from automated validation and visual approval.

## Reproduce the room

Check the clean main baseline before any newly authorized work. Preserve local modifications. The art checks below are available for future changes.

```sh
git status -sb
git fetch origin main
git log -1 --oneline origin/main
node art/room/derive.mjs
node .agents/skills/cozy-art-review/scripts/review.mjs
```

Edit [portrait.svg](../../art/room/portrait.svg) in room coordinates. Inspect the entire furnished composition first. Keep the mask, architectural ink, ceiling, floor and furnishing proof in their original group order. The top edge of the playable area is at pixel 880 in the 4× master. The principal rays from the boards converge at (120, 80). The window and light are on the left. The rug starts beyond the front limit of the playable floor. There is no cut in the image there.

After an intentional change, run `node art/room/derive.mjs --write`. Inspect the diff before recording any changed SHA-256 in [the manifest](../../assets/art/v02/manifest.json). Keep the two default fill colors in RoomDefinition aligned with the master. Do not paint over the neutral wall mask or bake a furnishing into an architectural layer. The ceiling sheet starts at −220, the wall at 0, and the floor at 127. The 3× menu crop includes the proof. The runtime supplies furniture from the session.

Compare `build/scale.svg` (standing adult and seated adult), `build/cast.svg` and `build/finishes.svg` (default, pale and dark). The extra swatches are design proofs. Only wall and sofa colors are player preferences. Check the lamp and cabinet feet, daylight, silhouette clearance, fringe and HUD at 1× before zooming. For a repeatable in-memory Godot scene, use the [study commands](home-portrait-plan.md#portrait-comparison--furnished-room). The normal exported shell must still start at the menu.

## Browser evidence

These are unedited canvas captures from the local Web export of 9879f94 with the #87 tests temporarily present. The [small phone](../../art/room/proofs/room320.png) and [tall phone](../../art/room/proofs/room390.png) use emulated touch. The [desktop](../../art/room/proofs/room1280.png) uses a mouse. The desktop field is centered at 405 × 720. Its patterned margins are outside the game. No physical device has been tested.

| 320 × 568 | 390 × 844 |
| --- | --- |
| ![Short phone](../../art/room/proofs/room320.png) | ![Tall phone](../../art/room/proofs/room390.png) |

![Desktop](../../art/room/proofs/room1280.png)

The [two earned decorations](../../art/room/proofs/rewards.png) and the [sage wall preview](../../art/room/proofs/wall-preview.png) come from the subsequent desktop run with the revised browser probes. The first uses a 390 × 844 viewport and the second uses 1280 × 720.

The sample resumes a v4 save with a shelf at its initial mount. Sofa and lamp use normalized floor points (0.45, 0.62) and (0.24, 0.70). The cabinet has a floor pivot at (192, 152) and carries the plant at (0.30, 0.50) on cabinet_top. Compare the displayed state with the unchanged save after opening. The gameplay test in #87 also moves the plant from the shelf to the cabinet and checks reload. Avoid testing on a real player profile.

## Integrated validation

Use the integrated checkout as-is. The test patch in earlier checkpoints is already part of main. Follow [cloud development](../CLOUD_DEVELOPMENT.md) and the [Web contract](../../tests/web/README.md) for the pinned browser, OCR and artifact environment. Run desktop then mobile on the same verified build, one worker. The local run identity below is for offline evidence only.

```sh
git diff --exit-code HEAD -- tests
./tools/build.sh all
export WEB_COMMIT=$(git rev-parse HEAD) WEB_RUN_ID=1 WEB_RUN_ATTEMPT=1
node tools/hosting/artifact.mjs prepare
node --test tests/hosting/artifact.test.mjs
node tools/hosting/artifact.mjs verify
timeout 15m npx --no-install playwright test --project desktop
node tools/hosting/artifact.mjs verify
timeout 15m npx --no-install playwright test --project mobile
node tools/hosting/artifact.mjs verify
git diff --exit-code HEAD -- tests
```

## Physical phone review

**Physical evidence pending.** For the new controls use an authorized build whose identity matches the candidate. The [live room](https://cozy-home-b3df0.web.app/) at cc8f179 still uses the earlier controls. Record the URL, commit, run ID, attempt and content checksum from `build-info.json`, the device, OS, browser and display mode. Use a disposable profile. Moving or storing a support upgrades its save to v4 and older builds cannot reopen it.

| Check | Expected result | Observation |
| --- | --- | --- |
| Open Home at 1×. Open Decorar, tap Pronto, then Ver sala and Voltar. | The window and shelf stay in view. Browser chrome and safe areas leave all actions reachable. The boards continue into the rug without a break. | Pending |
| Place a sofa near the front limit and try dropping it well onto the rug. | The last legal placement is reachable. A distant invalid drop leaves the sofa at its saved point. | Pending |
| Place Armário, transfer the plant from the shelf, then move the cabinet. | The plant follows the top. The floor shadow follows the feet. Reload restores the same arrangement. | Pending |
| Store the occupied cabinet. Cancel first, then use Guardar tudo and Desfazer. | Cancel preserves the group. Confirmation returns both pieces once. Undo restores the occupied cabinet. | Pending |
| Pinch, pan, switch to Ver sala and return. Rotate during a drag. | The controls stay fixed, overview fits, editing restores zoom and the interrupted drag does not commit. | Pending |
| In Decorar → Cores, preview and cancel a wall color, then apply and reload. | Only the confirmed color persists. Window, trim, ceiling, floor and furniture keep their colors. | Pending |

Check thumb reach on the outer buttons, view of the rug and clearance above the bottom system gesture. Swipe a tray containing more than five items, then drag one up to the room. Verify that scrolling and placing never trigger one another.

For any failure, record the step, expected and observed behavior, screenshot and reproducibility. Keep the physical assessment separate from the automated results and the approved illustration.

## Checkpoints

1. Recovered prior work and reviewed 52486cd. The previous ceiling and foreground came from independent study files. Next author and inspect a full-height furnished reference before exporting any layer. No change to the published game.
2. Created and inspected [the furnished master](../../art/room/portrait.svg) before cutting any textures. ViewBox 0 −220 240 620, playable origin at room y=0. Floor and ceiling boards project to (120,80). Original Codex-authored editable SVG, upper-left window light, yellow ipê outside, a repeated flower on the enamel pendant, cabinet and woven rug. The bottom of the playable floor at 180 is deliberately inside the planks. The carpet and fringe start beyond it. The last group is for furnished proofs and menu only. Next derive layers, register hashes, replace the independent study pieces and inspect the actual phone camera. This is a draft.
3. Runtime now uses ceiling.svg, wall_mask.svg, wall.svg and floor.svg derived from e10842d. One continuous floor texture covers y=127 through 400. The old independent study layers have been retired. The study uses the normal room renderer. Use 52486cd only to inspect the previous baseline. Menu art is the center crop of the same master. Technical review passed for 26 assets. Next verify the actual rendering and adapt protected coverage in a separate branch for the full-depth floor texture and the new ceiling replacing the paper. Do not merge this checkpoint on its own.
4. Recovered remote befd374 and inspected the master with the two reference adults and cast. Godot 4.7.2 exported Web. The in-memory study measured 25/25 sampled targets per item/surface and 9/9 per landmark in the default views at 320×568, 390×844 and the desktop field 405×720. At 1.35× the sofa drops to 17/25 and the window to 6/9. Keep zoom optional. A local Playwright proof resumed the furnished v4 sample on desktop 1280×720 and both emulated phones with the real HUD, shelf, lamp, sofa, cabinet and plant, without changing the save. Protected changes in [#87](https://github.com/Creative-Capivara-Games/cozy-home/pull/87) at 901fd4f check the new texture extents and visible architecture while retaining the old paper checks on main. Next separate base finishes, ground furniture and validate together.
5. Added separate ceiling and board finishes. The master still owns both solid rectangles. The extractor keeps ink, perspective, light and rug in transparent SVG sheets. Godot draws the solid masks directly using RoomDefinition.ceiling_color and floor_color, avoiding two full-size textures. The existing wall paint still works through the palette. No new saved preferences. Floor shadows follow contact patches and are excluded from architecture. The master and menu use corresponding shadows in the proof group. Inspected build/finishes.svg and the furnished scale study. All 26 SVG checks and 1,160 native checks passed with the #87 diff. Next verify the final Web build.
6. Exported 9879f94 with the exact protected diff from bcf2d57 to 901fd4f. Local `./tools/build.sh all` passed 1,160 checks. The four integrity tests and three new furnished v4 captures passed. The content checksum was `534e2ebd1424228d281602693c263a5ea2fabe715310e9ef232f91f7cdef05e8`. The shadow now meets each floor pivot. The full wall and shelf are visible at fit. The lower controls overlap part of the rug in edit mode. No placement surface was added there. See the captures above. Next record full serial browser results and the separate #87 CI result.
7. Protected head 8600277 replaces 901fd4f for the browser run. The 360×543 failure capture showed the cornice grain at (160, −6) and the plank bevel near (220, 182). The new probes use the solid areas at (80, −7) and (231, 182). At 1.15⁵ zoom one unrelated floor pixel at screen y=407 also matched the plinth. The test now checks a full-width band at the projected seam, at least four rows worth of brown and the original four-pixel tolerance. Both focused projects passed on the same verified Web export. No gameplay or native test changes since 9879f94 plus 901fd4f. Full serial validation restarted with the new browser checks. [Independent protected CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50659922723) is separate.
8. Use [#87 at afb17e4](https://github.com/Creative-Capivara-Games/cozy-home/pull/87) for combined coverage. At 8600277 one desktop test failed when the moving background changed the OCR center for Inventário. The text pixels were identical across both frames. At afb17e4 the camera check reads each button interior independently and also verifies exact pixel equality there. The focused case passed on mouse and touch. The restarted full desktop run passed 35 scenarios with 15 mobile-only skips in 7.7 minutes. Two additional captures are linked above. Mobile and [protected CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50661026558) are pending. Only the Web tests have changed since the native build. Keep the runtime separate from #87.
9. The afb17e4 mobile run passed 47/50. In the lower-floor touch fixture the lamp and sofa occlude the plinth. The two clear intervals in the failure frame were 34 and 60 px wide, each 14 px high. The test now projects those independent bounds and checks each entire visible span. The unobstructed fixture still requires full width. Two fullscreen traces showed the second Inventário tap in the gap at x=297. The test now reads the label inside the button. Protected revision d330c42 passed the focused cases on desktop (3) and mobile (4). [Independent CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50663536141) and full local Web checks restarted. Use this protected revision instead of the superseded ones above.
10. **Integrated checks passed.** The runtime and art are at 9879f94. Later commits contain review evidence and guidance only. Use test/home-cabinet at d330c42 for the companion tests. Its [independent Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50663536141) passed build, 35 desktop cases, 50 mobile cases and the release gate on the protected baseline. That run does not contain the new room.

    Locally the combined candidate passed 26 SVG checks, 1,160 Godot checks, Web export, four artifact tests, 35 desktop cases (15 mobile-only skips, 7.2 min) then 50 mobile cases (12.2 min). The native tests are unchanged from 901fd4f. Only browser checks changed after export. Both projects used one worker, the 60-second case limit and 15-minute job limit. Reverified the same manifest SHA-256 `87bc3a12070bc74c789c08fd514be61259d2b21976f7d79f0b17fed622c28a96` before and after the runs. This was a local artifact with run/attempt 1/1, not a Hosting release. Reversed the exact test patch and verified that the art branch contains no test changes.

    **Next decision.** Review the furnished phone captures, lower controls, swatches and [master](../../art/room/portrait.svg) with the owner. The rug is scenery. Keep the default camera at 1× and the original placement rectangle. Floor and ceiling colors are authorable in Godot. Persisting them as player preferences would require a separate decision. No merge, preview or Firebase publication was authorized. Keep #86 and #87 in draft. After separate approval of #87 and its main-branch delivery, refresh the runtime baseline, coordinate the existing #86 with this art branch and validate the exact integrated head again. Physical-phone acceptance, artwork approval and rights review remain open.
11. **Owner approved the room visuals.** The owner approved the furnished portrait composition shown at runtime 9879f94, with evidence recorded through 36d3475. The manifest records this approval for the master, ceiling, wall mask, wall detail and continuous floor. The separate menu crop and individual furnishing assets retain their previous review status. No artwork, gameplay, placement or save data changed.

    **Next step.** Retain the approved composition and the passing evidence in checkpoint 10. Physical-phone acceptance and commercial rights review are still open. Keep #86 and #87 in draft. Obtain explicit authorization before merging #87 into main, which can trigger a Hosting release. No merge or Firebase publication is authorized by the visual approval.
12. **Integration preflight.** At main bcf2d57, the #87 head d330c42 changes five test files only. Its patch applies cleanly to art/room-master at 2b119fe. The #86 head 7d6f41c is an ancestor of this room branch. The local 9879f94 export and all nine Web file hashes were verified again. The [physical phone checklist](#physical-phone-review) is ready. Before integrating, recheck remote heads, owner authorization and the automatic main Hosting workflow. Track the tests-only release separately from the room preview.

13. **Previous integration.** Integrated [#87](https://github.com/Creative-Capivara-Games/cozy-home/pull/87) at 8344223. Its tree matches d330c42 exactly. Synced the portrait branch with that baseline for [#86](https://github.com/Creative-Capivara-Games/cozy-home/pull/86). Protected files match main and the room runtime matches 9879f94. Run the normal full pipeline without a test overlay. Follow the #86 head through Web CI and Hosting, then check the preview build identity and the physical phone checklist. The main URL serves the test-only release. The new room belongs to the separate preview until physical review and runtime merge approval.

14. **Integrated baseline · 2026-12-20.** Verified [#87](https://github.com/Creative-Capivara-Games/cozy-home/pull/87) at 8344223 and [#86](https://github.com/Creative-Capivara-Games/cozy-home/pull/86) at cc8f179 on main. [Web CI 50674530944](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944) started automatically. The prior live build was 8344223, run 50671526875. No manual publish or rerun requested.

15. **Preview check.** The [verified preview](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50673049682) served PR 86, commit 9f4ff72, run 50671623038, attempt 1. The close event [50674530927](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530927) reported `startup_failure` with no jobs. At 20:19 UTC the channel `pr-86` still served its own build-info.json with HTTP 200. The deployment log lists expiry 2026-12-23 20:01:39 UTC. An expiry setting is not evidence of deletion.

16. **Build and desktop.** [Build job 156365942542](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944/job/156365942542) logged 1,160 native passes and four artifact tests. The tested file manifest SHA-256 for cc8f179 is `dfd733232f5ad5a303d16959d03d7ba93af39f246abbb57cee7e88796f12e442`. [Desktop](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944/job/156366240605) passed 35 applicable scenarios with 15 project skips. Mobile followed on the same artifact.

17. **Main CI passed.** [Mobile](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50674530944/job/156367672719) passed all 50 scenarios. The release gate completed successfully and triggered [Firebase Hosting 50675768857](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857) automatically. The deploy job selected main cc8f179.

18. **Published identity.** [Hosting publish](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857/job/156369880719) verified the same file manifest SHA-256 as the build. On 2026-12-20 at 20:28 UTC [live build-info.json](https://cozy-home-b3df0.web.app/build-info.json) returned HTTP 200 for `cc8f1796afc57fa91bdf73076da300a0758a5295`, run 50674530944, attempt 1, PR null, scene shell. The exported content checksum was `413ee720d5d0ecc7e2395ab431953414ac79152c683097b6e4b2ac32060826ca`. This identifies the versioned content directory. The file manifest in checkpoint 16 also covers build-info.json and the root index. The preview still returned HTTP 200 for 9f4ff72.

19. **Release verified on 2026-12-20.** [Firebase Hosting](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857) completed successfully. All eight [HTTPS checks](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50675768857/job/156370041957) passed against the content checksum in checkpoint 18. A second HTTPS read after completion at 20:29 UTC confirmed [production](https://cozy-home-b3df0.web.app/) still served the expected main commit, run and attempt.

    **Outstanding cleanup.** At the same time the [preview identity](https://cozy-home-b3df0--pr-86-znpckndu.web.app/build-info.json) still returned HTTP 200 for PR 86. The cleanup failure in checkpoint 15 remains unresolved. Recheck the preview when requested or after the scheduled expiry. Do not treat the successful live workflow as preview removal. Do not manually delete, rerun, merge or redeploy without authorization.

    **Next work.** Await the owner's next improvement. Use current main as the code baseline. Documentation checkpoints are on [docs/room-release-86](https://github.com/Creative-Capivara-Games/cozy-home/tree/docs/room-release-86). No runtime, art, test, save, pipeline or hosting changes were made during release verification. Physical-phone acceptance and commercial rights remain separate.

20. **Home controls · initial study.** The [offline mockup](../../experiments/home/ui-review/README.md) on design/home-ui uses the cc8f179 artwork and reference captures. It groups Vila, Decorar and Ver sala below the room, keeps settings at the top right, and shows zoom and a Móveis / Cores tray during editing. The 320 × 568 study uses two rows of colors. Chromium checks covered five touch sizes and desktop. Compare the controls on a phone before implementation. This milestone changes only the design study and handoff documents. No runtime, persistence, pipeline or hosting changes. Checkpoint 19 still applies to production.

21. **Home UI approved.** The owner approved [design 784fc5a](https://github.com/Creative-Capivara-Games/cozy-home/tree/784fc5a/experiments/home/ui-review) and authorized implementation after recording this decision. Start from main cc8f179. Carry the illustrated bottom actions, top-right settings, contextual zoom and unified decoration tray into Godot. Preserve the existing camera, placement, supports, inventory, paint confirmation and persistence semantics. Keep protected tests separate. Physical acceptance, merging and deployment remain separate.

22. **Home UI · reproduced in a second workspace.** Fetched design/home-ui at 457e4dc and verified that its only differences from main cc8f179 are the offline study and handoff files. Live build-info still identified cc8f179, run 50674530944, attempt 1. The #86 preview identity still returned HTTP 200. No deployment or cleanup was attempted.

    Rebuilt the [approved study](../../experiments/home/ui-review/README.md) with its build.mjs and ran check.mjs in Chromium. Touch checks passed at 320 × 568, 360 × 640, 375 × 812, 390 × 844 and 412 × 915. Mouse checks passed at 1280 × 720. Both regenerated PNGs matched the committed files byte for byte. This reproduces the prototype only. Godot integration and physical-device acceptance are pending.

    **Implementation handoff for [#41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41).** Start a runtime branch from current main. Keep the design files as references on design/home-ui. Begin with the resting dock and transitions between the resting room, unobstructed view and editing. Then integrate the shared tray. Check these differences before carrying the prototype interactions into the game.

    * In [DecorationHome](../../scenes/home/decoration_home.gd), the current tray can open by default and lists objects in storage. The study also shows placed items. Select an existing placement by its identity, keep stored items distinct and preserve automatic reward reveal. Check group storage with a plant on each support.
    * [PaintPanel](../../scenes/home/paint_panel.gd) previews one target until explicit confirmation. Keep restore, cancel and confirm reachable. The prototype's in-memory undo and sampled zoom range do not define persistence or camera limits.
    * [The browser helpers](../../tests/web/canvas-input.mjs) read the old header labels and crop the top of the playfield. Stage protected coverage separately for the illustrated bottom controls and top-right settings. Preserve rendered checks against the current main and the matching candidate. Verify touch targets, safe areas, scrolling, zoom, drag cancellation and both painting outcomes in the real game.

23. **Godot integration underway.** The approved dock, Settings shortcut, editor, thumbnail tray and contextual controls are implemented in [feat/home-controls](https://github.com/Creative-Capivara-Games/cozy-home/tree/feat/home-controls) at 725a932. [Protected test draft #88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88) at 26d9619 targets main independently. Both branches started from cc8f179. The temporary combined checkout passed 1,237 native checks, Web export and artifact verification. The earlier 6a87248 browser sample confirmed paint persistence, tray scrolling, placement, camera interaction, rotation cancellation, old sofa recovery and both supports. Check Settings again on 320 px and fullscreen using the larger icon and actual canvas bounds. Complete desktop and mobile validation. No merge, publication or device acceptance.

    **Reproduce locally.** On a clean checkout of the runtime branch, apply only the matching test delta with `git diff cc8f179 origin/test/home-controls -- tests | git apply` for local verification. Never commit that temporary delta on the runtime branch. Keep the approved study and its evidence here.

24. **Illustrated Home controls · local Web candidate.** The [runtime at fa6539a](https://github.com/Creative-Capivara-Games/cozy-home/tree/fa6539ab287fdc62f3cdd3ab578a7084ba2f4252) and [tests at 7c5feda](https://github.com/Creative-Capivara-Games/cozy-home/tree/7c5fedaa56cf436d45a9c432a000ad71195dc7d9) both start from cc8f179. The runtime changes only Home scenes, the Portuguese UI catalog and three illustrated dock icons with provenance. The composition, 240 × 180 surface, camera model, support rules and v1–v4 persistence stay intact.

    The resting dock opens **Vila**, **Decorar** and **Ver sala**. Settings is at the top right. The furniture tray shows both placed and stored items. It distinguishes horizontal scrolling from placement and retracts its controls when they would cover a drop. Zoom remains available during furniture editing. **Pronto** closes the tray. **Cores** keeps explicit paint confirmation. The [six Web captures](../../experiments/home/ui-review/README.md) show the furnished room, tray and green wall preview at 320 × 568 and 390 × 844. On both sizes cancellation restored the original wall and the saved JSON still matched the seeded v4 state.

    **Paired validation.** The test files in the temporary local checkout matched 7c5feda exactly. The art review script passed. `./tools/build.sh all` passed 1,237 native checks and exported Web. `node tools/hosting/artifact.mjs verify` verified local run 3, attempt 1, commit fa6539a, scene shell, PR null. Content checksum `c3d7fdf386d81b13203298286d9d8c6d1c0ea245cdc87902cbcc4bc7bcfabea4`. File manifest SHA-256 `d1cd14d3ce54e792a69f6b1f5056a788bf0bb11b8d9be4a67dc91af951635fe4`. These identifiers refer only to the local export.

    **Browser checks.** `npx playwright test --project=desktop --project=mobile` ran sequentially in 12.3 minutes on the same export with one worker and a 60-second limit per scenario. All 35 desktop and 50 mobile scenarios passed. The 15 touch-only cases skipped on desktop ran on mobile. Coverage included Space during a drag, the lower floor, overflow scrolling, transfers between supports, zoom, rejected fullscreen, rotation, safe insets, reload and save recovery. A wide desktop still frames portrait gameplay. Touch landscape blocks input until the phone returns to portrait. The temporary test delta was removed after verification.

    **Independent CI.** [Web CI 50710637257](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50710637257) for [draft #88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88) passed Build, Desktop, Mobile and the web release check against the previous controls on main. This validates the protected tests independently. The runtime needs its own CI after the protected changes land.

    **Next action.** Wait for owner approval to merge #88. After integration, update the runtime's main baseline, verify the protected diff is empty, repeat mandatory checks and open the runtime draft for #41. Keep physical phone review separate. No merge, deployment or manual deletion was performed. At 01:59 UTC on 2026-12-21 production still returned cc8f179 (run 50674530944, attempt 1) and the old #86 preview still returned HTTP 200 for 9f4ff72. See checkpoints 15 and 19.

25. **Protected coverage integrated and runtime draft opened.** The owner authorized merging [#88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88) and automatic publication of main only. The squash commit [7614324](https://github.com/Creative-Capivara-Games/cozy-home/commit/761432483f956e54b1bcdea47c00a61a9d185ab1) matches the tested tree 7c5feda exactly. Main still uses the previous controls. Follow [main Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50774420732), then Firebase Hosting and the HTTPS checks.

    **Review branch.** Replayed the three Home commits onto 7614324 on `feat/home-controls-review` without rewriting the original branch. [Draft #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) at 7703e969533438311c6936601338f83bd9b14dcb changes 11 runtime files and no protected files. The runtime matches fa6539a. The art check, 1,237 native checks, Web export and local artifact verification passed on the new baseline. Local run 4, attempt 1, yielded the same content checksum as checkpoint 24. Both remote builds passed. Track [independent Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50774640825) for #89. Keep it in draft. No authorization for a public UI preview or merge.
