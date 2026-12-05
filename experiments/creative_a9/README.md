# Phase A.9 — experimental creative handoff

Cozy Retro Hybrid is the selected visual and audio direction. Every asset here is an experimental reference awaiting individual review. The first slice uses one room, six objects, Davi and Dona Nataliana, two minigames, one theme, 5–8 effects, local persistence, and a mobile-first Web build. The three expansion sprites, alternate music studies, and static mockups are reference material.

## Layout

| Path | Contents |
|---|---|
| `source_processing/` | Two original furniture sheets, extraction, normalization, expansion, and composite scripts |
| `references/character_board.png` | Original character board with Davi and Dona Nataliana concept art |
| `sprites/`, `room_background_refined.png` | Nine existing indexed PNG sprites and the refined 180 × 180 background |
| `manifest.json` | Candidate 42-color palette, first-slice anchors and placements, experimental provenance, and indexed PNG blob IDs |
| `refine_room.py` | Original procedural room refinement and compositing script |
| `audio/` | Original music and SFX synthesis scripts and audio-only dependency pins |
| `mockups/render_mockups.py` | Original renderer for six static screens and the overview |
| `reproduce.py`, `requirements.txt` | Offline replay entry point and pinned Python dependencies |
| `validation/` | Byte-identical original report and observed cloud results |
| `build/` | Generated output tree and current replay report, ignored by Git |

## Rebuild

Run from `experiments/creative_a9/` in a fresh Linux cloud checkout. Use Python 3.13.5 and uv, with DejaVu Sans, Sans Bold, and Serif Bold under `/usr/share/fonts/truetype/dejavu/`. On Debian these fonts are available via `fonts-dejavu-core`. Exact dependency versions and the observed font hashes are recorded in [the cloud report](validation/cloud_validation.json).

```sh
uv venv --python /usr/bin/python3.13 .venv
uv pip install --python .venv/bin/python -r requirements.txt
uv pip check --python .venv/bin/python
.venv/bin/python reproduce.py
```

Use the Python 3.13.5 interpreter path provided by the image if it differs. The dependencies are Pillow 12.3.0, NumPy 2.3.5, and SciPy 1.17.0. The first install needs package-index access or cached wheels. To verify replay with an isolated network on a Linux runner that supports user and network namespaces, run `unshare -Urn .venv/bin/python reproduce.py` after installing the dependencies.

The runner stages each pass in its own temporary directory using the archive's original relative layout. It stages the two source sheets and renames the copied character board to its original archive filename for the renderer. The six base sprites and generated manifest pass into the refinement stage. Both passes validate integrity, room composition, and the decoded pixels of the checked-in PNGs. The runner compares the output path and SHA-256 maps between passes and against [the archived baseline](validation/validation_report.json). It copies the successful replay to `build/`, leaving the indexed PNGs and original report in place. The `cozy_art_expansion/`, `cozy_art_refinement/`, `cozy_audio/`, `cozy_sfx/`, and `cozy_ux_v2/` directories in that output retain the baseline report paths.

## Provenance

The three inputs below are the original PNG bytes from `cozy_home_a9_reproducible_pipeline.zip`. The verified ZIP SHA-256 was `8d070e2f4bce29cfe27a17757aa51ae25f39cffe641f640d8b92c3227c5219f2`.

| Input | Dimensions | SHA-256 |
|---|---:|---|
| `source_processing/source_sheet.png` | 1536 × 1024 | `f4a765ec0e003c401a853a0f0938fc4905701c3e94a62f8e22b0d02a526476c5` |
| `source_processing/expansion_source.png` | 2172 × 724 | `e9bbdd6facee9de6c505cdfea32f3c965daec5639818015d29144aec43ab9ca7` |
| `references/character_board.png` | 1536 × 1024 | `be703195ec833ed2f8f00ef986cd4552488413da5ecbade306a2088afda04a32` |

The supplied package attributes the inputs to ChatGPT image generation. Exact model versions, prompts, and seeds were unavailable in the handoff. The character art is a concept board used for dialogue and menu previews. The backgrounds use local drawing recipes, and the audio comes from the original oscillator, envelope, and arrangement scripts. Review applicable commercial-use terms, visual references, and character presentation before approval.

## Cloud result and Godot boundary

The offline Work Cloud replay matched all 47 output hashes in both runs and the original baseline. All 34 generated PNGs decoded successfully. The nine sprites passed dimensions, binary alpha, anchors, and palette checks. Five native room composites matched independently restacked layers and two 4× previews preserved nearest-neighbor scaling. The ten indexed PNGs in Git matched the decoded RGBA pixels. The three music WAVs are 20-second stereo and the seven SFX WAVs are mono. All used 44.1 kHz PCM16 with peak under full scale. Six mockups rendered at 720 × 1280.

Fresh dependencies installed in 13.879 seconds. The archive's unmodified replay took 8.505 seconds end to end. In a clean checkout the repository runner took 8.123 seconds internally (8.259 seconds wall time) for both passes, validation, and report generation. The [production pipeline](../../docs/PRODUCTION_PIPELINE.md) gives stage timings, limitations, and the promotion procedure.

Keep `.gdignore` at this directory root. A disposable Godot 4.7.2 Web export with the Phase 0 selected-scenes preset confirmed that the editor did not index this subtree and the exported PCK contained no experiment paths. Future Web presets should keep an approved scene allowlist and explicitly exclude `experiments/*` if switching to a broader resource filter. Check the exported PCK before publishing. Keep original inputs and experimental outputs here and promote only reviewed copies to runtime directories.
