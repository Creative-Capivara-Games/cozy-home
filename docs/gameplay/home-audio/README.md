# Local Home audio diagnostic

This measurement is separate from the 85 browser cases. It observes missed output blocks in Godot's Web audio processor while dragging the sofa. The test confirms nonzero audio and checks that the game actually committed the sofa to the last floor row. A completed observation may still report starvation.

The diagnostic uses a fresh context, a 390 × 844 viewport and the project's local Web server. It fetches the matching worklet and instruments a temporary copy only inside that browser context. It leaves the export unchanged.

For reproduction, put both .mjs files in build/grid-evidence/ at the repository root. Prepare the local export, Chromium and Portuguese OCR data according to the project instructions. Run each density separately with no HOSTING_URL set.

```sh
AUDIO_DPR=1 npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
AUDIO_DPR=2 npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
```

The initial 2× measurement did not include an idle phase. The revised diagnostic records at least three seconds of idle playback before the gesture. The 1× run produced data before timing out. The completed 2× comparison measured zero misses when stationary and 1,625 misses during 120 touch moves. See audio-observations.json. Do not interpret missed blocks as a count of audible interruptions or as a physical phone result. Checkpoint 41 in the guide records the remaining work.

## Checkpoint 42

Copy the two .mjs files from this directory to build/grid-evidence/ on the combined candidate. The local diagnostic prepares the loopback server gzip cache before launching a fresh game context. It counts WebGL clear calls as a rendering proxy and records each missed output block. Run each route separately.

```sh
AUDIO_ROUTE=within AUDIO_MOVES=60 npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
AUDIO_ROUTE=sweep AUDIO_MOVES=60 npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
```

The within-cell comparison on 6f0c0f9 recorded one WebGL clear and no missed blocks. The previous package recorded 60 clears and 837 missed blocks. The sweep crosses cells. Check its completion status separately before drawing any conclusions. An incomplete run counts as unverified. Keep the 150 ms setting. Phone listening and serial CI remain pending.
