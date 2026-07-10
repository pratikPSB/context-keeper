# context-keeper

**Never lose work to Claude Code's context compaction.**

When a Claude Code conversation fills the context window, it *compacts*: earlier messages are replaced with a summary. From then on Claude works from the summary — and decisions, constraints, and half-finished reasoning can silently vanish mid-task. `context-keeper` is a small plugin that makes that safe.

It does four things:

1. **Backs up every transcript before compaction.** A `PreCompact` hook copies the full conversation to `.context-keeper/transcripts/` the moment before it's summarized, so the raw record is never lost.
2. **Checkpoints session state to a file** you — and the next session — can trust: `/context-keeper:checkpoint`.
3. **Re-seeds a fresh session** with that checkpoint automatically (a `SessionStart` hook) and on demand: `/context-keeper:resume`.
4. **Encourages phase-sized work** so a task never outlives its context window: `/context-keeper:plan` and `/context-keeper:handoff`.

> Inspired by the workflow in the video *"Claude Compacting Conversation? Do This Before You Lose Your Work"* — plan in phases, save state to files, commit, and reset with a clean context instead of forcing a bloated conversation through compaction.

## Install

### Test locally (no install)

```bash
claude --plugin-dir /path/to/context-keeper
```

Run `/reload-plugins` after edits to pick up changes without restarting.

### Install as a marketplace

```text
# inside Claude Code
/plugin marketplace add /path/to/context-keeper
/plugin install context-keeper@context-keeper
```

## Commands

| Command | What it does |
|---|---|
| `/context-keeper:checkpoint [note]` | Snapshot the current task, status, decisions, next step, and key files to `.context-keeper/STATE.md` (plus a timestamped copy). Do this before context fills or before a risky operation. |
| `/context-keeper:resume [file]` | Reload `STATE.md` (and `plan.md`) in a fresh session and summarize where you left off. |
| `/context-keeper:plan <goal>` | Break a goal into session-sized phases with a changelog, written to `.context-keeper/plan.md`. |
| `/context-keeper:handoff [note]` | End-of-phase wrap-up: refresh the checkpoint, update docs, and prepare a commit for you to confirm. |

## Hooks (automatic)

| Hook | Trigger | Effect |
|---|---|---|
| `PreCompact` | Right before any compaction (`auto` or manual `/compact`) | Copies the full transcript to `.context-keeper/transcripts/…jsonl` and tells you where. |
| `SessionStart` | `startup`, `resume`, or after `compact` | If a checkpoint exists for the project, injects it so Claude re-orients immediately. |

## Skill & agent

- **Skill `context-management`** — model-invoked; nudges Claude to checkpoint proactively when a session runs long or before context-heavy work.
- **Agent `context-curator`** — distills a large transcript backup or the repo's git state into a checkpoint *off the main thread*, so recovery doesn't burn your live context.

## Files it creates (in your project)

```text
.context-keeper/
├── STATE.md                          # living checkpoint (overwritten; the source of truth)
├── plan.md                           # phased plan + changelog (from /plan)
├── checkpoints/
│   └── CHECKPOINT-<ts>.md            # immutable snapshots
└── transcripts/
    └── <ts>-<sid>-<trigger>.jsonl    # pre-compaction transcript backups
```

**Version control:** `STATE.md`, `plan.md`, and `checkpoints/` are small and worth committing if you want the trail. `transcripts/` are large and private — add them to your project's `.gitignore`:

```gitignore
# context-keeper
.context-keeper/transcripts/
```

## Requirements

- Claude Code with plugin support (`/plugin`). Update Claude Code if you don't see the command.
- Hook scripts are POSIX `sh` and use only standard tools (`sed`, `awk`, `cp`, `date`, `head`, `cut`). `jq` is used when present but is **not** required. No Node or Python needed.

## How it fits together

```text
        work happens ─┐
                      ▼
   /checkpoint  ──►  .context-keeper/STATE.md ◄── context-curator agent
                      ▲                    │
   PreCompact hook ───┘ (transcript backup)│  SessionStart hook injects it
                                           ▼
   new session  ──►  /resume  ──►  continue with a clean context
```

## License

MIT © pratik bharad
