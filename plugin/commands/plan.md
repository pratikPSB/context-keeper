---
description: Break work into session-sized phases with a changelog, so no single phase outlives its context window.
argument-hint: <the feature or goal to plan>
---

# Phased implementation plan

Turn a goal into an ordered set of phases, each **small enough to finish in one session** (before compaction hits) yet **valuable enough to stand on its own**. This is the plan the rest of the workflow checkpoints against.

## Steps

1. Determine the goal:
   - Use the goal passed with the command, if any.
   - Otherwise infer it from the current conversation.
   - If still unclear, ask the user one focused question before planning.
2. Think through the design first: what's being built, the core components, how they interact, dependencies, and what "done" looks like.
3. Write `.context-keeper/plan.md` using the template below.
4. Show the user the phase list and recommend starting Phase 1, checkpointing at the end of each phase with `/context-keeper:handoff` (or `/context-keeper:checkpoint` mid-phase).

## Plan template

```markdown
# Plan — <goal in a short title>

## Goal
<What we're building and why. 2-4 sentences.>

## Success criteria
- <How we'll know it's done and working.>

## Phases
### Phase 1 — <name>
- **Scope:** <small enough for one session>
- **Changes:** <the concrete edits/files>
- **Outcome:** <what works after this phase>
- **Status:** not started

### Phase 2 — <name>
- **Scope:** ...
- **Changes:** ...
- **Outcome:** ...
- **Status:** not started

## Changelog
- <timestamp> — <what changed> (fill in as phases complete)
```

## Sizing guidance

If a phase looks like it needs many files touched, long exploration, or more than roughly one focused session of work, **split it.** A phase you can't finish before compaction is too big — that's the whole problem this plugin exists to solve.
