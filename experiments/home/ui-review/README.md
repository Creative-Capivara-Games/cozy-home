# Home controls · implementation review

[Open the verified #89 preview](https://cozy-home-b3df0--pr-89-hv8xz3j1.web.app/) on a phone in portrait. The channel is scheduled to expire on 2026-12-24 at 10:33 UTC. Check [the test steps](../../../docs/gameplay/room-art-handoff.md#physical-phone-review) before reviewing.

## Godot Web · [fa6539a](https://github.com/Creative-Capivara-Games/cozy-home/tree/fa6539ab287fdc62f3cdd3ab578a7084ba2f4252)

[PR #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) at 7703e96 produced the same local Web content checksum after the protected tests landed. [Independent Web CI](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/50774640825) passed. The phone review remains open.

These six images show the same furnished v4 save in the local Web export with emulated touch. The scene uses the approved room, a sofa and lamp on the floor, a shelf on the wall and a plant on the cabinet. The images are captures of the game canvas at the indicated CSS dimensions.

| Viewport | Resting room | Furniture | Wall preview |
| --- | --- | --- | --- |
| 390 × 844 | [![Room](proofs/actual-390.png)](proofs/actual-390.png) | [![Furniture](proofs/actual-390-tray.png)](proofs/actual-390-tray.png) | [![Colors](proofs/actual-390-paint.png)](proofs/actual-390-paint.png) |
| 320 × 568 | [![Compact room](proofs/actual-320.png)](proofs/actual-320.png) | [![Compact furniture](proofs/actual-320-tray.png)](proofs/actual-320-tray.png) | [![Compact colors](proofs/actual-320-paint.png)](proofs/actual-320-paint.png) |

Open **Decorar** to browse all owned items. A plus marks a stored item. Select a placed item to move or store it. Swipe the row to see additional items. **Pronto** closes the tray. In **Cores**, **Original** previews the default color, **Cancelar** discards the preview and **Aplicar** confirms it. The capture check previewed the green wall and verified that cancellation restored the original color and left the saved state unchanged at both sizes.

See [the handoff](../../../docs/gameplay/room-art-handoff.md#checkpoints) for build identity, validation and pending phone review.

## Approved interactive study

[Compare the furnished room](overview.png) at 390 × 844 and [inspect the paint controls](compact.png) at 320 × 568. The owner approved this design at 784fc5a and authorized implementation. The study below is a standalone simulation. Production still has the previous controls.

### Try the study

From the repository root, run `node experiments/home/ui-review/build.mjs` and open `build/Cozy-Home-UI.html` in a browser. The single file works offline. A phone opens the interactive room directly. A wide desktop shows a reference capture and two independent interactive examples. Reload to reset.

* Open **Decorar**. Tap the plant or its thumbnail, transfer it to the shelf, then undo. Store an object and use the plus badge on its thumbnail to restore it.
* Choose **Cores**, try wall and sofa colors, then tap **Pronto**. Compare **Ver sala** and the resting view.
* Compare thumb reach and accidental taps on a real phone. Can a new player find both furniture and paint under **Decorar**? Is **Vila** clear enough to find visits? Is the visible rug sufficient?

The prototype uses the approved portrait master at 1× with the existing furnished proof layout. It reuses local furniture, paint colors, village art and Lucide controls with the bundled license. The three illustrated navigation symbols are inline interface sketches. Both captures on the left come from art/room/proofs. Menu changes are in memory. The audio switches and village entry demonstrate navigation only. Zoom samples 1× through 1.5×. Movement is limited to example support transfers and restoring the illustrated positions. The game retains its own inventory, free placement, camera, confirmation rules and save handling.

### Reproduce the study

With the repository Playwright dependency and Chromium installed, run after building the HTML:

```sh
node experiments/home/ui-review/check.mjs build/Cozy-Home-UI.html build/overview.png build/compact.png
```

The script exercises the standalone prototype with touch at 320 × 568, 360 × 640, 375 × 812, 390 × 844 and 412 × 915 and mouse at 1280 × 720. It checks sampled 44 px targets, tray clearance at default scale, stable tab position, support and storage actions, colors, navigation and external requests. Physical reach and usability still need device checks. Keep this study outside the Godot import path.
