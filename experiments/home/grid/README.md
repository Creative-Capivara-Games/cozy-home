# Surface grid and depth study · #41

Isolated Godot scene based on main `7614324`. It uses the room art and catalog with seven objects already placed, a comparison toolbar and an in-memory layout. The scene never opens a player save. The branch also updates the common floor artwork and Web audio setting. The shipping scene entry point and Firebase configuration are unchanged. The separate controls review in #89 is independent.

## Try it in portrait

Select an item below and tap its destination or drag the item in the room. Look for the outlined footprint, check mark, hatched cells and crosses. Try the poster over the window, the sofa against the cabinet and the plant next to the figure on the shelf. Move the support and check both objects. **Pronto** clears selection. **Desfazer** reverts the last move. Drag empty space to pan, pinch or use +/− to zoom.

**Fixa**, **10%**, **20%** and **30%** project the same layout. The owner selected **20%** for the game after reviewing the comparison at `2eb6177`. This is already the default in the study. Keep the strength selector exclusive to this comparison scene. Drag the sofa between the back and front limits, then switch strengths while it is at the back. The highlighted button shows the active setting. The +/− buttons zoom independently. Check the front corners, plank alignment and the last row above the tray at 1×. The owner chose 20 cm for the floor and wall after the [two-pitch comparison](https://github.com/Creative-Capivara-Games/cozy-home/tree/97bdf05/experiments/home/grid). The 10 cm comparison layout is retired. A future rug would be a separate decoration.

| Open boards | Sofa at the front | Narrow viewport |
| --- | --- | --- |
| ![Room at 1×](proofs/grid-start.png) | ![20 cm floor grid](proofs/grid-sofa.png) | ![Last row at 320 × 568](proofs/grid-small-front.png) |

| Window reserved | Floor conflict | Shared shelf |
| --- | --- | --- |
| ![Window exclusion](proofs/grid-bad-wall.png) | ![Occupied cells](proofs/grid-bad-floor.png) | ![Plant and figure](proofs/grid-shelf.png) |

| Perspective | Fixed scale |
| --- | --- |
| <img src="proofs/grid-moved.png" width="300" alt="Sofa moved forward with perspective"> | <img src="proofs/grid-flat.png" width="300" alt="Same layout with fixed scale"> |

## Measurements

The legacy room resource and persisted coordinates still use 240 × 180. Only the study camera frames 240 × 254. Its 5.6 × 4.8 m contact grid runs from y=131 to 247.4. The 28 × 24 floor has 672 cells, up from 280. The wall has 30 × 12 cells before exclusions. Shelf and cabinet each retain a local row of eleven 10 cm slots. The pot takes six and the figure five. The ceiling remains scenery.

Each entry counts valid origins / in-bounds origins for one move from the same furnished layout. The moving object's previous position is free. Every valid origin was reachable by targeting its projected anchor. The figures measure placement choices for one object at a time.

| Floor item | Original 20 cm study | Extended 20 cm study |
| --- | ---: | ---: |
| Sofa | 70/140 | 350/420 |
| Lamp | 147/234 | 511/598 |
| Cabinet | 74/176 | 382/484 |
| Plant | 149/243 | 527/621 |

## Comparing depth

The percentage is the apparent width and height increase for a sofa moved from the backmost to frontmost row. It always occupies 9 × 4 cells. The front contact row controls the scale of the entire floor group, including its shadow and anything on top. Wall dimensions stay fixed. All floor items share the same projection. Smaller items can travel farther so their total growth is slightly larger.

The model divides the chosen front scale by `1 + slope × remaining depth`, with slope equal to the selected fractional growth divided by sofa travel. The front scale is capped at 1.08× to keep the plant leaves in frame at both corners. At 20% and 30% the nearest sofa is the same size. Compare the back row to see the difference. Project the grid and invert the same transform for pointer input. Switching settings keeps cell coordinates and undo history.

![Sofa width at both limits in the four modes](proofs/depth.png)

## Music while dragging

The original Web stream ran short during repeated moves, especially at the finer pitch. The backdrop now retains grid lines and occupancy shading between moves. Moving within a snapped cell reuses its feedback. The Web output latency request is 150 ms, up from the engine default of 50 ms. This gives the continuous music more time to survive a long frame. Effects still use the Web sample backend. Listen for delayed pause, resume or feedback on actual devices.

The local diagnostic counts output blocks the pinned Godot worklet could not supply. It observes the packed file in a temporary Chromium context and checks for nonzero samples. It does not change the file. Use the Playwright version from the repository and run independently of other browser jobs. The measured count is specific to the browser and host. Check speaker output on a physical phone as well.

## Reproduce from the repository root

Use Linux, the pinned Godot editor and Web templates, and Node.js. Use a fresh output filename for each packed HTML.

```sh
./tools/build.sh import
.tools/godot/godot --headless --path . --script res://experiments/home/grid/measure.gd
.tools/godot/godot --path . --resolution 390x844 res://experiments/home/grid/study.tscn
web_dir="$(experiments/home/grid/export_local.sh)"
node experiments/home/grid/pack.mjs "$web_dir" build/grid-study.html
for level in 20 10 30 0; do
  node experiments/home/grid/profile_audio.mjs build/grid-study.html "$level"
done
```

The script changes the entry scene in a disposable snapshot under build. Open the packed file locally in a recent Chromium browser with WebGL 2 and DecompressionStream support. Captures use Chromium with emulated touch. Physical-phone review, final dimensions, live controls and legacy save behavior remain separate checks before integration.

## Comparison checkpoint

The approved setting uses the sofa as the reference for 20% growth. The same projection gives the cabinet 21% growth and the plant and lamp 22% across their longer travel. In a 390 × 844 Chromium viewport, the sofa outline measured approximately 109 → 109 px at fixed scale, 106 → 116 px at 10%, 97 → 117 px at 20% and 90 → 117 px at 30%. These pixel estimates include rasterization. The unrounded projection is reported by measure.gd. All four modes retained the same 350 legal sofa origins and 672 floor cells.

A local 120-move drag lost seven output blocks in the first 20% build. The revised renderer batches the highlight of a valid footprint and only resolves conflicts per cell on invalid placements. The four final drag measurements counted zero missed blocks at 20%, 10% and 30%, and three in fixed mode. Keep the residual risk open for device checks. Transfers, invalid placements, zoom, rotation cancellation, undo and narrow-screen reach passed locally. No claim of physical-device acceptance or production integration.

Offline ZIP SHA-256 `a3b6d004f31302c9e494acd175cb8481434a4114e09c9e73d0ae783de5e4bb4c`. Packed HTML SHA-256 `2e41758f86077cd1192335da30f7c36027a13eb7350e5d4e4df72f6cb445e240`.
