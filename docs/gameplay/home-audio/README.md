# Local Home audio diagnostic

This measurement is separate from the 85 browser cases. It observes missed output blocks in Godot's Web audio processor while dragging the sofa. The drag test confirms nonzero audio and checks that the game actually committed the sofa to the last floor row. A completed observation may still report starvation.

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

The within-cell comparison on 6f0c0f9 recorded one WebGL clear and no missed blocks. The previous package recorded 60 clears and 837 missed blocks. The sweep crosses cells. Check its completion status separately before drawing any conclusions. An incomplete run counts as unverified. Keep the 150 ms setting. See checkpoint 43 for the follow-up.

## Checkpoint 43

The same local Web package (6f0c0f9, local run 3, attempt 1) completed both the 60-move and 120-move sweeps without a missed block on a fresh worker. This does not establish continuity on phones. The earlier worker lost 1,142 blocks during the 60-move sweep. All completed gestures saved the sofa in the expected floor cell (14, 40).

### Controlled load

Use the same local setup as above. The diagnostic uses one worker. It applies Chromium's renderer slowdown after game startup and before the idle sample. This setting does not model a particular device. The comparison build was exported from a clean, disposable copy of 6f0c0f9 with only `driver/output_latency.web` changed from 150 to 300. It was never selected for either PR.

```sh
for rate in 1 4 8; do
  AUDIO_CPU_RATE=$rate AUDIO_MOVES=120 AUDIO_ROUTE=sweep npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
done
AUDIO_CPU_RATE=8 AUDIO_MOVES=120 AUDIO_ROUTE=within npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
AUDIO_ROUTE=mute npx --no-install playwright test --config build/grid-evidence/audio.config.mjs
```

All idle samples had zero missed blocks. Each row below shows one 120-move sweep. The processor reported 44.1 kHz stereo, 128 frames per block. The last column uses the audio clock to estimate the fraction of output time lost, rounded to one decimal place. Runs varied in length and host load. Treat these as observations, not a latency guarantee.

| Run | Requested ms | CPU slowdown | Seconds | Missed blocks | Lost output |
| --- | ---: | ---: | ---: | ---: | ---: |
| cpu-1 | 150 | 1× | 5.49 | 0 | 0.0% |
| cpu-4 | 150 | 4× | 6.36 | 52 | 2.4% |
| cpu-8 | 150 | 8× | 7.23 | 467 | 18.8% |
| compare-300-8 | 300 | 8× | 8.68 | 729 | 24.4% |
| compare-150-8 | 150 | 8× | 6.61 | 581 | 25.5% |
| compare-300-4 | 300 | 4× | 7.25 | 471 | 18.9% |
| compare-150-4 | 150 | 4× | 6.63 | 286 | 12.5% |

At 8× slowdown the within-cell control needed one WebGL clear and lost zero blocks over 4.37 seconds. Both cross-cell sweeps at 150 ms lost blocks. A clear is a rendering proxy. The worklet reports the maximum observed gap between chunk arrivals and the nominal ring capacity. The buffer can drain before that capacity is reached when refills are partial.

### Settings

The mute route uses the 390 × 844 menu and the music row in Settings. It measures from trusted pointer release to a change in the stream output that remains stable for 200 ms. The threshold is 0.0001 in absolute sample amplitude. The observed times exclude downstream speaker latency. The one-shot measurements at normal speed were 192 ms to mute and 177 ms to resume at 150 ms, compared with 372 ms and 363 ms at 300 ms.

Retain 150 ms. Doubling the buffer still allowed starvation under load and added about 180 ms to the controls. Keep the continuous stream and independent sample effects. Repeat the comparison by ear with the grid build on a physical phone, including pickup, release, backgrounding and recovery.
