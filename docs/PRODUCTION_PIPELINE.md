# Production and scalability validation — Phase A.9

Status: partial technical evidence, not a production gate pass. Selected creative styles: C Cozy Retro Hybrid for art and audio. Experimental outputs are not approved shipping assets.

## Offline replay experiment
A source-only bundle was assembled in ChatGPT from the prior two furniture image sheets, character concept board and five Python experiments plus an orchestration script. Python 3.13.5; Pillow 12.3.0, NumPy 2.3.5, SciPy 1.17.0; mockups depend on installed DejaVu fonts. Replay command: python reproduce.py. The run checks sprite RGBA, binary alpha, candidate dimensions and anchors, shared palette, 44.1 kHz PCM16 audio without full-scale clipping and 720x1280 static screen outputs. Two consecutive executions regenerated 47 matching SHA-256 files; 9 sprites, 3 music WAVs, 7 SFX WAVs, 6 static UI mockups. Stage durations (seconds): art 1.173/0.861; background 0.723/0.681; music 3.567/3.708; SFX 0.872/0.819; mockups 1.217/1.303. Mean sum 7.512 s. These are machine execution times, not human effort or generative latency. No fresh dependency install, cross-platform bit identity, Godot, browser or real phone test. A Pillow getdata deprecation warning occurred. The two art batches are not evidence of unrestricted independent image generation. Character portraits are concept-only. Commercial review pending.

## Handoff
Bundle cozy_home_a9_reproducible_pipeline.zip contains source inputs, scripts, pinned dependencies, README and validation_report.json (output hashes). At the time of this entry the bundle is a chat attachment; binary inputs and scripts have NOT been uploaded to GitHub. Transfer the bundle to Codex through an authorized file upload or owner-mediated repository commit, then place in an isolated experiment directory and exclude source sheets and mockups from game export. Verify hashes and replay in a clean cloud environment. Do not assume image generation is available in Codex. Never commit secrets. Track source/model/prompt/seed when available, license/terms and human approval per asset.

## Production contract
Use AI for complex original art, offline deterministic processing for extraction, normalization, anchors and palette; procedural patterns and backgrounds as appropriate. Use original deterministic audio synthesis. Preserve source recipes and manifest. Approve assets in game context on real phone; record rejections and iteration time. Promote only reviewed assets. Do not mandate a generalized pipeline or additional features before the first slice.

## Remaining validation
- Reconcile proposed Davi/Nataliana encounters and shelf policy with canonical game design and issues before implementation.
- Transfer source bundle into GitHub and reproduce in a clean cloud environment.
- Produce two usable portraits, first-slice activity backgrounds and final assets; review provenance and commercial rights.
- Measure full elapsed and human effort for one new configured encounter, including generation/rework/review/integration. Third encounter should not require core code changes. Record actual times; current evidence does not establish cost per accepted asset or 50-hour feasibility.
- Verify Godot Web import, real phone touch, visual legibility and audio loop/playback.
- Keep first slice at one room, six objects, two NPCs, two minigames, one music loop and 5–8 SFX. Additional experiment assets are not scope commitments. Re-estimate original 50 gameplay team-hours after creative and technical gates. No merge without team approval.
