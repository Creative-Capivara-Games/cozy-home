# CH-07D1 — isolated audio preparation and infrastructure

Approved technical review scope for [#7](https://github.com/Creative-Capivara-Games/cozy-home/issues/7), based on CH-10 main `089a7b2b0019fe94306402fcac4cd7c3ba8318a5`. No dependency on CH-11 progression or CH-13 visual runtime. No production game files, settings UI, save contract, gameplay event bindings, protected paths or hosting workflows change. `.gdignore` excludes this entire subtree from the production Godot project. The repository is public: the owner-supplied review archive and WAVs are intentionally **external**, not committed or authorized for distribution. The new V1 generator is replayed directly from that locked archive; it is not republished here. No alternative audio is generated or substituted.

## Reproduce in a clean cloud checkout

Input: unchanged `CozyHome_CH07_Review.zip`, SHA-256 `d072ae07410bd6b57d24c4f303c8d283d1890f801c6044c9a9fb6ef9d6b40345`. All 15 members locked; supplied manifest and prior validation documents preserved exactly. Install CPython 3.13.5 and pinned packages, Godot 4.7.2 from the existing verified setup script, Playwright 1.62.1 from the existing lockfile, Chrome for Testing headless shell 151.0.7922.34. Installation can use the relevant approved package index or pre-staged verified tooling. Audio generation and verification need no services or network after that.

```sh
cd /path/to/cozy-home
uv venv --python /usr/bin/python3.13 experiments/ch07d1/.venv
uv pip install --python experiments/ch07d1/.venv/bin/python -r experiments/ch07d1/requirements.txt
uv pip check --python experiments/ch07d1/.venv/bin/python
./tools/setup.sh
npm ci --ignore-scripts
npx playwright install --only-shell chromium
# Set CHROME_SHELL to the absolute pinned Chrome headless shell binary.
# Set ARCHIVE to the absolute path of the untouched owner review archive.
PY=experiments/ch07d1/.venv/bin/python
$PY experiments/ch07d1/validate_assets.py --archive "$ARCHIVE" --report /tmp/ch07d1-assets.json
experiments/ch07d1/run_offline.sh "$PY" experiments/ch07d1/validate_engine.py \
  --archive "$ARCHIVE" --report /tmp/ch07d1-engine.json \
  --godot "$PWD/.tools/godot/godot" --chromium "$CHROME_SHELL" \
  --playwright "$PWD/node_modules/playwright"
```

Both report destinations must be new JSON files. The offline wrapper requires Linux user/network namespaces and gives the process loopback only. Where namespace support is unavailable, the engine command can run directly on an authorized isolated runner. Its HTTP server binds only to `127.0.0.1` on an ephemeral port, browser context is temporary, and the export and source copies are deleted on exit. No publication or browser service is used. `--imports-only` is a focused Godot mode, not full Web acceptance. `validate_assets.py` can likewise be run in `unshare -Urn` after package setup.

## What is checked

- Complete archive lock, manifest hashes, PCM16 format (44.1 kHz), frame count, duration, endpoints and peaks; both recipes replay twice, output bytes compare exactly. A.9 reference and historical mix evidence also reproduced; no final listening or ownership claim.
- Import the eight original unmodified WAVs into the standalone Godot project. Explicitly disable bit/rate/channel conversion, trimming, normalization and compression; Godot's default WAV importer uses compressed mode 2, so set `compress/mode=0`. Music forward loop `[0, 3528000]` frames; SFX loop disabled. Compare actual imported PCM bytes, type, rate, stereo/mono and loop metadata against the WAVs rather than inferring correctness from importer settings.
- Native manager tests in a fresh temporary user-data profile use the Dummy audio driver and verify the actual stream state and loop wrap, separate buses, bounded cue behavior and preference persistence/errors without touching unrelated save data. This is not audible native playback evidence.
- Separate single-threaded Compatibility Web export exercises real Chromium Web Audio with strict document-user-activation policy. CDP observations before the first gesture explicitly use `userGesture:false`; check suspended context and silence, reject synthetic events, mouse click and emulated touch, actual graph output RMS, independent mute, one active SFX, no queue, retained playhead across a real scene change and loop wrap, safe hiding and renewed gesture, real navigation `pagehide`, reload persistence, corrupt/blocked storage. Browser analyser is a test-only readback branch, not a modified audio signal or policy bypass.
- Headless shell cannot make the original tab hidden via tab switching; visibilitychange is exercised with an explicit controlled DOM input and actual `pagehide` on same-origin navigation. A headful browser could not start because this runner denies its process-singleton Unix socket. Actual OS/tab interruptions, background audio, headphone/speaker quality and the acoustic loop seam remain device gates. No test passes by pretending these observations are physical-device evidence.

See [integration contract](INTEGRATION.md), [provenance](PROVENANCE.md) and [observed evidence](validation/README.md).
