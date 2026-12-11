# Cloud-first development and delivery

Status: CH-00A was validated and integrated. CH-00B adds GitHub Actions and Firebase Hosting Spark. Hosted verification awaits an owner-created project and deployment credentials. The objective is a complete normal development cycle from a phone, with no local computer or graphical Godot editor required. Mobile-first product design, web-first distribution, data-driven content and AI-assisted production remain unchanged.

## Workflow
1. Product owner selects an issue and starts a Codex Cloud task against this private GitHub repository.
2. Codex reads AGENTS.md and relevant docs, works on a feature branch, runs tests, commits changes and opens a PR. GitHub is the source of truth; new tasks must be reproducible from a clean checkout.
3. GitHub Actions validates the project, exports Web and runs browser smoke tests; failed checks block approval and deployment wherever supported.
4. Firebase Hosting Spark serves the exact tested Web artifact over HTTPS. Main uses the live channel. Eligible non-draft same-repository PRs containing only owner-approved public content use separate preview channels identified by commit and PR.
5. Owner opens the actual preview on a phone, tests gameplay, reviews visual/audio quality and returns screenshots and feedback through the PR/Codex task.
6. Codex updates the branch; CI and preview repeat. Human approval is required before merge. Verify stable deployment and clean up closed/merged PR previews.

## Phase 0 — before gameplay
- [CH-00A / #9](https://github.com/Creative-Capivara-Games/cozy-home/issues/9): reproducible Codex Cloud/Godot setup and minimal interactive scene.
- [CH-00B / #10](https://github.com/Creative-Capivara-Games/cozy-home/issues/10): GitHub Actions, Firebase Hosting Web deploy, and preview channels.
- [CH-00C / #11](https://github.com/Creative-Capivara-Games/cozy-home/issues/11): validate the full loop on a real phone with feedback and a second deployment.

Exit gate: an actual accessible HTTPS preview of the minimal scene, successful CI, real phone touch interaction, feedback-driven revision, verified stable deploy and preview cleanup (or owner-approved documented workaround). No claim of end-to-end success without evidence. Art reference planning may proceed in parallel; gameplay starts after this gate.

## Reproducible Godot tooling

### Engine and Web export

Use **Godot 4.7.2-stable**, standard Linux x86_64 build `4.7.2.stable.official.ed1daf0bf`, and the official `4.7.2.stable` export templates. This stable maintenance release supports GDScript, Compatibility/WebGL 2.0, and single-threaded Web export. The exact pin keeps the editor and runtime templates aligned. Single-threaded Web simplifies static hosting and avoids the need for cross-origin isolation headers. See the [Godot release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) and [Web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).

The bootstrap is a centered Control layout. It uses a temporary 360 × 360 logical canvas with `canvas_items` and `expand` so the card can fit portrait and landscape. A built-in Button drives one `pressed` handler for mouse and touch. The layout, copy, and panel colors are placeholders for Phase 0.

### Dependencies and network

- Linux x86_64 with glibc, Bash, curl, CA certificates, unzip, GNU coreutils, grep, and util-linux (`flock`). Git or an authorized Codex checkout supplies the source. On Debian and Ubuntu, the corresponding packages are `bash ca-certificates coreutils curl grep unzip util-linux`. The tested cloud image already provided them.
- Allow HTTPS GET requests to `github.com` and its release download redirect host `release-assets.githubusercontent.com` during setup. The two pinned archives total about 1.36 GB. Keep at least 2 GB available for downloading the archives and staging the install.
- For a restricted runner, stage the unmodified Linux editor ZIP and standard export template TPZ under their upstream filenames through an approved transfer. Run `GODOT_ARCHIVE_DIR=/absolute/path/to/archives ./tools/setup.sh`. Both modes verify the pinned SHA-512 values from the official release before extraction. Setup installs the binary and the single-threaded release and debug Web templates under `.tools/godot/` and removes its temporary downloads.
- After setup, import, tests and export run without network access. For browser smoke tests, use a WebGL 2.0 browser and serve the complete output over HTTP on loopback or HTTPS for a remote preview. Use `application/wasm` for the WebAssembly file.

### Commands

Run from the repository root in the Linux cloud task.

```sh
./tools/setup.sh
./.tools/godot/godot --version
./tools/build.sh all
```

`all` runs import, the test runner, and release export. The individual targets are `./tools/build.sh import`, `./tools/build.sh test`, and `./tools/build.sh web`. The last two import first, so they also work from a fresh checkout. The build script checks process exit status and Godot's error output, bounds execution time, and verifies nonempty HTML/JS/PCK/WASM files and the PCK/WASM signatures before publishing `build/web/`. The `.godot/`, `.tools/`, and `build/` directories and export credentials stay out of Git.

For direct checks after setup, run:

```sh
./.tools/godot/godot --headless --path . --editor --import
./.tools/godot/godot --headless --path . --check-only --script res://scenes/shell/bootstrap.gd
./.tools/godot/godot --headless --path . --check-only --script res://tests/run_tests.gd
./.tools/godot/godot --headless --path . --quit-after 2
./.tools/godot/godot --headless --path . --script res://tests/run_tests.gd
```

Use `./tools/build.sh web` for export and artifact verification. Its exporter invocation is `godot --headless --path <checkout> --export-release Web <staging-directory>/index.html` with the repository's pinned executable.

### Cloud validation — 2026-12-05

On Debian 13 x86_64 in ChatGPT Work Cloud, a fresh checkout of the proposed source started without `.tools/`, `.godot/`, or `build/`. `./tools/setup.sh` downloaded and verified both official archives and installed `4.7.2.stable.official.ed1daf0bf`. The staged-archive setup path was also exercised in the working checkout. Shell syntax checks, `./tools/build.sh all`, both GDScript checks, and headless main-scene startup passed. The test runner passed six assertions covering initialization, release, repeated clicks, a click outside the button, and release outside the button. Git status remained clean after the run.

The Web export created the following files in `build/web/`. The checksums record that run. The working checkout and the clean checkout produced matching HTML, JS, and WASM checksums, while their PCK checksums differed.

| File | Bytes |
|---|---:|
| `index.html` | 5,292 |
| `index.js` | 279,815 |
| `index.pck` | 4,724 |
| `index.wasm` | 39,514,754 |
| `index.png` | 21,443 |
| `index.audio.worklet.js` | 7,298 |
| `index.audio.position.worklet.js` | 2,973 |

- SHA-256 `index.wasm` — `fc74679e3b97f76878947fcd4fbe1268cbfa6188182a2e33bbc3f5dc9bfa57d0`
- SHA-256 `index.pck` — `c498b84928f6f4985d00d4ac80fd5366250941a6bbc8852996c3a154d8780db5`

To inspect the live export, run the following command and open `http://127.0.0.1:8766/` in a browser on the same cloud runner.

```sh
python3 -m http.server 8766 --bind 127.0.0.1 --directory build/web
```

For this run, a temporary Playwright 1.62.1 script launched Chrome Headless Shell 151.0.7922.34 with software WebGL. It checked visible canvas text using screenshots and Tesseract 5.5.0, and captured JavaScript, console, and HTTP failures. Playwright's standard browser download returned HTTP 403 from `cdn.playwright.dev`, and the system Chromium launcher had no binary. The official Chrome for Testing ZIP from `storage.googleapis.com` worked as a fallback. The server and browser ran in the same cloud command after a separate-command attempt returned connection refused. The permanent browser harness belongs to CH-00B.

| Browser check | Observed result |
|---|---|
| Desktop 1280 × 720, mouse | Counter showed 0 on load, 1 and 2 after two clicks, and 2 after clicking outside. |
| Emulated touch 390 × 844, DPR 2 | Two taps changed the visible count from 0 to 2. |
| Resize to 844 × 390 | The layout stayed usable and kept count 2. A further tap reached 3. |
| Web transport and runtime | WebGL 2.0 Compatibility initialized. HTML, JS, WASM, PCK, and support files served HTTP 200. WASM used `application/wasm`. The page ran with `crossOriginIsolated === false` and no JavaScript or console errors in either browser context. |

The browser evidence is from loopback and emulated input. Hosted HTTPS previews are part of CH-00B. Physical-phone validation is part of CH-00C.

## Delivery architecture

[Web CI](../.github/workflows/ci.yml) checks out the exact PR head or main commit and runs four sequential jobs. Each has a 15-minute limit.

1. **Build Web candidate** verifies the pinned Godot executable and templates, runs headless tests and artifact unit tests, and exports Web once. The `web-candidate-RUN_ID-ATTEMPT` archive contains `build/web` and its SHA-256 file manifest. Only main push builds can write the verified Godot toolchain cache.
2. **Validate desktop** downloads the candidate by the immutable artifact ID returned by Build, verifies the archive digest, unpacks only the allowlisted files and checks their manifest and build identity. It runs the desktop Playwright project and verifies the files again after the browser test.
3. **Validate mobile** waits for desktop to succeed and runs the mobile Playwright project against the same verified candidate. Both projects use one worker and a 60-second scenario deadline. Each saves a report and available failure evidence under `browser-PROJECT-RUN_ID-ATTEMPT`.
4. **web**, the aggregate release check, reports failure when a required job fails or skips. It exposes `hosting-RUN_ID-ATTEMPT` only after all required jobs succeed in the current attempt. It independently verifies and repackages the candidate's exact tested files and manifest in the existing hosting layout. The candidate and hosting ZIP hashes can differ because they are separate uploads.

For reruns, choose **Re-run all jobs**. GitHub can reuse outputs from earlier attempts on a partial rerun. Desktop and mobile require current-attempt predecessors, and the release gate requires all three current-attempt validations. A partial rerun that reuses upstream outputs fails before releasing an artifact. The verifier also binds the archive contents to the exact commit, PR, run ID and attempt. The existing Firebase workflow consumes only the matching `hosting-RUN_ID-ATTEMPT` archive and retains its original publication gates.

A content hash names the subdirectory with the original Godot export. The root landing page and `build-info.json` use `no-store`; versioned assets use immutable caching. Firebase serves only `build/web` and returns a missing resource as HTTP 404. Missing WASM or PCK files are not rewritten to the landing page.

[Firebase Hosting](../.github/workflows/hosting.yml) runs from the default branch after Web CI finishes. Only a successful run for the current main commit or a current, open, non-draft same-repository PR targeting main can publish. The preview gate excludes changes to the pipeline and its verification tools. The deployment job downloads and verifies the original CI archive and file checksums. It does not check out or run the PR's code. A Google Workload Identity Federation provider grants short-lived access to this workflow on main. The workflow uses the pinned Firebase CLI with Application Default Credentials so it can deploy tested bytes without keeping a service account key in GitHub. Hosted browser tests run separately from the credentials.

A preview channel uses `pr-NUMBER` with a three-day expiry and retains one previous release. Main retains two previous releases. A closed, merged or converted-to-draft PR triggers deletion from trusted base-branch code, with a current-state recheck before deletion; expiry handles a missed cleanup. Returning to ready-for-review triggers Web CI again. Each successful publication records the URL, commit, PR, CI run, content hash, and previous/current Firebase release IDs in the GitHub Actions summary. The HTTPS job checks build identity and saves screenshots, console errors, and per-resource transfer measurements. People with the URL can access Firebase previews and the live site. If private previews become a requirement, pause publication and select a provider with an access gate in front of the static files.

### Run the browser harness locally

Use Node 24.22.3 and Tesseract with English and Portuguese data (`tesseract-ocr-eng` and `tesseract-ocr-por` on Ubuntu). From the repository root:

```sh
npm ci --ignore-scripts
npx playwright install --with-deps --only-shell chromium
./tools/build.sh all
WEB_COMMIT="$(git rev-parse HEAD)" WEB_RUN_ID=1 WEB_RUN_ATTEMPT=1 \
  node tools/hosting/artifact.mjs prepare
npm run test:web
```

OCR reads individual labels and control positions from the Godot canvas without adding test code to the game. Tests exercise desktop mouse, emulated touch, mobile rotation, missing assets, MIME and cache headers. The loopback fixture offers gzip and measures first and repeat Chromium loads. Use `HOSTING_URL=https://YOUR_HOST.web.app npm run test:web` against an HTTPS deployment produced by this harness. Reports include loading, interaction and reload durations, transfer sizes, encoded and decoded bodies, and the source identity. Loopback and HTTPS runs use one Playwright worker so the software WebGL sessions and their downloads do not compete on the runner. After Web CI #31 exceeded its 60-second mobile test budget twice, the smoke is divided into three independent fresh-context scenarios per viewport: boot/transport and Settings; input/navigation and rotation; and actual state change followed by reload. Each repeats the artifact identity and transport assertions, checks browser errors, and retains its own 60-second limit. The reload scenario measures cold and repeat transfers in the same browser context, creates a real save in the Portuguese shell, and verifies enabled Continue after reload; mobile reload remains in landscape. The bootstrap input and reset assertions remain covered. The eight dedicated storage cases remain unchanged on loopback; the six smoke cases also run over HTTPS. No timeout, retry, dependency, runtime or publishing-policy changes.

### CH-02 test cutover

The CH-02 runtime activates the Portuguese path with the first-slice catalog. Browser saves belong to the current origin. The live site and each preview hostname have separate saves, and browser storage can be cleared. On the same origin, versioned asset directories share a save. The game uses an IndexedDB transaction to update both slots and confirms only after `oncomplete`. Concurrent stale writes and failed transactions leave the committed data intact. Native writes use the engine's file flush and rename support. Full disk synchronization guarantees depend on the host filesystem.

The protected test changes land while the CH-01 English shell is live. The browser suite validates the entry scene against the PCK, then selects English or Brazilian Portuguese from the single shell catalog packed at `content/ui/shell.en.po` or `content/ui/shell.pt_BR.po`. The Portuguese catalog and `content/first_slice.tres` must ship together. The headless runner checks the project translation setting and catalog on disk. Verify the English live build with the updated HTTPS job after this test PR merges, then base the runtime PR on that main commit. The existing preview rules apply to both PRs.

The Brazilian Portuguese suite expects `Novo jogo`, `Continuar`, `Configurações`, `Fechar`, `Casa`, `Inventário` and `Vizinhança`. Chromium uses an English browser locale to exercise the game's default. The reload smoke starts with `Nenhum jogo salvo`, creates a game, reloads, and verifies that Continue is enabled. Separate loopback tests use fresh browser contexts to verify the stored starter state and actual Continue navigation, corrupt-primary recovery (`Progresso recuperado`), an unsupported newer save (a status containing `versão mais recente`), and blocked storage (`Armazenamento indisponível`). The full Continue round-trip and injected-storage cases remain separate from the smoke scenarios. HTTPS still verifies that New Game makes Continue available after a real reload. Until the runtime lands, the CH-01 navigation and bootstrap fixture remain active, and the CH-02 storage cases report explicit skips.

The save checks use these integration points:

- JSON schema v1 carries `schema_version`, a positive integer `revision`, and the arrays `owned_item_ids`, `completed_activity_ids` and `placements`. Starter IDs are `sofa`, `fixed_shelf`, `plant` and `floor_lamp`. Activity `davi_show_poster` grants `framed_show_poster` once.
- The Web storage tests read the serialized JSON from IndexedDB database `cozy-home-saves`, object store `slots`, keys `current` and `backup`. The round-trip reads storage after the game confirms New Game. A valid backup repairs a damaged primary with its full snapshot, including revision, completed activities and reward ownership. The recovered activity is ineligible for another reward. Recovery does not create a new progress revision.
- A primary with a recognized save envelope and a schema newer than the supported version blocks Continue, even with a valid older backup. Leave both slots byte for byte intact. Treat a newer schema separately from corruption. In schema v1, missing required fields, invalid types, unknown or duplicate IDs, and mismatches between completed activities and their exclusive reward ownership make that snapshot invalid.
- Run native tests through `./tools/build.sh test` or `all`. The runner uses a disposable `user://` profile. It checks that `player_save.json` persists from the shell and supplies per-test directories for `player_save.json` and `player_save.backup.json` to the repository.
- The native contract instantiates `SaveRepository(catalog, directory)` and `GameSession(catalog, repository)` from `scripts/services/`. It awaits `start_new_game()`, `continue_game()` and `complete_activity(activity_id)`. The methods return `Error`, with `OK` for an accepted operation. Completion is successful after the new state is durable. Duplicate or unknown completions and failures to write return a non-success result. The test reopens the data and retries to verify that behavior across sessions.
- The concurrency test uses the same `GameSession` as the Web build. A test-only subclass of the native repository suspends the first call to `save(state: SaveState) -> Error` on a signal, then delegates to the real repository when released. The test calls completion again while that save is pending and checks that neither call reports success early, exactly one write succeeds, and the reloaded save still grants no duplicate. This covers the shared session logic at an asynchronous save boundary. Playwright separately exercises the browser's actual IndexedDB storage.

### Spark and Actions usage

Firebase documents 10 GB of stored Hosting content, up to 10 GB/month in Hosting transfer in the quota guide, and a 2 GB per-file limit. The product/pricing pages also advertise 360 MB/day. Confirm the applicable limits in the Spark project's console before relying on these values. Live and preview sites draw from the same project quota. A CDN cache hit can still count toward Firebase transfer, whereas browser cache reuse can eliminate the request. A new content identity changes Godot's versioned paths, so measure a cold load after each redeploy and compare the result to the previous release.

| Evidence | Where to record it |
|---|---|
| HTTPS URL, source identity, checksums | Firebase Hosting Actions summary and public `build-info.json` |
| Compressed transfer, cache headers, first and repeat loads | `network.json` in the hosted Playwright report, per desktop/mobile test |
| Transfer after a new deploy | Compare hosted reports for successive releases and record both release IDs |
| Total storage and delivered bytes, including previews | Firebase Console → Hosting → Usage, before/after deployment and preview cleanup |
| CI execution and billed minutes | GitHub Actions job timestamps and organization Settings → Billing and licensing → Usage |

### CH-00B local validation — 2026-12-05

- The cloud terminal verified the installed Godot and both official templates against the pinned extracted-file hashes. Headless import, six assertions and Web export passed. The local Firebase Hosting emulator with a demo project returned HTTP 200 and the configured MIME and cache headers. An absent WASM file returned HTTP 404.
- Both Chromium browser projects passed. Desktop mouse increments, emulated taps, screen resize and zero console/JavaScript errors were observed. The loopback fixture sent 10,185,394 bytes of gzip-encoded WASM for an uncompressed 39,514,754-byte file. Chromium reported 10,279,432 resource transfer bytes on the first load and 10,185,694 on the repeat load on both viewport configurations. The JS, PCK and splash came from cache on the repeat load. The WASM transferred again in this browser fixture, so do not assume a warm load eliminates its cost. Resource Timing covers the page's recorded versioned resources and excludes the navigation itself.
- The owner authorized public exposure of the Phase 0 prototype and confirmed that a Firebase project does not yet exist. URLs, actual provider usage, release retention, and redeploy measurements depend on the Spark project setup and subsequent CI runs. Loopback results describe the local HTTP fixture. GitHub Actions usage and the Firebase Usage dashboard have separate accounting.

References: [Firebase Hosting quotas](https://firebase.google.com/docs/hosting/usage-quotas-pricing), [Hosting product pricing](https://firebase.google.com/products/hosting), [channel management](https://firebase.google.com/docs/hosting/manage-hosting-resources), [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

## Quality gates and review
- CI: headless import, automated logic tests, Web export and Playwright smoke tests. Check console errors, mobile/desktop viewports, mouse/touch, button/loop completion and screenshots. Add feature-level tests and screenshot baselines after actual approval; tolerate no unreviewed baseline updates.
- PR description: linked issue, scope, test commands/results, commit identity, CI link, preview URL when available, screenshots, known limitations and manual checks. No automatic merge. Report blockers clearly.
- Human: real Android/iOS browser as available; touch responsiveness, layout, audio, performance and art quality. Simulated touch does not replace device testing. Owner explicitly approves gameplay and art; don't fabricate review.
- Assets: generation via approved APIs only if accessible from Codex; otherwise use approved external generation and repository upload, or reproducible procedural tools. See ART_AUDIO_BIBLE.md. Never assume ChatGPT image generation is available inside the Codex runtime; store keys only in authorized secret stores.
- No local-only build or manual GUI-only steps in the normal path; if a tool requires GUI, document a cloud-based alternative or blocker.

## One-time owner steps and evidence

1. In Codex Cloud on web or desktop, connect the authorized GitHub account and grant repository access to `Creative-Capivara-Games/cozy-home`. If the organization requires GitHub App approval, its owner must grant it. Select this repository in a private reusable environment. See [Cloud environments](https://learn.chatgpt.com/docs/environments/cloud-environments).
2. After the approved branch is available in the environment, set `./tools/setup.sh` as the install script from the repository root. Configure the two allowed release hosts listed above or stage the verified archives through the approved offline path. Publish the environment, start a fresh task with a checkout of the approved branch, and run `./tools/build.sh all`. Reuse the published environment for later tasks, including mobile.
3. Keep authentication in Codex's GitHub connection or approved provider secret stores. The CH-00A Work session could read the private repo and publish changes through the authorized GitHub connector. Direct `git clone` from its terminal and a `git ls-remote` probe against the configured cloud Git host both required credentials. The validation checkout was rebuilt locally from connector-fetched source at GitHub `main`, and its baseline tree SHA was confirmed against GitHub. A fresh task using an owner-published environment with the private repository attached remains to be verified.
4. Complete the Firebase authorization below. Record hosted evidence and owner acceptance in #10. Phone feedback and the next release belong to #11.

### Owner setup for Firebase Hosting

The owner approved public exposure of the Phase 0 prototype on 2026-12-05. Use an isolated Spark project for this prototype and keep billing disabled. The owner approved automatic previews of eligible non-draft PRs on 2026-12-05, replacing individual PR-number authorization. This does not authorize new classes of content: keep PRs with unapproved assets or other non-public content in draft and exclude such content from Web exports until owner approval. Draft is a publishing gate, not access control or a guarantee of immediate takedown.

1. On the phone, open [Firebase Console](https://console.firebase.google.com/), create a project and keep it on **Spark**. Analytics is optional. Use Hosting in the Build menu and record the Project ID and default Hosting Site ID. Verify Spark under Usage and billing. The GitHub workflow handles the first deployment.
2. Open [Google Cloud Console](https://console.cloud.google.com/) in desktop-site mode if needed. Select the same Firebase project. Enable Firebase Hosting API, Firebase Management API, IAM API, IAM Service Account Credentials API, and Security Token Service API as required. Stop if the console requests billing. Create a service account (for example `cozy-home-hosting`) with **Firebase Hosting Admin** for this project. Leave its Keys tab empty.
3. In IAM & Admin → Workload Identity Federation, create a global pool and an OpenID Connect provider. Use issuer `https://token.actions.githubusercontent.com`, the default audience, and attribute mappings `google.subject = assertion.sub` and `attribute.repository_id = assertion.repository_id`. Use this provider condition on a single line:

   ```text
   assertion.repository_id == '1484740604' && assertion.ref == 'refs/heads/main' && assertion.workflow_ref == 'Creative-Capivara-Games/cozy-home/.github/workflows/hosting.yml@refs/heads/main'
   ```

   Grant **Workload Identity User** on the service account to `principalSet://iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/POOL_ID/attribute.repository_id/1484740604`. Use the numeric Google Cloud project number. This binds the short-lived credential to the repository and trusted default-branch workflow. See [GitHub Actions workload identity](https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines#github-actions).
4. In GitHub, open the repository's Settings → Secrets and variables → Actions → Variables. Set the following repository variables. They are identifiers and owner controls, not credentials.

   | Variable | Value |
   |---|---|
   | `FIREBASE_PROJECT_ID` | Firebase Project ID |
   | `FIREBASE_HOSTING_SITE` | Firebase Hosting Site ID |
   | `FIREBASE_WIF_PROVIDER` | `projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/POOL_ID/providers/PROVIDER_ID` |
   | `FIREBASE_SERVICE_ACCOUNT` | Email of the Hosting service account |
   | `FIREBASE_SPARK_PUBLIC_APPROVED` | `true` after confirming the Spark project and public exposure. |

5. After review and integration of CH-00B, use the successful Web CI run on main to trigger the first verified live deployment. If CI ran before setup, re-run the complete Web CI workflow while the commit is still at the tip of main. For a preview, keep the same-repository PR in draft until its content is approved for public exposure, then mark it ready for review (or open an already eligible non-draft PR). Successful Web CI automatically triggers the preview; open the URL in the Firebase Hosting run summary. Existing non-draft PRs whose CI completed before this change need a new CI run. The old `FIREBASE_PREVIEW_PRS` variable is no longer read and may be removed. The CI/deployment workflow files must already be on main before this downstream workflow can run. Convert a PR to draft or close it to request automatic cleanup. If immediate takedown is required, remove the channel directly and verify deletion. Previously downloaded files may persist. To pause all publication, disable `FIREBASE_SPARK_PUBLIC_APPROVED`; this does not itself delete active channels.
6. Record the initial Firebase Hosting Usage and GitHub billing readings. Verify an authorized preview and a subsequent deploy through HTTPS, then compare the measured report and provider usage. Confirm that a failed CI run has no hosting publication. If users need strict preview access control or the free quota cannot support testing, keep publication disabled and report the blocker.

## Scope and budget
Phase 0 is a prerequisite, not an assertion of completed infrastructure. Track effort separately from the original provisional 50 team-hour gameplay estimate (CH-01 retains its timebox for the real shell; minimal bootstrap moves here). Re-estimate the one-week gameplay target after Phase 0, avoiding double counting. Record observed Spark usage and GitHub Actions consumption before expanding the private prototype audience.

## Phase 0 operational exit — 2026-12-05

- #9 closed after independent checkout via the authorized GitHub connector; direct terminal clone credentials remain unverified, accepted as a nonblocking alternative.
- #14 implemented CI and keyless Firebase Hosting. [Initial live deployment and HTTPS tests](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47562050404) passed. The Spark project is `cozy-home-b3df0` (billing disabled per owner setup).
- #15 proved [PR preview and hosted checks](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47563855460), physical Android portrait interaction (owner screenshot), [preview deletion](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47564308186), and [updated stable deploy](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47564532364) at `c6dc007cf61e965a1f8923140611222f04710147`. Stable: https://cozy-home-b3df0.web.app. Both hosted tests passed; per viewport transfer was 7,178,220 bytes cold and 7,096,089 repeat, excluding navigation. These are browser resource measures, not quota counters.
- Owner accepted #11 operational exit and deferred same-preview feedback/redeploy to CH-01. Manual landscape not evidenced. #10 remains open for actual provider quota/billed-minute readings and independent failed-CI negative deployment test. No billing enablement. See #10/#11 comments for evidence.
- The export preset and project entry still target the bootstrap counter. CH-01 prepares the shell tests before switching the entry scene. Protected-path changes (tests, tools, workflows, etc.) are not eligible for automatic previews.

## CH-01 test transition

The prep PR keeps the bootstrap as the entry scene and retains its six headless checks and both browser input paths. Headless validation requires the Web preset to select exactly the configured entry scene. The runner always exercises the bootstrap as a fixture. It also exercises the shell when the selected entry becomes `res://scenes/shell/game_shell.tscn`. The shell checks expect `MainMenu`, `Home`, `Neighborhood`, and `SettingsPanel` Controls and the navigation buttons named in [the runner](../tests/run_tests.gd). They exercise disabled Continue, cancellation by releasing outside a navigation button, and Settings returning to its origin and restoring focus from both the menu and Home.

The browser smoke can find repeated labels on the canvas. For shell actions it probes every OCR candidate and requires exactly one to show the pointing-hand cursor. Apply the standard Godot `CURSOR_POINTING_HAND` to the enabled navigation controls; headings can repeat the same text anywhere. Cursor probes locate the controls, and the mobile test still uses touchscreen taps for navigation. See [the Web test](../tests/web/web-export.spec.mjs). Measure the real shell against the existing 60-second test budget before the cutover.

Artifact preparation reads the selected entry from `project.binary` inside the Godot PCK and records `scene` (`bootstrap` or `shell`) in `build-info.json`. Trusted artifact verification reads the same setting from the unpacked PCK and rebuilds the expected metadata and manifest. Playwright also checks the actual served PCK before choosing an interaction suite. Missing, unsupported or conflicting identity fails verification. Previous deployments without this field use the earlier harness at their own revision. The fixed artifact inventory, content and file checksums, source identity, default-branch publishing workflow, and preview authorization rules remain in force.

### Measured baseline

On the same main source commit `cb641f2bacfb173b5950c4f4b3e301450aca291a`, both Web CI #7 attempts exported successfully in about 8 seconds. The first Playwright run hit the 60-second mobile test limit on reload. Its [Hosting run](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47565908245) skipped publication and HTTPS verification. The [second attempt](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47565700910/attempts/2) passed Playwright in 47.1 seconds. The [subsequent Hosting run](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47566613825) published that commit, but the old mobile check still saw the Godot splash on reload and failed HTTPS verification.

In the Work Cloud loopback comparison, the original suite took 16.0 seconds with two workers (13.7 s desktop, 14.5 s mobile) and 21.5 seconds with one worker (9.7 s desktop, 9.8 s mobile). Those runs show higher per-test time with concurrency on that runner. The updated fixture shares gzip work for the same immutable asset, and the browser test records stage durations. The 60-second per-test limit stays in place. Use the first post-merge Hosting run to measure the new serialized HTTPS smoke on GitHub Actions.

## CH-01 shell CI stabilization

The real shell at PR #17 head `7d1ccfbaa52e74ce56a5205f700704921b44a3cd` passed headless/export but failed both attempts of [Web CI #12](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47591001277) at the 5-second screenshot timeout using two workers. Diagnostic draft #18 changed only `workers: 1`; [Web CI #13 attempt 1](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47592593705/attempts/1) passed desktop/mobile in 32.9/39.8 s, and [attempt 2](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/47592593705/attempts/2) passed in 38.4/44.9 s. Both retained 22 headless assertions, three artifact tests, all browser checks, and unchanged 5-second screenshot and 60-second per-test budgets. These results support resource contention as a working hypothesis, not a proven Chromium root cause. Serialize browser projects for local and hosted checks. Review this infrastructure-only PR separately before updating the shell branch; do not merge the diagnostic draft or authorize its preview.
