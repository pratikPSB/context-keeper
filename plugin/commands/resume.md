---
description: Rebuild context from the latest checkpoint after a fresh start or compaction.
argument-hint: [optional path to a specific checkpoint snapshot]
---

# Resume from checkpoint

Reload the state saved by `/context-keeper:checkpoint` so you can continue exactly where the previous session left off.

## Steps

1. If the user passed a path argument, read that file. Otherwise read `.context-keeper/STATE.md`.
2. If no checkpoint exists:
   - Say so plainly.
   - Fall back to reconstructing context from the repository's current status, its last 20 commits, and its uncommitted changes, and offer to create a checkpoint with `/context-keeper:checkpoint`.
   - Stop here.
3. If `.context-keeper/plan.md` exists, read it too — it holds the phased plan and changelog.
4. Do **not** read files in `.context-keeper/transcripts/` (present only when transcript backups are enabled) unless the user explicitly asks — they are large raw transcripts. If deep recovery is needed, dispatch the `context-curator` agent to distill the newest one instead of reading it on the main thread.
5. Summarize back to the user, briefly:
   - **Task** — what we're building.
   - **Where we left off** — status + what was in progress.
   - **Next step** — the immediate action from the checkpoint.
6. Ask the user to confirm before proceeding, or just continue if the next step is unambiguous and low-risk.

Keep the summary tight — the point is to re-enter flow, not to re-read everything.
