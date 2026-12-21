# Surface grid and depth study · #41

Isolated Godot scene based on main `7614324`. It uses the room art and catalog with seven objects already placed, a comparison toolbar and an in-memory layout. The scene never opens a player save. The shipping scene and Firebase configuration are unchanged. The separate controls review in #89 is independent.

## Try it in portrait

Select an item below and tap its destination or drag the item in the room. Look for the outlined footprint, check mark, hatched cells and crosses. Try the poster over the window, the sofa against the cabinet and the plant next to the figure on the shelf. Move the support and check both objects. **Pronto** clears selection. **Desfazer** reverts the last move. Drag empty space to pan, pinch or use +/− to zoom.

The top buttons show the current settings. Each cell size retains its own layout and undo history until reload. Toggle **Perspectiva** / **Escala fixa** on the same layout to compare scale without moving anything. Check the front corners, the alignment with the floorboards and how easily a finger can select one row at default zoom.

| 20 cm | 10 cm | Narrow viewport |
| --- | --- | --- |
| ![Sofa footprint at 20 cm](proofs/grid-sofa.png) | ![Sofa footprint at 10 cm](proofs/grid-fine.png) | ![Touch selection, 320 × 568](proofs/grid-compact.png) |

| Window reserved | Floor conflict | Shared shelf |
| --- | --- | --- |
| ![Window exclusion](proofs/grid-bad-wall.png) | ![Occupied cells](proofs/grid-bad-floor.png) | ![Plant and figure](proofs/grid-shelf.png) |

| Perspective | Fixed scale |
| --- | --- |
| <img src="proofs/grid-moved.png" width="300" alt="Sofa moved forward with perspective"> | <img src="proofs/grid-flat.png" width="300" alt="Same layout with fixed scale"> |

## Measurements

The 240 × 180 room keeps an inset floor from y=131 to 179.5. Its 5.6 × 2.0 m contact grid has 28 × 10 or 56 × 20 cells. The wall has 30 × 12 or 60 × 24 cells before reserved areas. Shelf and cabinet each carry a local row of eleven 10 cm slots in both modes. The pot takes six slots and the figure five. The ceiling and rug remain scenery. Dimensions are study assumptions.

Each entry counts valid origins / origins that fit inside the grid for a single move from the same furnished layout. The moving object's previous position is free. Every valid origin was reachable by targeting its projected anchor. A finger may still have trouble hitting a small target.

| Object and surface | 20 cm | 10 cm |
| --- | ---: | ---: |
| Sofa on floor | 70/140 | 231/507 |
| Lamp on floor | 147/234 | 494/867 |
| Cabinet on floor | 74/176 | 276/688 |
| Plant on floor | 149/243 | 479/901 |
| Shelf on wall | 105/264 | 377/1008 |
| Poster on wall | 87/216 | 283/795 |
| Plant on shelf / cabinet | 1/6 and 6/6 | 1/6 and 6/6 |
| Figure on shelf / cabinet | 7/7 and 1/7 | 7/7 and 1/7 |

A finer grid gives more possible origins even when capacity stays constant. As a separate check, a regular array of identical unrotated sofas on an empty floor fits 3 × 2 in either mode. Cabinet depth rounds from 50 to 60 cm on the coarse grid, reducing theoretical capacity from 4 × 4 to 4 × 3. Try **10 cm placement with stronger guides every 20 cm** during phone review.

The front contact row drives magnification, with row 9 at 1× and a slope of 0.0075 per 10 cm. The sofa grows 9.8% between its backmost and frontmost positions. Its footprint stays 1.8 × 0.8 m. Items on a support inherit its scale. Input uses the inverse projection. Camera zoom is independent.

## Reproduce from the repository root

Use Linux, the pinned Godot editor and Web templates, and Node.js. Use a fresh output filename for each packed HTML.

```sh
./tools/build.sh import
.tools/godot/godot --headless --path . --script res://experiments/home/grid/measure.gd
.tools/godot/godot --path . --resolution 390x844 res://experiments/home/grid/study.tscn
web_dir="$(experiments/home/grid/export_local.sh)"
node experiments/home/grid/pack.mjs "$web_dir" build/grid-study.html
```

The script changes the entry scene in a disposable snapshot under build. Open the packed file locally in a recent Chromium browser with WebGL 2 and DecompressionStream support. Captures use Chromium with emulated touch. Physical-phone review, final dimensions, live controls and legacy save behavior remain separate checks before integration.
