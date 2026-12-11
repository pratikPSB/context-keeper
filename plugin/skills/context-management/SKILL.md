---
name: context-management
description: Preserve work across Claude Code's context compaction. Use when a coding session is running long, when substantial multi-step work is underway, when the user mentions compaction / context limits / losing work / "the conversation was summarized", or before context-heavy operations like large refactors or reading many files — to proactively checkpoint state, work in session-sized phases, and enable clean resumption.
---

# Managing context so compaction never costs you work

Claude Code compacts a conversation when the context window fills: earlier messages are replaced with a summary. From then on, the model works from the summary, not from what was actually said — so decisions, constraints, and half-finished reasoning can silently disappear. This skill is the discipline that prevents that.

## The problem, stated plainly

Compaction is lossy and it happens automatically. If the only record of an important decision or the current plan lives in the conversation, it can vanish mid-task. The fix is to keep the durable state **in files**, not in the chat.

## The workflow

1. **Plan in phases.** Break work into phases each small enough to finish in one session and valuable on its own. Use `/context-keeper:plan`. A phase you can't finish before compaction is too big.
2. **Checkpoint before you lose it.** Snapshot state to `.context-keeper/STATE.md` with `/context-keeper:checkpoint` — before context fills, before a risky/heavy operation, and whenever you've made decisions worth keeping.
3. **Use transcript backups if they exist.** Installs that include context-keeper's `PreCompact` hook copy the full transcript to `.context-keeper/transcripts/` before each compaction. Without that hook, the checkpoint is the only record, so checkpoint early.
4. **Resume clean.** In a fresh session, `/context-keeper:resume` reloads `STATE.md`. A clean context seeded from the checkpoint beats a compacted one.
5. **Hand off at phase boundaries.** `/context-keeper:handoff` refreshes the checkpoint, updates docs, prepares a commit, and sets up the reset.

## When to act proactively

Suggest or perform a checkpoint (don't wait to be asked) when:

- The session has done substantial work (many edits, long exploration) and isn't obviously about to finish.
- You're about to do something context-heavy: a large refactor, reading many files, a long build/debug loop.
- The user signals the window is filling, mentions compaction, or says work seems lost.
- A meaningful decision was just made that would be expensive to reconstruct.

Keep checkpoints **specific and truthful** — the next session acts on them. Never record progress that didn't happen.
