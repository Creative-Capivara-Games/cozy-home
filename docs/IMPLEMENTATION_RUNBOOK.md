# Implementation runbook — Cozy Home POC

Follow [AGENTS.md](../AGENTS.md) for standing rules, [cloud development](CLOUD_DEVELOPMENT.md) and [hosting decision](HOSTING_DECISION.md) for delivery contracts, and the current GitHub issue for task-specific scope and acceptance criteria.

## 1. Start from approved scope
- Verify the issue, dependencies, current main SHA, existing PRs and applicable design/architecture documents. Reuse existing work; do not implement on an unapproved dependency or duplicate a pending PR.
- Phase 0 operational exit was accepted in #11; creative handoff PR #13 is integrated. Retain #10 residual checks and the same-preview feedback/redeploy requirement from #11; verify current evidence rather than assume closure. [BACKLOG.md](BACKLOG.md) retains the historical 50 gameplay team-hour estimate and original sequencing, not a current commitment. Re-estimate against approved scope and capacity.
- State a short plan and any actual blockers. The approved issue authorizes routine technical work, not changes to product scope or the human gates in AGENTS.md.

## 2. Execute and delegate
Use one focused feature branch and consolidated PR per issue from an approved integration baseline, except for the required separate protected-test/infrastructure PR. Independent issue workstreams may proceed concurrently once dependencies and shared contracts are stable. Assign explicit file ownership and integration order; keep shared files under one writer. Stop affected work if a dependency or contract changes until reconciled; do not merge dependencies without owner approval.

Use native Codex subagents when the expected benefit exceeds coordination overhead:
- Prefer parallel exploration, diagnostics, test-failure analysis and independent review. Give each a bounded question, relevant paths and expected evidence.
- Delegate implementation only for disjoint owned files with stable interfaces and explicit integration expectations. Avoid concurrent writes to shared files and nested delegation that exceeds the limit.
- Start with at most three concurrent subagents per delivery; use fewer or none for small or serial work. Do not invent agent results or assume subagent support is available.
- The primary agent reviews outputs, resolves conflicts and integrates the final candidate. Parallel agent work does not authorize concurrent Playwright workers or overlapping resource-intensive validation on the same runner.

## 3. Validate incrementally, review by risk
During implementation run the smallest relevant checks (affected logic, headless tests, targeted browser scenarios as appropriate). Reuse the pinned tooling and valid local build outputs only when their source identity matches. Batch related fixes before full CI rather than trigger a complete run after every edit.

Before requesting delivery acceptance, run the complete mandatory validation for the integrated candidate, including required headless, export, artifact and desktop/mobile checks. Use the existing commands and suite in [cloud development](CLOUD_DEVELOPMENT.md) and [Web test contracts](../tests/web/README.md). Focused checks do not replace full validation; a changed candidate must satisfy the applicable full gate again. For protected changes, follow the separate staging and independent-validation rules in AGENTS.md. Do not bypass configured CI for documentation-only changes either.

Review against the issue and affected contracts. Blocking findings include unmet acceptance criteria, functional regression, data loss/incompatibility, security or artifact-integrity risks, missing mandatory evidence and architectural contract violations. Fix blockers within approved scope and validate again; escalate those requiring an owner decision. Record non-blocking observations with impact and suggested follow-up without halting delivery. Use evidence rather than repeated blind reruns to diagnose failures.

## 4. Deliver
Open or update the draft PR with scope, linked issue, concise changes, actual validation evidence (commands, candidate SHA, run links and outcomes), relevant screenshots, findings and remaining limitations. The primary agent owns the consolidated result and updates it after feedback. Keep the issue open through review.

After explicit owner authorization for public exposure, follow the existing trusted preview workflow; record the actual URL, tested artifact identity and HTTPS checks. Obtain physical-phone acceptance where applicable and artistic/audio approval for final assets. Automated results are not device acceptance. Only merge after explicit owner approval, then verify main CI/stable deployment and preview cleanup as applicable. Retain the original POC exit criteria in [PRODUCT_VALIDATION.md](PRODUCT_VALIDATION.md), including both core loops, third-encounter configuration experiment and actual playtest; expansion or monetization requires a separate decision.

## Codex task prompt
> Implement Cozy Home issue #<number>. Read AGENTS.md, this runbook and relevant issue-linked docs. Use the approved baseline and scope; implement, validate and review autonomously within those boundaries. Deliver a focused draft PR with evidence and remaining owner gates. Do not merge or publish without approval.

Put new task-specific constraints and acceptance criteria in the issue, not repeated permanent prompt instructions. Append only genuinely task-specific context not already in the issue (e.g., a confirmed baseline SHA or new owner decision).

## Three-delivery workflow trial
For the first three feature deliveries after this runbook is approved, add a compact section to each feature PR (including related protected PR evidence where applicable). Record observable values; use unknown/not available rather than invented estimates. Count a feature once, not each preparatory PR or CI attempt.

| Metric | Record |
|---|---|
| Delivery time | Issue authorization/start to first reviewable, validated draft; also record owner acceptance time separately if observable. Distinguish elapsed time from active effort and waiting where known. |
| Human interventions | Count decision/clarification requests and feedback-driven corrections; distinguish mandatory exposure/device/merge approvals from avoidable technical interruptions. |
| Validation failures | Failed local checks and CI attempts observed, classified as functional, infrastructure or other/unknown; include run links when available. |
| Rework | Correction cycles after the first reviewable candidate, cause and time if known; distinguish internal from owner-requested rework. |
| Subagent usage | Number, roles, peak concurrency and useful outputs; record observed benefit/cost or unknown, not hypothetical savings. |

Label the PR section `Workflow trial: N/3`, link the previous trial PR(s) where available and update the record through acceptance. After delivery three, summarize the three records in its PR or linked issue, compare comparable prior deliveries only where evidence exists, and recommend keeping, adjusting or ending the trial. No extra tooling, tracking service or mandatory ongoing metrics process.
