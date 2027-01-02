# Cozy Home — mobile-first, cloud-first decoration POC

## Vila do Ipê v0.3 · Mel home

[Resume the integration](docs/gameplay/diorama-handoff.md) · [Mel materials](art/diorama/proofs/materials.png) · [Layer study](art/diorama/proofs/layers.png) · [Open the Blender guide](art/diorama/README.md)

Mel is the only playable home on this branch. Select **Novo jogo** to start with a furnished diorama. Visit **Vila** for stories and return with **Casa** or **Decorar em casa**. The poster and figurine come from their activities. **Continuar** restores the Mel profile. Progress from the frontal prototype stays separate.

Run `./tools/build.sh web` and `node tests/web/serve.mjs`, then visit `http://127.0.0.1:8766/`. Blender is only needed to edit or reproduce the artwork. See the [integration checks](docs/gameplay/diorama-handoff.md#mel-cutover) for the separate protected test changes.

## Vila do Ipê v0.2 · historical candidate

See [the current direction and release scope](docs/V02_DIRECTION.md), [art inventory](assets/art/v02/manifest.json) and [project skills](.agents/skills). Run `node .agents/skills/cozy-art-review/scripts/review.mjs` to check the illustrations and recreate the room scale study and portrait sheet in `build/`. The candidate includes a portrait Web layout, five episodes, six residents and wall and sofa colors. Publication and owner review are pending.

## Earlier releases

Status: Phase 0 operational gate accepted; the [stable Web build](https://cozy-home-b3df0.web.app) includes the two original gameplay loops. CH-11 adds the four-episode narrative architecture pilot; runtime review, physical-device acceptance and deployment remain separate. Working name only.

## Overview
A cozy diorama decorating and collecting game with original storybook illustrations and short neighborhood mysteries. The home is the main screen; short everyday encounters earn meaningful objects. Loop: decorate → select activity → play → collect → decorate.

## Development strategy — cloud-first
Develop through Codex Cloud → GitHub → GitHub Actions → Firebase Hosting Spark HTTPS preview → real phone feedback → revised PR → human approval. No local PC or graphical editor required for normal development. Phase 0 ([#9](https://github.com/Creative-Capivara-Games/cozy-home/issues/9), [#10](https://github.com/Creative-Capivara-Games/cozy-home/issues/10), [#11](https://github.com/Creative-Capivara-Games/cozy-home/issues/11)) validates this loop before gameplay implementation. See [cloud development](docs/CLOUD_DEVELOPMENT.md).

## Original one-week scope
- One frontal room, four starter furnishings (sofa, shelf, plant, lamp), two earned keepsakes (framed puzzle, vintage ornament).
- Two NPC encounters: Davi's show-poster puzzle (drag/snap); Dona Natalina's lake-creature search (tap/search).
- Static activity menu/map, inventory, placement in valid regions, local save, responsive touch/mouse UI, web export.
- One original ambient loop and 5–8 SFX; visually coherent pixel art.
- No walking avatar, physics simulation, rotation, currencies, backend, ads or multiplayer.

## Requirements / running
Use the standard Linux x86_64 build of **Godot 4.7.2-stable** (`4.7.2.stable.official.ed1daf0bf`) with matching single-threaded Web templates. The project uses GDScript and the Compatibility renderer.

Run these commands from the repository root in a cloud terminal.

```sh
./tools/setup.sh
./tools/build.sh all
```

The build command imports the project, runs the headless tests, and verifies the Web export at `build/web/index.html`. [Web CI](.github/workflows/ci.yml) also runs the desktop and mobile browser tests and uploads the tested deployment artifact. [Firebase Hosting](.github/workflows/hosting.yml) publishes it after successful CI and owner configuration. See the [cloud development guide](docs/CLOUD_DEVELOPMENT.md) for the browser commands, account setup, and measurements.

## Success criteria
Complete both activities, earn unique rewards, place/rearrange five of six objects if the proposed fixed shelf is approved and restore the layout after refresh. Touch-only operation; no blocking defects. Art passes human review at game resolution. A third activity using an existing template can be configured without modifying core code; record time and changes. Evaluate whether decorating is rewarding and the activities improve motivation, not merely whether the code runs.

## Documents
- [Game design](docs/GAME_DESIGN.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Art/audio bible](docs/ART_AUDIO_BIBLE.md)
- [Cloud development and deployment](docs/CLOUD_DEVELOPMENT.md)
- [Week-one backlog](docs/BACKLOG.md)
- [Codex instructions](AGENTS.md)
- [Implementation runbook](docs/IMPLEMENTATION_RUNBOOK.md)
- [First-slice design](docs/SLICE_DESIGN.md)
- [Creative direction](docs/CREATIVE_VISION.md)
- [Narrative bible and CH-09 proposal](docs/NARRATIVE_BIBLE.md)
- [CH-11 narrative hub and persistence migration](docs/gameplay/ch11-narrative.md)
- [CH-13B room geometry, placement and camera](docs/gameplay/ch13b-room-geometry.md)
- [Production pipeline](docs/PRODUCTION_PIPELINE.md)
- [Product validation](docs/PRODUCT_VALIDATION.md)
- [Hosting decision](docs/HOSTING_DECISION.md)

Target: 50 gameplay team-hours as a provisional budget (not confirmed availability); Phase 0 effort is separate and not yet estimated. One week for POC after the infrastructure gate, subject to re-estimation, a month for a possible publishable build only if validated. Web-first distribution, mobile-first design; native Android/iOS later. No guarantee of store/portal approval or revenue.
