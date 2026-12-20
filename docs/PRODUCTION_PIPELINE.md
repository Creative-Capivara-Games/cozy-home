# Production and scalability validation — Phase A.9

> For the current illustrated portrait slice, see [Vila do Ipê v0.2](V02_DIRECTION.md). Earlier proposals below remain for historical context.

Cozy Retro Hybrid is the selected creative direction for art and audio. The experimental pipeline can be replayed from GitHub, and each asset still needs artistic and commercial review before it can ship.

## Repository handoff and replay

[The A.9 directory](../experiments/creative_a9/README.md) holds original furniture sheets alongside the extraction scripts, a character concept board in `references/`, the retained indexed sprites and refined background, audio synthesis scripts, a static mockup renderer, the palette and placement manifest, pinned dependencies, and both validation reports. The two furniture sheets and character board use their original PNG bytes. The five previously transferred generators and both dependency sets are preserved. The orchestration script retains the archive's relative layout in two disposable workspaces so the original generators can run unchanged. Generated compositions, WAVs, and mockups are rebuilt on demand.

From a clean GitHub checkout of the creative branch, use Linux x86_64, Python 3.13.5, uv, and the DejaVu fonts documented in the experiment README.

```sh
cd experiments/creative_a9
uv venv --python /usr/bin/python3.13 .venv
uv pip install --python .venv/bin/python -r requirements.txt
uv pip check --python .venv/bin/python
.venv/bin/python reproduce.py
```

Package installation uses a package index or locally cached wheels. Once installed, the replay uses only checked-in files, local Python packages, and system fonts. Use `unshare -Urn .venv/bin/python reproduce.py` on a cloud runner that supports network namespaces to verify the same command without network access. Godot is needed only for later import and integration checks. The original archive, chat files, and image-generation services are unnecessary for replay.

## Observed cloud validation

On 2026-12-05, Debian 13 x86_64 in Work Cloud ran Python 3.13.5, Pillow 12.3.0, NumPy 2.3.5, SciPy 1.17.0, Pillow's zlib 1.3.1 and FreeType 2.14.3, and the installed DejaVu fonts. The system Python image lacked `ensurepip`, so a fresh uv virtual environment was used. Dependency installation took 13.879 seconds and `uv pip check` passed. Both the original archive entry point and the repository runner completed with only loopback available in an isolated network namespace.

| Stage | Repository run 1 (s) | Repository run 2 (s) |
|---|---:|---:|
| Sprite extraction and expansion | 0.389 | 0.342 |
| Procedural background and composite | 0.111 | 0.082 |
| Music synthesis | 2.779 | 2.523 |
| SFX synthesis | 0.212 | 0.212 |
| Mockup rendering | 0.481 | 0.465 |

The original archive command took 8.505 seconds wall time, including its two passes. In a clean checkout the repository runner measured 8.123 seconds internally (8.259 seconds wall time) for its two passes, validation, and report generation. These times measure machine work on this runner. Asset generation, human review, and cross-platform reproducibility require separate evidence.

- Both repository passes matched all 47 original SHA-256 values and each other. The original ZIP's replay also matched all 47 hashes. The observed environment and stage times are in [the cloud report](../experiments/creative_a9/validation/cloud_validation.json) and the reference hashes are in [the archived report](../experiments/creative_a9/validation/validation_report.json).
- All 34 generated PNGs passed integrity checks. Nine independent sprites had the expected dimensions, binary alpha, in-bounds anchors, and visible pixels within the shared 42-color palette. The nine checked-in indexed sprites and the refined background matched decoded RGBA pixels. File encodings differ from the original RGBA output. Base and refined room composites and the three alternative arrangements matched placement/layer reconstruction. Two 4× composite previews matched nearest-neighbor scaling.
- All ten WAVs passed PCM integrity, channel, and full-scale checks. The three music tracks were 20-second stereo and the seven effects were mono, all PCM16 at 44.1 kHz. The highest absolute PCM peak was 16435 across the music and 11141 across the effects. Six static mockup screens rendered at 720 × 1280.
- The selected Linux image reproduced the verified archive byte for byte at the output level. The original environment's font and codec binary versions were unavailable for comparison. The room generator still logs a Pillow `getdata()` deprecation warning. The archived generator and dependency pins preserve the current result. The Work shell had no credentials for a direct clone, so the private source tree was reconstructed and SHA-verified through the authorized GitHub connector before the clean-checkout test.
- A disposable Godot 4.7.2-stable project combined the existing Phase 0 Web preset and bootstrap scene with the experimental tree, including generated outputs. Headless import left the A.9 subtree out of the resource cache and created no import metadata inside it. The Web PCK contained the bootstrap scene and no experiment paths. Browser behavior and real-phone playback remain separate checks.

## Production promotion

1. Rebuild the candidates from the GitHub checkout. Record the source image, applicable provider terms, any available model/prompt/seed, generator versions, palette version, dimensions, anchor, status, and reviewer. The supplied source sheets and portraits lack the exact generation model, prompts, and seeds. Mark these fields as unavailable.
2. Review the candidate at native size and phone scale for silhouettes, lighting, perspective, palette, readability, and rights. Review character likeness and depiction. Audition the proposed C arrangement and selected cues on phone speakers and check loop seams, loudness, and use in context. Record any rework and explicit approval.
3. Copy only the reviewed asset files and manifest records needed by the first slice into the appropriate `assets/art/`, `assets/audio/`, and `assets/manifest/` locations. Keep originals, drafts, alternative compositions, UI mockups, and unapproved assets in `experiments/creative_a9/` with its existing `.gdignore`.
4. Keep the Web preset restricted to approved scenes and their runtime dependencies. For a broader preset, apply an explicit `experiments/*` exclusion and inspect the exported PCK for experiment paths. Verify import, touch, visuals, and audio in a Godot Web build on a physical phone before approval.

## Remaining validation

- The draft GAME_DESIGN.md now records Davi and Dona Natalina and proposes a fixed shelf; confirm at creative review and reconcile overlapping README/architecture changes after PR #12.
- Review character portraits, activity art, selected audio, and commercial-use provenance. The selected style does not confer asset approval.
- Measure authoring, rework, review, and integration time for one additional configured encounter to assess scalability. The current data cover scripted replay, and the original 50-hour gameplay estimate remains provisional.

The vertical slice remains one decoratable room, six objects, two NPCs, two minigames, one theme, 5–8 effects, local persistence, and Web mobile-first delivery.

## CH-06E — approved review archive

The separate [CH-06E technical validation pipeline](../experiments/ch06e/README.md) locks the owner-supplied review archive, validates and rebuilds its 14 candidates in disposable workspaces, and checks isolated Godot texture imports without changing production resources. The [integration mapping](../experiments/ch06e/INTEGRATION.md) records geometry, puzzle, portrait and search dependencies; [provenance and terms](../experiments/ch06e/PROVENANCE.md) records current evidence and remaining rights/approval gates. The canonical ZIP and image bytes remain in the authorized owner location (not this public repository). CH-06E is independent of CH-11 and CH-13 runtime changes; neither validation nor the owner-approved review input itself authorizes production promotion or publication.


## CH-07D1 audio review pipeline

The isolated [CH-07D1 pipeline](../experiments/ch07d1/README.md) locks the external owner-approved 80-second theme and seven cues, replays both recipes, verifies PCM imports and tests an independent AudioManager in a disposable native/Web project. No review audio or temporary export is checked in; `.gdignore` excludes the experiment from production. [Integration contract](../experiments/ch07d1/INTEGRATION.md) and [provenance review](../experiments/ch07d1/PROVENANCE.md) preserve the pending promotion/device/rights gates and CH-11/CH-13 independence.
