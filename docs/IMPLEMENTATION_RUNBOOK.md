# Implementation runbook — first playable slice

Status: proposed execution plan for human review. No authorization to begin gameplay before both gates.

## Entry gate
- Phase 0 operational gate accepted: #9/#11 closed, #10 residual quota and negative-case checks remain open. See CLOUD_DEVELOPMENT.md and HOSTING_DECISION.md. Verify same-preview feedback/redeploy during CH-01, as approved in #11.
- Review PR #13 and approve creative scope, particularly Davi/Nataliana and fixed shelf (five movable objects). A.9 original inputs and deterministic replay are now in GitHub; runtime asset approval remains part of #6/#7. Merge only with human approval.
- README.md, ARCHITECTURE.md and AGENTS.md are reconciled with the validated main in PR #13. Verify issue criteria and agree capacity/timebox before #1. Do not start gameplay on an unmerged draft or make speculative changes to Phase 0.

## Work order
Use one feature branch and PR per issue from the approved integration baseline; do not merge automatically. Reuse the pinned project and CI. CH-01 establishes shell and contracts; CH-02 centralizes typed definitions and save/reward. CH-03, CH-04 and CH-05 can proceed in parallel after shared contracts stabilize; CH-06 art review can overlap from day 1; CH-07 audio after shell. CH-08 integrates all approved changes and runs gates. Avoid overlapping edits to shared files; document explicit dependencies and use placeholders until assets approved.

| Issue | Deliverable | Provisional team-hours |
|---|---|---:|
| #1 CH-01 | Start/continue, Home/Neighborhood shell, reusable theme/layout, responsive input and navigation contract | 5 |
| #2 CH-02 | Item/room/activity Resources, versioned save, ownership/reward and completion contracts | 5 |
| #3 CH-03 | Room, inventory, five movable items and fixed shelf (if approved), invalid rollback and restore | 10 |
| #4 CH-04 | Davi's configurable 6–9-piece poster puzzle | 4 |
| #5 CH-05 | Nataliana's configurable three-target search | 4 |
| #6 CH-06 | Approve/rework/promote A.9 art, two portraits and activity contexts | 12 |
| #7 CH-07 | C music candidate, 5–8 cues, independent controls and Web audio check | 3 |
| #8 CH-08 | Both loops, QA, external pilot and isolated third encounter experiment | 7 |

Total 50 gameplay team-hours remains the historical provisional timebox. Re-estimate after gates and available capacity; count human review and rework, not just machine timings. If behind, reduce optional animation, illustrated map, elaborate dialogue or soundtrack complexity before cutting either core loop. Do not omit physical phone review.

## Codex task prompt template
Work on Cozy Home issue #<number>, after verifying the entry gate and dependencies in this runbook. Read AGENTS.md, README.md, issue body, BACKLOG.md, GAME_DESIGN.md, ARCHITECTURE.md and the relevant creative/validation documents. Start from the approved integration baseline; inspect existing work and avoid duplicate implementations. Briefly state intended plan and dependencies, then implement only this issue. Use typed GDScript, composition and data-driven Resources where useful. Preserve stable IDs, save/reward contract, touch/mouse parity and existing cloud tooling. Use reviewed assets or explicit placeholders; never assume style approval equals commercial clearance. Do not include experiment sources in Web runtime. Do not add speculative features. Run relevant unit/headless/export/browser tests with actual commands and report failures. Record commit SHA, PR preview URL or blocker, screenshots when applicable, and actual human/elapsed effort if known. Open a focused PR referencing the issue; leave merge and physical-phone approval to the owner. Report what remains unverified; do not close the issue before review.

### Issue-specific instructions (append to template)
- #1: Home and Neighborhood, minimal start/continue/settings; no decoration logic or minigame implementation. Define scene routing and input integration points. Plan transition of the bootstrap-specific export preset and headless/browser harness; preserve smoke coverage, and account for the protected-path preview restriction (review a staged infrastructure/test update or owner-approved alternative; never bypass trusted publishing). Verify feedback-driven redeploy on a real CH-01 change.
- #2: stable IDs, typed content configs, local save schema/validation and idempotent reward save before reveal. Test missing/corrupt/invalid data and duplicate completion.
- #3: separate visual and authoritative placement state; use valid surface regions, touch/mouse drag, cancellation and invalid rollback; fixed shelf if approved. Persist confirmed positions, restore after reload; no physics or rotation.
- #4: configure rectangular puzzle pieces via Resources, no timer/rotation, completion/cancel signals, central reward service only.
- #5: static scene and three distinct target regions configured via Resources, forgiving touch, optional hint, completion/cancel signals; no direct inventory changes.
- #6: rebuild A.9, evaluate candidates in context, record provenance, approval and rework; promote only approved runtime PNGs. Produce needed two portraits and activity art; no extra rooms or characters. Never claim unavailable generation metadata.
- #7: replay original audio scripts, audition selected C arrangement and 5–8 cues; loop/levels and browser gesture, separate music/SFX settings; actual physical phone listening is a human gate.
- #8: verify complete loops, no duplicate reward/save loss, phone and desktop browser, CI and preview; isolate Dona Bia's third encounter as a configuration test outside initial catalogue; record time and core edits. Follow PRODUCT_VALIDATION.md and report pilot observations, not fabricated user testing.

## Exit gate
Review BACKLOG.md and PRODUCT_VALIDATION.md, evidence and unresolved blockers. Use a separate decision record for expansion, iteration or pause. No monetization or new product systems in this slice.
