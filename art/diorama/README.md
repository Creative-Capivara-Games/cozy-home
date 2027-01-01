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
