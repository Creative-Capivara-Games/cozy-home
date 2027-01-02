# Vila do Ipê 0.3 · Blender composition study

Open [living_room.blend](rooms/living_room.blend) in **Blender 4.3.2**. Use the camera view and F12 for the authored Mel finish. The source contains the original geometry, camera, lighting, eighteen reusable matte materials and hidden scale figures. Every mesh lives in the master. No asset downloads or Blender add-ons are required beyond the bundled Cycles and Freestyle support. See [manifest](manifest.json) for provenance, recipe and review status.

Godot ignores this directory via `.gdignore`. No gameplay, runtime assets, catalog coordinates, save schema or camera contracts change. The [frontal composition](../room/portrait.svg) remains in the game.

## Rebuild from the repository root

```sh
blender --version
art/diorama/study.sh check
art/diorama/study.sh papel --quick
art/diorama/study.sh mel
art/diorama/study.sh papel
art/diorama/study.sh jardim
art/diorama/study.sh papel --scale
node art/diorama/scripts/compare.mjs
```

Each invocation opens the saved composition in a fresh background Blender process. Full renders are 1200 × 1200 RGBA with a common camera and 48-sample limit. The quick preview uses 600 × 600 and 10 samples. Small differences in Cycles noise and Freestyle joins are possible across machines. The last command uses Node 24 and Inkscape 1.4 to produce a comparison with three 320 px images and a scale sheet from the measured dimensions. All generated files go to `build/diorama/`. Use a writable XDG config directory on restricted machines.

The check command writes `dimensions-m.json` and a standalone `materials.blend`. Use File → Append → materials.blend → Material or point the Asset Browser at its directory. Keep the master as the authority. Regenerate this library after edits. The three recipes live in [finishes.json](references/finishes.json). Mel uses the master as saved. Papel mixes in flat paint and heavier outlines. Jardim uses lighter outlines, a plum sofa and peach walls. All finishes share the geometry.

## Authoring and review

* Units are metres. The floor extends from (0, 0) to (3.60, 3.20). The side wall lies at x = 0 and the back wall at y = 3.20. Height is 2.70. The fixed camera looks along (−1, 1, −1), at 45° azimuth and 35.264° elevation, with an orthographic scale of 5.68 m.
* Move the named Empty, not individual mesh parts. The cabinet carries the plant and radio. The wall shelf carries the books and lake figure. The clock, rug, books and radio are study props without new game IDs. All axes in the dimension report refer to world X, Y and Z. The sofa's width follows Y. The report encloses transformed local mesh boxes, so some curved details have conservative bounds.
* Use the Scale references collection or `--scale` for the 1.70 m adult, 1.25 m child and 1.30 m seated crown. These are proportion guides. Keep them out of the normal render. Seat height is 0.42 m. Check the window, armrests, cabinet knobs, sightlines and feet in the full composition.
* At 320 px, a 20 cm world-axis step projects to about 9.2 px. The sofa spans about 82 px along its long edge. Test 44 CSS px selection targets separately in the future game. The comparison sheet measures visual readability only.
* Check camera, geometry, visible contact, material choices and provenance before refreshing hashes via `sha256sum art/diorama/rooms/living_room.blend art/diorama/references/finishes.json`. Update draft entries after an intentional edit. Keep artistic approval separate.
* For context and the next decision see [the handoff](../../docs/gameplay/diorama-handoff.md).

## Mel · Phase 2 offline export

The owner selected Mel at 5fd01ea. [Material breakdown](proofs/materials.png) · [Assembly proof](proofs/layers.png). Blender alone produces the two diagnostic passes, the unoccupied architecture, the objects, their alternate views and the visibility masks. The packaging step uses the same PNG codec as the project's Web checks, available after `npm ci` with the committed lockfile. No new dependencies enter the game.

Run from the project root with Blender 4.3.2, Node 24 and Inkscape 1.4. Keep the full Mel reference alongside the kit until the comparison has passed.

```sh
art/diorama/study.sh check
art/diorama/study.sh mel
art/diorama/study.sh materials
node art/diorama/scripts/compare.mjs --materials
art/diorama/study.sh layers
node art/diorama/scripts/pack.mjs
node art/diorama/scripts/compare.mjs --layers
```

- The master uses 18 matte materials. Wooden boards, flowers, woven patterns and the poster are original geometry. The clay and unlit views are temporary overrides rendered from the same camera. They never change the saved file.
- `build/diorama/passes/` contains intermediate renders. `build/diorama/mel-kit/` is the portable kit. Its 18 images comprise a room with window, eleven independent object groups and six quarter-turn views. Nine white alpha masks separate paint from ornament. Ten independent contact patches follow compatible items. These are soft approximations. Isolating objects changes reflected light and removes fixed cast shadows.
- `layout.json` uses metres in Blender axes and top-left pixels in image space. Project a pivot with `origin_px + x * axes_px_per_m[0] + y * axes_px_per_m[1] + z * axes_px_per_m[2]`. Subtract `pivot_px` to place the sprite and mask. Subtract `contact_pivot_px` for the shadow. Round only at the final blit. The reference canvas is 1200 px square. Alternate views use their source pivot for rendering. A placement system must supply an appropriate position for the selected wall or floor.
- `contact_m` contains a centre offset and dimensions in floor or wall coordinates. `top_m` provides a support centre in XYZ relative to its parent and full XY dimensions. Child `offset_m` uses the master pose. Remap the local offsets when moving between supports or turning furniture. Do not use alpha bounds as collision dimensions.
- Three static compositions exercise carrying, recolouring, switching supports and a quarter turn of the cabinet with radio and plant. See restored.png, moved.png and turned.png in build/diorama. The packer uses the original proof order with children drawn over their current support. General overlap sorting, directional variants of decorations when a complete group turns, and touch hit testing remain game work. There is no new runtime catalog or saved record.

## Mel · Phase 3C runtime export

Start with the same setup and master. The plain `layers` mode above still reproduces the smaller offline study. To update the checked-in game textures, run the expanded render and export in this order.

```sh
art/diorama/study.sh check
art/diorama/study.sh mel
art/diorama/study.sh layers --decor
node art/diorama/scripts/pack.mjs
node art/diorama/scripts/compare.mjs --layers
node art/diorama/scripts/runtime.mjs
node .agents/skills/cozy-art-review/scripts/review.mjs
```

The full kit contains 35 poses. The game uses 33 of them, including the room, eleven original objects and three more views of each of seven groups. The turned shelf and poster are offline studies only. The sofa, cabinet and rug can turn independently. Books, radio, figure and plant turn with the cabinet. Each view uses a new render around the original pivot. Contact patches, offsets and support extents rotate in the horizontal plane.

The architecture pass uses three holdouts for left plaster, back plaster and floorboards. The packer preserves the outlines and converts the exposed lighting to three full-canvas grayscale overlays for tinting. Check the window, borders, panelling and wood grain in the game after any geometry change. The mask selectors depend on the master dimensions and materials. Review the [texture hashes](../../assets/art/mel/manifest.json) and generated [view map](../../scenes/mel/mel_art.gd) together. Runtime builds use the committed files and do not run Blender.

### Phase 3D · item finishes

The same `--decor` export produces 14 grayscale overlays for five pieces. Check all four views of the sofa upholstery, painted cabinet body and plant pot, plus the lampshade and shelf. The cabinet keeps its wooden top and details. The plant follows its support. Overlays share the crop and pivot of the corresponding object view. Leaving the original finish selected draws only the base texture.
