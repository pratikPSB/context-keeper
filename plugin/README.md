# context-keeper

Never lose work to Claude Code's context compaction. When a long session fills its context
window, Claude Code summarizes earlier messages and detail is lost. context-keeper keeps the
durable state in files inside your project, so a fresh session can pick up exactly where the
last one stopped.

## What you get

| Component | What it does |
| --- | --- |
| `/context-keeper:plan` | Breaks a goal into phases small enough to finish in one session. Writes `.context-keeper/plan.md`. |
| `/context-keeper:checkpoint` | Snapshots the session — task, status, next step, decisions and their rationale — to `.context-keeper/STATE.md` plus a timestamped copy. |
| `/context-keeper:resume` | Reloads the latest checkpoint and plan in a fresh session. |
| `/context-keeper:handoff` | Wraps up a phase: refreshes the checkpoint, updates docs, proposes a commit (never commits on its own). |
| `context-management` skill | Prompts Claude to checkpoint proactively before context-heavy work or after key decisions. |
| `context-curator` agent | Distills git state and existing checkpoints into a fresh `STATE.md` off the main thread. |

## Files it writes

```text
.context-keeper/
├── STATE.md          # the living checkpoint (overwritten)
├── plan.md           # phased plan + changelog
└── checkpoints/      # immutable timestamped snapshots
```

Commit `STATE.md` and `plan.md` if you want the trail in version control.

## Full edition

This marketplace edition contains only commands, a skill and an agent. The full edition adds
automatic transcript backups before every compaction, a CLI and an MCP server for other AI
IDEs. See the [project repository](https://github.com/pratikPSB/context-keeper) for details.

## License

MIT
