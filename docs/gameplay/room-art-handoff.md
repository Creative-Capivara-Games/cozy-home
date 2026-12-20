# Portrait room art · resume here

**Remote recovery.** Use `git fetch origin art/room-master test/home-cabinet` and check out the latest `art/room-master` from [GitHub](https://github.com/Creative-Capivara-Games/cozy-home/tree/art/room-master). A fresh clone can use `git switch --track origin/art/room-master`. This branch contains all prior local runtime and study commits. Protected coverage stays on `test/home-cabinet` (#87). Neither the bundle nor the previous chat is required.

Work on `art/room-master` from study/home-portrait 52486cd. See [the plan](home-portrait-plan.md), AGENTS.md and both project art skills. Use `git status -sb` first. Preserve uncommitted work, and resume from the last checkpoint. A local incremental bundle in the shared workspace, `Cozy-Home-sala.bundle`, needs origin/main at bcf2d57 or a descendant. In another clone, fetch its branches with `git fetch /workspace/Cozy-Home-sala.bundle 'refs/heads/*:refs/remotes/room-handoff/*'`. Inspect the fetched art/room-master head before creating a local branch.

## Owner direction

Rebuild the room as one original illustrated reference before deriving ceiling, wall and floor. The previous stacked study has a floor break, unrelated trim, disjoint lighting and weak perspective. Avoid generic decoration and disconnected extensions. Keep repeatable production and review instructions in the project. Preserve new work locally in small commits and leave a migration path.

## Constraints and decisions

* Use a single editable vector master. Keep trim, material direction, light, scale and occlusion in registration. Extract approved geometry mechanically. Test the actual phone composition with the sofa, cabinet, current HUD, and seated and standing adults on a separate proof. The evidence and the menu may show furniture. Runtime architecture must remain empty.
* Keep 240 × 180 playable coordinates, 38 units/m, 4× density, window (19,45,46,43), floor y=127, all contact patches, zoom gestures and save versions. Extending artwork does not authorize an expanded playable floor. Wall color remains editable. No new persistence options.
* Owner requested remote checkpoints, including draft assets, on the public repository. No new merge or Firebase preview approval. #85 is already merged and live on main bcf2d57. #86 at 7d6f41c and protected tests #87 at aa3da2a passed CI separately and remain drafts. Cabinet b87bdf4 is included on this remote branch, pending integration into #86. For combined checks on this branch apply the exact tests with `git diff bcf2d57 aa3da2a -- tests | git apply` on a clean test tree, then reverse only that temporary diff. Keep any new protected test changes separate.

## Checkpoints

1. Recovered prior work and reviewed 52486cd. The previous ceiling and foreground came from independent study files. Next author and inspect a full-height furnished reference before exporting any layer. No change to the published game.
2. Created and inspected [the furnished master](../../art/room/portrait.svg) before cutting any textures. ViewBox 0 −220 240 620, playable origin at room y=0. Floor and ceiling boards project to (120,80). Original Codex-authored editable SVG, upper-left window light, yellow ipê outside, a repeated flower on the enamel pendant, cabinet and woven rug. The bottom of the playable floor at 180 is deliberately inside the planks. The carpet and fringe start beyond it. The last group is for furnished proofs and menu only. Next derive layers, register hashes, replace the independent study pieces and inspect the actual phone camera. This is a draft.
3. Runtime now uses ceiling.svg, wall_mask.svg, wall.svg and floor.svg derived from e10842d. One continuous floor texture covers y=127 through 400. The old independent study layers have been retired. The study uses the normal room renderer. Use 52486cd only to inspect the previous baseline. Menu art is the center crop of the same master. Technical review passed for 26 assets. Next verify the actual rendering and adapt protected coverage in a separate branch for the full-depth floor texture and the new ceiling replacing the paper. Do not merge this checkpoint on its own.
