# Agent instructions — Cozy Home POC

Scope: this dedicated repository. Do not modify other repositories, organization settings or shared assets without explicit approval. Follow Conventional Commits. Use English identifiers, code, commits and issue titles. Brazilian Portuguese (`pt_BR`) is the game's default and source language from the next implementation task onward; externalize all user-facing text using stable keys. Do not create additional language translations or a language selector until the final localization stage. Read README and docs before implementing. Keep changes small; do not merge PRs automatically.

## Implementation rules
- Godot 4.x, GDScript typed where practical; Compatibility renderer; test Web early.
- Prefer composition and data-driven Resources; do not introduce manager singletons for every feature. Separate UI, runtime state, content definitions and persistence.
- Touch and mouse share one interaction path; no hover-only or keyboard-only critical actions. Handle cancellation, resize and touch scrolling.
- Each minigame owns its mechanics; reports completion through a stable contract, never modifies inventory/save directly. Unique reward granting is idempotent.
- Stable IDs for content and save data; version save schema; validate IDs and coordinates.
- Author UI, dialogue, item names, activity text and player-facing messages in natural Brazilian Portuguese. Use Godot translation catalogs and stable semantic keys, not localized strings as IDs or logic. Keep layouts flexible for future text expansion. Migrate the initial English shell to pt_BR at the next implementation gate with matching Web OCR assertions; stage protected test changes separately before the preview-eligible runtime change. Preserve existing smoke coverage and the bootstrap fixture.
- Prefer the simplest working implementation; no speculative systems, plugin dependencies or over-generalization.
- Do not add networking, ads, economy, open world, procedural stories or elaborate animation to week one.
- Record all decisions that deviate from scope, including engine version, layout and tool selection.

## Cloud-first development (mandatory)
- Read docs/CLOUD_DEVELOPMENT.md and docs/IMPLEMENTATION_RUNBOOK.md. Phase 0 operational exit was accepted in #11; residual checks remain in #10. Complete the creative gate before gameplay; validate a same-PR incremental preview during CH-01.
- GitHub is the source of truth: commit required source, configuration and reproducible scripts; never rely on local machine state or previous agent workspaces.
- Use pinned Godot and matching export templates, headless import/tests/export and shared setup/build scripts. Prefer Compatibility renderer and single-threaded Web initially.
- Feature branches and PRs, CI checks, Firebase Hosting Spark HTTPS preview (or owner-approved CI-gated fallback; see docs/HOSTING_DECISION.md); report actual preview URL and commit identity or explicit blocker. Keep main stable; human approval before merge.
- Test with Playwright mobile/desktop viewports, touch/mouse, screenshots and console errors. Real-phone review is a separate human gate. Do not claim CI, deploy or visual approval without evidence.
- Secrets only via authorized provider secret stores. Private repo does not mean private preview; protect access and clean up unused previews. Owner performs any account authorization needed. Keep PRs in draft until their exported content is approved for public exposure; eligible non-draft PRs automatically publish after successful CI. Never treat draft status or an unlisted URL as access control.
- Image generation inside Codex is conditional on approved tools/APIs being available; do not assume access to the ChatGPT image generator.

## Assets and audio
Read docs/ART_AUDIO_BIBLE.md. Never ship unreviewed generated assets, copyrighted game sprites, model outputs imitating exact characters, or unknown-license audio. Maintain manifest with origin, license/terms, prompt/model/version or generator/seed, asset dimensions, reference and approval status. Keep credentials outside repository. Reject visual defects rather than hiding them with scaling. Original synthesis is preferred for short SFX. Record licensing before commercial use.

## Definition of done
- Acceptance criteria met and linked issue updated.
- Test affected logic and manually test touch/mouse path as applicable; report what actually ran.
- Web smoke test for integration changes; attach test evidence, screenshots and actual preview link or blocker; do not claim tests or deploy passed without evidence.
- No unrelated file changes, generated cache, secrets, or large raw generation dumps.
- Human artistic approval for final assets; placeholders explicitly marked.
