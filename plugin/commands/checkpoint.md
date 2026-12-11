---
description: Snapshot the current session's state to a durable file before context is lost to compaction.
argument-hint: [optional note about what to emphasize]
---

# Checkpoint the session

Capture everything needed to resume this work in a **brand-new session with an empty context window**. Assume the current conversation is about to be gone — summarized away by compaction — moments from now. The checkpoint file is the only thing that survives.

## Steps

1. Get the current date and time, formatted as `YYYYMMDD-HHMMSS`, for the snapshot filename.
2. Ensure `.context-keeper/checkpoints/` exists (relative to the project root).
3. Review what has actually happened in this session — files read/edited, decisions made, commands run, what worked and what didn't. Be specific and truthful; **do not invent progress.**
4. Write the checkpoint using the template below to **both**:
   - `.context-keeper/STATE.md` — the living checkpoint; overwrite it every time.
   - `.context-keeper/checkpoints/CHECKPOINT-<timestamp>.md` — an immutable snapshot.
5. Tell the user where it was written and give a one-line summary of the captured state.

If the user passed an argument, treat it as guidance on what to emphasize or include.

## Checkpoint template

```markdown
# Checkpoint — <timestamp>

## Task
<What we're building and why. The goal in 1-3 sentences.>

## Status
<Current phase / how far along. e.g. "Phase 2 of 4 — wiring the API layer.">

## Done this session
- <Concrete, verifiable things completed. Reference files and functions.>

## In progress
- <What is mid-flight, with its exact state. What's half-written, what's stubbed.>

## Next step
<The single, immediate next action. Concrete enough to start typing.>

## Key files & where things live
- `path/to/file` — <what it holds / why it matters>

## Decisions & rationale
- <Decision made> — <why, so it is not re-litigated later.>

## Open questions / blockers
- <Anything unresolved, waiting, or risky.>

## How to run / verify
<Commands to build, run, or test the current state.>
```

## After writing

- Once, remind the user that `.context-keeper/transcripts/` (and large snapshots) can be gitignored, while `STATE.md` is worth committing if they want the checkpoint in version control.
- Do **not** commit anything unless the user asks.
