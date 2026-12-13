# CH-06E — technical integration mapping (proposal only)

CH-10 main baseline `089a7b2b0019fe94306402fcac4cd7c3ba8318a5`. All 14 assets are verified review candidates. No paths, resources, UI, saves or geometry have been changed in the production game.

## Stable identifiers and asset destinations

Proposed destination paths under `assets/art/` **only after promotion approval**; no production directories are created here. Keep existing IDs, legacy internal Nataliana spelling, minigame configs and item ownership/reward semantics.

| Archive asset | Raster | Runtime mapping | Proposed production path |
|---|---:|---|---|
| decoration/room.png | 360×360 | `living_room`: RoomDefinition.background; room_view draws central logical room | rooms/living_room.png |
| decoration/sofa.png | 240×108 | ItemDefinition `sofa`.texture | items/sofa.png |
| decoration/fixed_shelf.png | 92×24 | `fixed_shelf`.texture (fixed, not movable) | items/fixed_shelf.png |
| decoration/plant.png | 76×114 | `plant`.texture | items/plant.png |
| decoration/floor_lamp.png | 56×174 | `floor_lamp`.texture | items/floor_lamp.png |
| decoration/framed_show_poster.png | 58×74 | `framed_show_poster`.texture; existing reward of `davi_show_poster` | items/framed_show_poster.png |
| decoration/vintage_figure.png | 42×28 | `vintage_figure`.texture; existing reward of `nataliana_lake_creature` | items/vintage_figure.png |
| portraits/davi.png | 160×160 | `davi` DialogueLine.portrait; CH-10 setup/closing lines | portraits/davi.png |
| portraits/dona_nataliana.png | 160×160 | `dona_nataliana` DialogueLine.portrait; displayed Dona Natalina | portraits/dona_nataliana.png |
| portraits/roberto.png | 160×160 | `roberto`; reusable portrait after relevant story approval | portraits/roberto.png |
| portraits/tita.png | 160×160 | `tita`; same | portraits/tita.png |
| portraits/dona_bia.png | 160×160 | `dona_bia`; same | portraits/dona_bia.png |
| minigames/davi_poster.png | 288×192 | `davi_show_poster`: PuzzleConfig.image | activities/davi_poster.png |
| minigames/nataliana_room.png | 480×320 | `nataliana_lake_creature`: SearchConfig.background and aligned regions | activities/nataliana_room.png |

The source resourcing points are `content/first_slice.tres`, `content/activities/davi_show_poster.tres`, `content/activities/nataliana_lake_creature.tres`, `scripts/domain/item_definition.gd`, `room_definition.gd`, `dialogue_line.gd`, `scenes/home/room_view.gd` and CH-10 dialogue presenter. The runtime already sets nearest filtering on the room, minigame canvas nodes and portrait TextureRect; production integration must also verify inventory textures and any new viewport extension rendering. Only Davi and Dona Natalina are initially required; three additional portraits are prepared, not new narrative episodes. The 5 fixed bust portraits are not expression variants; older v6 body sprites and framed artwork are historical studies, not additional production assets.

## Geometry conflicts: CH-13 decision required

Raster density proposal 2:1. Current logical size/pivot vs candidate (`raster_size / 2`, `raster_pivot / 2`):

| Item | Current size @ pivot | Candidate size @ pivot |
|---|---|---|
| sofa | 52×27 @ (26,27) | 120×54 @ (60,54) |
| fixed_shelf | 42×15 @ (21,15) | 46×12 @ (23,0) |
| plant | 16×25 @ (8,25) | 38×57 @ (19,57) |
| floor_lamp | 16×41 @ (8,41) | 28×87 @ (14,87) |
| framed_show_poster | 25×33 @ (12,0) | 29×37 @ (14.5,0) |
| vintage_figure | 12×14 @ (6,14) | 21×14 @ (10.5,14) |

Do not silently stretch these textures into the current rectangles (figure aspect 1.50 vs runtime 0.857; shelf 3.83 vs runtime 2.80). Do not silently change the placement footprints, room bounds, anchors, surface IDs or saved normalized coordinates. Full-footprint legal placement currently uses the 180×180 logical room; the candidate sofa alone narrows legal floor x anchors from 26–154 to 60–120. Combined with the horizon change, the legal floor anchor area for the sofa would decrease from 128×65=8,320 to 60×53=3,180 logical units² (~38% of current), without further UI constraints. Saved placements that passed the old footprint check may fail the candidate footprint and be hidden/unplaced in the current presentation even though saved bytes and ownership remain intact. Preserve legal placement coverage and devise explicit compatibility handling before any geometry change.

- Current logical horizon 115 (raster reference y=230); candidate 127 (y=254) changes floor depth 65→53 and the meaning of normalized surface coordinates. Art-only stretching does not solve it. Retain the 180×180 coordinate contract; candidate art density is not authorization to expand or shift it.
- Fixed shelf current surface Rect2(120,80,42,8); the candidate preview draws a shelf at x=131–177, y=62–74 with top pivot (154,62). Current shelf anchor formula uses support end plus item height; naïve candidate pivot use misaligns the support. A coherent shelf anchor/support region and compatibility must be approved.
- Current room renderer shows procedural edge-to-edge continuation around the logical square and would draw the room PNG only in the central bounds. Reconcile wall/floor continuation, horizon, portrait/landscape cropping, landmark visibility, touch offsets/HUD occlusion and inventory without altering gameplay geometry here.
- Candidate palette has 160 unique colors (v6 88 + 72), not the earlier art bible 24–48 direction or A.9's 42. It is internally consistent, not a frozen palette or hand-authored native pixel grid. No quantization/recoloring is approved.
- Portrait preview captions derive from internal IDs and show historical "Dona Nataliana". Do not rename the technical ID or alter the immutable package; player-facing label remains Dona Natalina. The current artwork's Davi is curly-haired whereas the older character prose describes shaved hair; reconcile art reference/version and text intentionally, no silent edits.

## Puzzle and reward

Candidate poster is 288×192, 3×2 existing grid, 96×96 pieces. The verifier reconstructs all six exact pixel tiles and independently compares the 42×28 poster inset at (8,23) in the 58×74 framed reward to the area-resampled and palette-mapped full poster. Aspect 3:2 is retained. The current template retains 3×2 without a new mechanic. The vertical frame is matte-mounted and actual art reads "O espetáculo de Davi" with a full-color character, whereas the earlier concept board shows a tall composition "O espetáculo da turma do Ipê" with silhouettes. Artwork and crop are retained unchanged; approve the final framing and concept revision at integration. Do not infer physical readability from pixel equality.

## Hidden-object validation

The active IDs remain `lantern`, `book`, `magnifying_glass`. The candidate is a new close-up crop 420×280 enlarged to 480×320; earlier review concept was a wider scene, and no definite creature through a window is depicted. The supplied proposed regions (normalized x,y,w,h), visual audit and 480×320 raster mapping:

| Target | Candidate normalized xywh | Candidate raster xywh (rounded to 2 decimals) |
|---|---|---|
| lantern | (40/420, 94/280, 94/420, 150/280) | (45.71,107.43,107.43,171.43) |
| book | (134/420, 142/280, 143/420, 80/280) | (153.14,162.29,163.43,91.43) |
| magnifying_glass | (290/420, 188/280, 110/420, 78/280) | (331.43,214.86,125.71,89.14) |

All rectangles have positive area, fit [0,1]², no positive-area intersection, and visually enclose the respective targets in the supplied annotated preview (lantern/book touch at a shared edge). Combined exact rectangle area ~29.0% of image. The current runtime's old book rectangle maps to (324,180,78,54) on the new raster and misses the book; old magnifier (201.6,217.6,64.03,60.8) overlaps book/paper. The scene cannot simply substitute the new image without the approved target updates. Existing hit testing first chooses exact region, otherwise nearest center among unfound targets padded by 10 logical px; padded regions can overlap depending on display scale. Verify shared-edge behavior, each exact/tolerant target and non-target clicks on actual portrait/landscape devices and checklist identity; test former .75,.65 and .48,.77 tap fixtures that could swap intended target identity on the new art while still completing the activity. Update protected tests only in a separately reviewed PR at integration, preserving all existing assertions. No claim of in-game alignment/touch acceptance from static region arithmetic.

## Remaining gates

- Complete per-asset provenance and commercial terms review (PROVENANCE.md), freeze palette/visual standard and clear supplied manifest review markers (5 new portraits, revised frame, close-up search/target difficulty). No extra generated artwork or runtime promotion in this PR.
- CH-13 explicit geometry, placement and legacy-save approval; CH-11/12 dependency only when additional dialogue content is configured. Existing two activities and six objects continue unchanged.
- Approved production imports must use lossless compression, no mipmaps or size limit, straight alpha and nearest sampling for pixel art. Use the standalone Godot evidence as import/render technique, not as proof of production scene behavior; validate actual output in pinned Web build after integration.
- Protected pixel-based and hit-testing fixtures, full CI trusted artifact, actual mobile/desktop review and explicit owner exposure/merge gates remain. No production export includes the experiment directory or any supplied assets from this review.
