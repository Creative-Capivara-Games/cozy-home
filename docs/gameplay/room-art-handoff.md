# Portrait room art · resume here

Work on `art/room-master` from study/home-portrait 52486cd. See [the plan](home-portrait-plan.md), AGENTS.md and both project art skills. Use `git status -sb` first. Preserve uncommitted work, and resume from the last checkpoint. A local incremental bundle in the shared workspace, `Cozy-Home-sala.bundle`, needs origin/main at bcf2d57 or a descendant. In another clone, fetch its branches with `git fetch /workspace/Cozy-Home-sala.bundle 'refs/heads/*:refs/remotes/room-handoff/*'`. Inspect the fetched art/room-master head before creating a local branch.

## Owner direction

Rebuild the room as one original illustrated reference before deriving ceiling, wall and floor. The previous stacked study has a floor break, unrelated trim, disjoint lighting and weak perspective. Avoid generic decoration and disconnected extensions. Keep repeatable production and review instructions in the project. Preserve new work locally in small commits and leave a migration path.

## Constraints and decisions

* Use a single editable vector master. Keep trim, material direction, light, scale and occlusion in registration. Extract approved geometry mechanically. Test the actual phone composition with the sofa, cabinet, current HUD, and seated and standing adults on a separate proof. The evidence and the menu may show furniture. Runtime architecture must remain empty.
* Keep 240 × 180 playable coordinates, 38 units/m, 4× density, window (19,45,46,43), floor y=127, all contact patches, zoom gestures and save versions. Extending artwork does not authorize an expanded playable floor. Wall color remains editable. No new persistence options.
* No new merge, art exposure or preview approval. #85 is already merged and live on main bcf2d57. #86 at 7d6f41c and protected tests #87 at aa3da2a passed CI separately and remain drafts. Cabinet b87bdf4 is local. For combined checks on this branch apply the exact tests with `git diff bcf2d57 aa3da2a -- tests | git apply` on a clean test tree, then reverse only that temporary diff. Keep any new protected test changes separate.

## Checkpoints

1. Recovered prior work and reviewed 52486cd. The previous ceiling and foreground came from independent study files. Next author and inspect a full-height furnished reference before exporting any layer. No change to the published game.
