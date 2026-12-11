---
description: Wrap up a work phase — refresh the checkpoint, update docs, and prepare a commit — before resetting to a clean context.
argument-hint: [optional summary of what this phase accomplished]
---

# Handoff & reset

End-of-phase wrap-up. The goal: leave the work in a state where a fresh session (yours or a teammate's) can pick it up cleanly, then reset to an empty context window.

## Steps

1. **Refresh the checkpoint.** Update `.context-keeper/STATE.md` to the final state of this phase (same template as `/context-keeper:checkpoint`), and write a timestamped snapshot in `.context-keeper/checkpoints/`.
2. **Update the plan.** If `.context-keeper/plan.md` exists, mark the completed phase's status as done and add a changelog line describing what changed.
3. **Update project docs.** If the repo has a `README.md`, `CHANGELOG.md`, or similar, update them to match the new reality. Keep it accurate — don't document features that aren't there.
4. **Prepare the commit.** Show the user:
   - The repository's status and a short summary of the diff.
   - A proposed, conventional commit message describing the change (focused on *what changed and why*).

   Then **ask the user to confirm before committing.** Do not commit or push on your own — the user drives that. Respect whatever commit conventions and attribution the user's environment already uses.
5. **Reset advice.** Once committed, tell the user they can safely start a fresh session and run `/context-keeper:resume` to reload — a clean context beats a compacted one.

## Why reset instead of pushing through

A compacted conversation is a lossy summary of what you said; a fresh session seeded from `STATE.md` and the committed code is lossless. When a phase is done, resetting is almost always better than letting the window fill.
