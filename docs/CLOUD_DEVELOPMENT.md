# Cloud-first development and delivery

Status: the CH-00A bootstrap has been exercised in a cloud terminal. Reusable Codex environment setup and the CH-00B and CH-00C gates are tracked below. The objective is a complete normal development cycle from a phone, with no local computer or graphical Godot editor required. Mobile-first product design, web-first distribution, data-driven content and AI-assisted production remain unchanged.

## Workflow
1. Product owner selects an issue and starts a Codex Cloud task against this private GitHub repository.
2. Codex reads AGENTS.md and relevant docs, works on a feature branch, runs tests, commits changes and opens a PR. GitHub is the source of truth; new tasks must be reproducible from a clean checkout.
3. GitHub Actions validates the project, exports Web and runs browser smoke tests; failed checks block approval and deployment wherever supported.
4. Railway builds and serves the Web export over HTTPS. Main is the stable integration deployment; PRs use isolated previews where supported. Each preview must identify its commit and PR.
5. Owner opens the actual preview on a phone, tests gameplay, reviews visual/audio quality and returns screenshots and feedback through the PR/Codex task.
6. Codex updates the branch; CI and preview repeat. Human approval is required before merge. Verify stable deployment and clean up closed/merged PR previews.

## Phase 0 — before gameplay
- [CH-00A / #9](https://github.com/Creative-Capivara-Games/cozy-home/issues/9): reproducible Codex Cloud/Godot setup and minimal interactive scene.
- [CH-00B / #10](https://github.com/Creative-Capivara-Games/cozy-home/issues/10): GitHub Actions, Railway build/deploy and preview environments.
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

The browser evidence is from loopback and emulated input. Railway HTTPS previews are part of CH-00B. Physical-phone validation is part of CH-00C.

## Delivery architecture
Multi-stage Docker build: pinned Godot and export templates → import/export static web files → lightweight HTTP runtime (e.g. Nginx), listening on Railway PORT. Serve WASM with correct MIME type, provide health check, and avoid stale mixed-version asset caching. No game backend or database required for POC. Verify browser audio starts after user gesture and local save persists on same origin (preview origins have separate saves). Prefer single-thread export; if threading is introduced, validate required isolation headers and mobile support.

Railway: connect the existing account and private repository through authorized owner setup. Enable stable main autodeploy, HTTPS domain, PR Environments and Wait for CI where supported by the actual configuration; verify behavior rather than assuming. If native PR previews or CI gating are unavailable, implement a documented, CI-gated preview fallback with explicit cleanup and owner approval. Keep production/review secrets out of untrusted PR contexts. A private repository does not protect a deployed URL: require access controls or explicit owner approval of exposure before publishing private content. Track costs, limit preview concurrency and remove unused environments.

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
4. For CH-00B, authorize the Railway GitHub integration and configure secrets, domains, previews, and access protection. Record CI, stable and preview URLs, the tested browser and device, cost observations, remaining issues, and owner acceptance here or in CH-00C.

## Scope and budget
Phase 0 is a prerequisite, not an assertion of completed infrastructure. Track effort separately from the original provisional 50 team-hour gameplay estimate (CH-01 retains its timebox for the real shell; minimal bootstrap moves here). Re-estimate the one-week gameplay target after Phase 0, avoiding double counting. Railway plan, cost, public URL, and deployment configuration will be assessed in CH-00B.
