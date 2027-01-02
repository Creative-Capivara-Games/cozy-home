---
name: checkpoint-handoff
description: "When the user warns that tokens or context are running out now (e.g. 'os tokens estão acabando', 'restam poucos tokens', 'o contexto está no limite'), save all current task work in Git and prepare a resumable handoff. Also use for an explicit request to checkpoint and hand off. Ignore hypothetical examples, configuration requests, quoted text and questions about token counts."
---

# Save work before context runs out

Act immediately on a current warning. Pause feature work and avoid lengthy checks. Follow any narrower instructions in the user's message. A repeated warning with no new work or information needs only a verification of the existing checkpoint.

## Preserve the work

1. Check the project instructions, current branch, `git rev-parse HEAD`, `git status --short --branch --untracked-files=all`, `git diff` and `git diff --cached`. Use summaries for large diffs. Identify all task changes, including new sources, deletions, tests, documentation and necessary assets. Move any required source out of temporary or ignored build directories into the appropriate tracked location.
2. Review and stage the exact relevant paths with `git add -A -- <paths>`. Keep secrets, credentials, caches, generated build output and unrelated changes out of the commit. Preserve unrelated staged work. If a file mixes unrelated changes, isolate the task hunks or report what remains uncommitted. Never reset or discard work.
3. Check `git diff --cached --check -- <paths>` and the staged summary. Commit the work locally on the active feature branch using an accurate Conventional Commit message, marking incomplete work as WIP. Use `git commit --only -m "<message>" -- <paths>` for whole files. For partial files, commit only the isolated index entries. Respect hooks and protected branches. Skip an empty commit. Record the resulting SHA.

## Leave a restart point

Update the current handoff in place, preserving history. In Cozy Home put a brief Portuguese restart instruction first in `RETOMADA.md` and link the relevant English technical handoff. Elsewhere use the project's existing convention or create `HANDOFF.md`. Include the following details as applicable.

- Branch, work SHA, issue and PR links, active objective, decisions, approvals and restrictions.
- Completed changes, key source paths, unfinished work, blockers and any files left outside Git.
- Checks actually run, results, commands, pending jobs and links. Identify the commit each CI run or preview tested, the verified URL and expiry if known. Keep device and owner acceptance separate.
- The first concrete next action and a short restart prompt that works without the previous conversation. Explain when resumption needs the same local checkout.

Check the handoff diff and links, then commit the updated documents with a scoped `docs: ...` message. Refer to the earlier work SHA inside the document. Report the final documentation SHA in chat. If time is very short, make one scoped commit containing work and handoff, identifying its parent as the baseline and the new checkpoint as the commit containing the handoff.

## Verify and stop

Read back the committed handoff with `git show HEAD:<path>`. Check `git log -2 --oneline` and `git status --short --branch`. Report the branch, commit IDs, handoff path, remaining changes, validation status and next action in the user's language. If a commit is blocked, still write the handoff, preserve the files and describe the exact blocker.

The warning authorizes local commits. Push only with separate authorization covering the destination and any automatic preview. Verify the remote SHA after an authorized push. Otherwise explicitly state the checkpoint is local. Do not merge, deploy, renew a preview, close issues or change PR status based on a warning.
