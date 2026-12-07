## context-keeper — don't lose work to context compaction

Long sessions get compacted (summarized) and detail is lost. Keep durable state in files with
the `context-keeper` CLI (or its MCP tools, if they are connected). State lives in
`.context-keeper/` at the project root.

- **At session start, or after the conversation was summarized:** run `context-keeper resume`
  and continue from the checkpoint it prints. If there is none, rebuild context from
  `git status`, `git log` and `git diff`.
- **Checkpoint proactively** — after substantial work, before a context-heavy operation
  (large refactor, reading many files, a long debug loop), when the user says context is
  filling or work was lost, and right after an important decision:
  1. `context-keeper template state` prints the template.
  2. Fill it in truthfully — never record progress that didn't happen.
  3. Save it with `context-keeper checkpoint -` and the filled template as a heredoc on stdin.
- **Plan large work in session-sized phases:** `context-keeper template plan`, then
  `context-keeper plan -` with the filled plan on stdin.
- **At a phase boundary:** save with `context-keeper handoff -`, update the docs, and propose
  a commit — never commit or push without the user's approval. Then suggest a fresh session
  that starts with `context-keeper resume`.
