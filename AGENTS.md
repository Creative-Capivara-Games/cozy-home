# Agent instructions — Cozy Home POC

Scope: this repository and the owner-approved issue. Do not modify other repositories, organization settings or shared assets without explicit approval. Use Conventional Commits and English for identifiers, code, commits, issue titles and technical documentation. Read README.md, the current issue and relevant documentation before implementing. Follow [the implementation runbook](docs/IMPLEMENTATION_RUNBOOK.md).

## Supervised autonomy
- When the owner warns that tokens or context are running out (for example, “os tokens estão acabando”), immediately use [checkpoint-handoff](.agents/skills/checkpoint-handoff/SKILL.md) to commit current task work locally and prepare the handoff. A hypothetical example or a request to configure the trigger does not activate it.
- Within approved scope, independently inspect, implement, validate, review and fix technical findings. Do not stop for routine implementation choices, focused checks or ordinary fixes.
- Escalate meaningful product/acceptance-criteria changes, architectural contract or dependency changes, persistence/schema or compatibility changes, security/credential/exposure decisions and new costs or quota commitments. Record the decision and obtain explicit owner approval before the affected work; continue independent approved work when safe.
- The primary agent owns the plan, integration, conflict resolution, verification and consolidated issue PR. Use native Codex subagents only when beneficial, following the runbook. Do not delegate approval or accountability.
- Open focused draft PRs; no automatic merge, public preview authorization or substitution of automated tests for physical-device acceptance. Do not close the issue before owner review.

## Implementation rules
- Godot 4.x with the repository-pinned version, typed GDScript where practical, Compatibility renderer and single-threaded Web. Test Web early.
- Prefer composition and data-driven Resources; separate UI, runtime state, content definitions and persistence. Avoid speculative systems, unnecessary singletons, plugin dependencies and over-generalization.
- Touch and mouse share one interaction path; no hover-only or keyboard-only critical actions. Handle cancellation, resize and touch scrolling.
- Each minigame owns its mechanics and reports completion via its stable contract. ActivityFlow coordinates completion/rewards; minigames never modify inventory/save directly. Preserve idempotent reward granting.
- Preserve stable IDs, typed Resources, schema-v1 and previous-save compatibility, coordinate validation, IndexedDB persistence, revision/CAS and conflict recovery. Do not change logical room geometry or persisted coordinates without approval.
- Brazilian Portuguese (`pt_BR`) is the source/default language. Use natural player-facing text in Godot translation catalogs with stable semantic keys, never localized strings as IDs or logic. Keep layouts flexible; defer additional translations/language selection to the final localization stage. Preserve the bootstrap fixture.
- No networking, ads, economy, open world, procedural stories or elaborate animation in the current POC without scope approval. Record approved deviations from scope, including engine, layout and tool choices.

## Cloud-first development (mandatory)
- Follow [cloud development](docs/CLOUD_DEVELOPMENT.md), [hosting decision](docs/HOSTING_DECISION.md) and [Web test contracts](tests/web/README.md). GitHub is the source of truth; use reproducible clean checkouts, pinned tools/templates and committed setup/build scripts, not previous workspace state.
- Stage required protected-path/test changes in a separate draft PR and validate them independently and with matching runtime as applicable. Obtain explicit approval before merging the protected changes, then update the runtime baseline and validate it independently. Never bypass trusted publishing.
- Use focused checks during development, then complete all mandatory validation on the integrated candidate. Preserve coverage, rendered assertions, the bootstrap fixture, one Playwright worker, 60-second scenarios, 15-minute jobs and sequential Build → Desktop → Mobile → Release gate. No arbitrary sleeps, masking retries, weakened assertions, improper skips or enlarged timeouts to obtain a pass.
- Preserve exact tested-artifact identity (commit, run ID, run attempt, checksums), trusted default-branch hosting, HTTPS verification and Firebase Hosting Spark. No paid upgrades or alternative hosting without owner approval.
- Keep PRs in draft until explicitly authorized for public preview; eligible non-draft PRs automatically publish after successful CI. Draft status and unlisted URLs are not access control. Never expose unapproved content (including through repository commits), credentials or secrets; use authorized secret stores. Owner performs account authorization. Report actual preview URL and identity or explicit blocker.
- Physical-phone review and final asset approval are separate human gates. Do not claim CI, deployment, device or artistic approval without evidence.

## Vila do Ipê v0.2

Start with [the current direction](docs/V02_DIRECTION.md) for artwork, portrait layout, story continuity and physical dimensions. Use the repository skills [cozy-art-production](.agents/skills/cozy-art-production/SKILL.md) for creating assets, [cozy-art-review](.agents/skills/cozy-art-review/SKILL.md) for reviewing them and [cozy-story](.agents/skills/cozy-story/SKILL.md) for residents and episodes. Run `node .agents/skills/cozy-art-review/scripts/review.mjs` from the root after changing artwork. Keep [the v0.2 manifest](assets/art/v02/manifest.json) and the matching content resources in sync. Track approvals separately from technical validation.

## Assets and audio
Read [the art/audio bible](docs/ART_AUDIO_BIBLE.md). Never ship unreviewed generated assets, copyrighted game sprites, exact character imitations or unknown-license audio. Maintain the manifest with origin, license/terms, prompt/model/version or generator/seed, dimensions, reference and approval status. Use approved generation tools only; do not assume ChatGPT image generation is available in Codex. Keep credentials outside the repository. Reject defects rather than hiding them with scaling. Prefer original synthesis for short SFX and record licensing before commercial use.

## Definition of done
Meet the issue criteria, resolve blocking findings, and document non-blocking findings and limitations. Link the issue and report actual validation commands, results, commit/run evidence, screenshots where applicable, preview URL or blocker, pending owner gates and the runbook's temporary delivery metrics. No unrelated changes, generated caches, secrets or large raw generation dumps. Mark placeholders explicitly. Keep main stable; merge only after explicit owner approval.
