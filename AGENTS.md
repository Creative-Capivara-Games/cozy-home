# Agent instructions — Cozy Home POC

Scope: this dedicated repository. Do not modify other repositories, organization settings or shared assets without explicit approval. Follow Conventional Commits. Use English identifiers, code, commits and issue titles; user-facing text externalized. Read README and docs before implementing. Keep changes small; do not merge PRs automatically.

## Implementation rules
- Godot 4.x, GDScript typed where practical; Compatibility renderer; test Web early.
- Prefer composition and data-driven Resources; do not introduce manager singletons for every feature. Separate UI, runtime state, content definitions and persistence.
- Touch and mouse share one interaction path; no hover-only or keyboard-only critical actions. Handle cancellation, resize and touch scrolling.
- Each minigame owns its mechanics; reports completion through a stable contract, never modifies inventory/save directly. Unique reward granting is idempotent.
- Stable IDs for content and save data; version save schema; validate IDs and coordinates.
- Prefer the simplest working implementation; no speculative systems, plugin dependencies or over-generalization.
- Do not add networking, ads, economy, open world, procedural stories or elaborate animation to week one.
- Record all decisions that deviate from scope, including engine version, layout and tool selection.

## Assets and audio
Read docs/ART_AUDIO_BIBLE.md. Never ship unreviewed generated assets, copyrighted game sprites, model outputs imitating exact characters, or unknown-license audio. Maintain manifest with origin, license/terms, prompt/model/version or generator/seed, asset dimensions, reference and approval status. Keep credentials outside repository. Reject visual defects rather than hiding them with scaling. Original synthesis is preferred for short SFX. Record licensing before commercial use.

## Definition of done
- Acceptance criteria met and linked issue updated.
- Test affected logic and manually test touch/mouse path as applicable; report what actually ran.
- Web smoke test for integration changes; do not claim tests passed without evidence.
- No unrelated file changes, generated cache, secrets, or large raw generation dumps.
- Human artistic approval for final assets; placeholders explicitly marked.
