# context-keeper — agent instructions

This project uses **context-keeper** to survive AI context compaction. When a long session's
context window fills, the tool compacts (summarizes) it and earlier detail is lost. The defense
is to keep durable state in files, not in the conversation.

If you are an AI coding agent working in this repo, follow this workflow. It works in any IDE —
the durable state lives in `.context-keeper/`, which any agent can read and write.

## The `.context-keeper/` layout

```text
.context-keeper/
├── STATE.md                  # the living checkpoint — the source of truth (overwritten)
├── plan.md                   # phased plan + changelog
├── checkpoints/
│   └── CHECKPOINT-<ts>.md     # immutable snapshots
└── transcripts/              # raw transcript backups (large; gitignore these)
```

## Two ways to run the workflow

**A. The CLI** (recommended — it owns the files and the timestamping):

```bash
context-keeper resume                 # prints the latest STATE.md (+ plan.md)
context-keeper template state         # prints a blank template to fill in
context-keeper checkpoint - <<'EOF'
# Checkpoint — <timestamp>
...filled-in template...
EOF
context-keeper plan --file plan.md    # or '-' with a heredoc, like checkpoint
context-keeper list
```

Always pass content explicitly (`-` with a heredoc, or `--file PATH`). The `context-keeper`
command must be on your `PATH` — see the context-keeper README for installing it. If your IDE
speaks MCP, use the context-keeper MCP server instead; the tools are the same.

**B. Directly follow the file convention.** If you can't run a shell command, write the files
yourself using the templates below: overwrite `.context-keeper/STATE.md`, also save a copy to
`.context-keeper/checkpoints/CHECKPOINT-<timestamp>.md`, and put the plan in
`.context-keeper/plan.md`.

## When to checkpoint (do this proactively)

- The session has done substantial work and isn't obviously about to finish.
- Before a context-heavy operation: a large refactor, reading many files, a long build/debug loop.
- The user signals the window is filling, mentions compaction, or says work seems lost.
- Right after a meaningful decision that would be expensive to reconstruct.

Keep checkpoints **specific and truthful** — the next session acts on them. Never record
progress that didn't happen. Prefer primary evidence (the diff, the code) over memory.

## The workflow

1. **Plan in phases.** Break the goal into phases each small enough to finish in one session and
   valuable on its own. Save with `context-keeper plan`. A phase you can't finish before
   compaction is too big — split it.
2. **Checkpoint before you lose it.** Snapshot to `STATE.md` before context fills, before risky
   work, and whenever decisions worth keeping were made.
3. **Resume clean.** In a fresh session, `context-keeper resume` reloads `STATE.md`. A clean
   context seeded from the checkpoint beats a compacted one.
4. **Hand off at phase boundaries.** Refresh the checkpoint, update docs, and prepare a commit
   — but **do not commit or push unless the user asks.** Then the user can start fresh and resume.

## Templates

### STATE.md (checkpoint)

```markdown
# Checkpoint — <timestamp>

## Task
<What we're building and why. The goal in 1-3 sentences.>

## Status
<Current phase / how far along.>

## Done this session
- <Concrete, verifiable things completed. Reference files and functions.>

## In progress
- <What is mid-flight, with its exact state.>

## Next step
<The single, immediate next action. Concrete enough to start typing.>

## Key files & where things live
- `path/to/file` — <what it holds / why it matters>

## Decisions & rationale
- <Decision> — <why, so it is not re-litigated later.>

## Open questions / blockers
- <Anything unresolved, waiting, or risky.>

## How to run / verify
<Commands to build, run, or test the current state.>
```

### plan.md

```markdown
# Plan — <goal in a short title>

## Goal
<What we're building and why.>

## Success criteria
- <How we'll know it's done and working.>

## Phases
### Phase 1 — <name>
- **Scope:** <small enough for one session>
- **Changes:** <the concrete edits/files>
- **Outcome:** <what works after this phase>
- **Status:** not started

## Changelog
- <timestamp> — <what changed>
```

## Version control

Commit `STATE.md`, `plan.md`, and `checkpoints/` if you want the trail. **Gitignore
`transcripts/`** — they are large and may contain private conversation detail:

```gitignore
.context-keeper/transcripts/
```
