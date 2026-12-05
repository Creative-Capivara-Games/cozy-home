# Cloud-first development and delivery

Status: accepted project requirement; implementation and account setup pending. The objective is a complete normal development cycle from a phone, with no local computer or graphical Godot editor required. Mobile-first product design, web-first distribution, data-driven content and AI-assisted production remain unchanged.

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

## Reproducible tooling
Planned files: project.godot, export_presets.cfg, tools/setup.sh, tools/build.sh, Dockerfile, railway.toml, .github/workflows/ci.yml, tests/ and browser test configuration. Pin stable Godot 4 and matching export templates; Compatibility renderer, initially single-threaded Web export. Install dependencies in the cloud setup step and document required network access. Use repository-local scripts shared by CI, Docker build where practical and Codex. Commands below are illustrative until scripts exist:
```sh
godot --headless --editor --import
godot --headless --script tests/run_tests.gd
mkdir -p build/web
godot --headless --export-release "Web" build/web/index.html
```
Use headless exit codes and error logs; bound test runtime. Do not commit .godot caches, generated build outputs or credentials. Record exact tested versions in README and setup scripts. Store source assets and reproducible recipes in GitHub, not only in an agent workspace.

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
Connect Codex to GitHub, choose/configure environment and network policy; authorize Railway GitHub integration, configure secrets/domains/previews and protect access. These may require owner interaction via mobile browser; usability and permissions remain to be verified. Record actual links to CI, stable and preview deployments, tested browser/device, cost observations, remaining issues and owner acceptance here or in #11. Never include secrets.

## Scope and budget
Phase 0 is a prerequisite, not an assertion of completed infrastructure. Track effort separately from the original provisional 50 team-hour gameplay estimate (CH-01 retains its timebox for the real shell; minimal bootstrap moves here). Re-estimate the one-week gameplay target after Phase 0, avoiding double counting. No specific Railway plan, cost, engine patch version, public URL or provider configuration has been selected/validated yet.
