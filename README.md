<img src=".claude-plugin/icon.png" alt="context-keeper icon" width="112" align="right">

# context-keeper

**Never lose work to AI context compaction** — in Claude Code, Cursor, Windsurf, Cline, Codex,
or any agent that can run a shell command or speak MCP.

When a Claude Code conversation fills the context window, it *compacts*: earlier messages are replaced with a summary. From then on Claude works from the summary — and decisions, constraints, and half-finished reasoning can silently vanish mid-task. `context-keeper` is a small plugin that makes that safe.

It does four things:

1. **Backs up every transcript before compaction.** A `PreCompact` hook copies the full conversation to `.context-keeper/transcripts/` the moment before it's summarized, so the raw record is never lost.
2. **Checkpoints session state to a file** you — and the next session — can trust: `/context-keeper:checkpoint`.
3. **Re-seeds a fresh session** with that checkpoint automatically (a `SessionStart` hook) and on demand: `/context-keeper:resume`.
4. **Encourages phase-sized work** so a task never outlives its context window: `/context-keeper:plan` and `/context-keeper:handoff`.

> Inspired by the workflow in the video *"Claude Compacting Conversation? Do This Before You Lose Your Work"* — plan in phases, save state to files, commit, and reset with a clean context instead of forcing a bloated conversation through compaction.

## Install

### Claude Code — the plugin (includes the automatic hooks)

Inside Claude Code:

```text
/plugin marketplace add pratikPSB/context-keeper
/plugin install context-keeper@context-keeper
```

Or from a terminal:

```bash
claude plugin marketplace add pratikPSB/context-keeper
claude plugin install context-keeper@context-keeper
```

### Any AI IDE — the CLI and MCP server

```bash
npm install -g agent-context-keeper
```

This installs two commands: `context-keeper` (the CLI) and `context-keeper-mcp` (the MCP
server). Then point your IDE at the MCP server — see [mcp/README.md](mcp/README.md) — and/or
[add the agent instructions globally](#use-it-globally-every-project).

Without npm, from a clone (the CLI needs only POSIX `sh`; it resolves its own location
through the symlink):

```bash
git clone https://github.com/pratikPSB/context-keeper.git ~/context-keeper
ln -s ~/context-keeper/bin/context-keeper ~/.local/bin/context-keeper
```

Supported on macOS, Linux and WSL. Native Windows is untested.

### Developing the plugin

```bash
claude --plugin-dir /path/to/context-keeper
```

Run `/reload-plugins` after edits to pick up changes without restarting. Run the test suite
with `npm install && npm test` (and `npm run test:pack` to test the packaged install).

The commands, skill and agent live in [`plugin/`](plugin/). That folder is also a standalone,
markdown-only edition of the plugin for the Claude plugin directory, which accepts hooks,
`bin/` and npm dependencies only from Verified organizations. The root plugin loads the same
files through the paths in `.claude-plugin/plugin.json` and adds the hooks. Check the
directory edition with:

```bash
claude plugin validate --profile directory --strict plugin
```

## Use it in any AI IDE

context-keeper isn't only for Claude Code. The durable state lives in a plain `.context-keeper/`
directory and the four workflows (checkpoint / resume / plan / handoff) work anywhere, through
three front-ends that all share **one implementation** ([`lib/core.sh`](lib/core.sh)):

- **Portable CLI** — [`bin/context-keeper`](bin/context-keeper). Pure POSIX `sh`, no runtime.
  Any agent that can run a shell command can use it:
  ```bash
  context-keeper template state               # print a blank template to fill in
  context-keeper checkpoint --file state.md   # save it (or '-' to read stdin)
  context-keeper resume                       # print the latest STATE.md (+ plan.md)
  context-keeper plan --file plan.md          # save a phased plan
  context-keeper list                         # list checkpoints & transcript backups
  ```
  Input is always explicit (`--file` or `-`), so an agent's shell never hangs waiting on
  stdin, and empty input is refused rather than overwriting a good checkpoint.
- **MCP server** — [`mcp/`](mcp/). Exposes `checkpoint`/`resume`/`plan`/`list`/`template` as
  MCP tools for **Cursor, Windsurf, Cline, GitHub Copilot (agent mode), Zed**, and any MCP
  client. Setup and per-IDE config: [mcp/README.md](mcp/README.md).
- **AGENTS.md** — [`AGENTS.md`](AGENTS.md). A drop-in convention any AGENTS.md-aware agent reads
  to learn the workflow and file format, no runtime at all.

### What's portable vs Claude Code–only

The **manual workflow** (checkpoint, resume, plan, handoff) and the `.context-keeper/` file
format are fully portable. The **automatic** parts — backing up the transcript the instant
before compaction, and re-injecting your checkpoint when a session starts — rely on Claude
Code's `PreCompact` / `SessionStart` hook events, which other IDEs don't expose. In those
editors, checkpoint explicitly at good moments (the CLI/MCP tool descriptions and
[AGENTS.md](AGENTS.md) say when).

## Use it globally (every project)

`AGENTS.md` covers one project. To give your agent the workflow in **every** project, add the
compact instructions block printed by `context-keeper instructions` (about 1.3 KB) to the tool's
global instructions:

| Tool | Global instructions | Add it with |
|---|---|---|
| Codex CLI | `~/.codex/AGENTS.md` (or `$CODEX_HOME/AGENTS.md`) | `context-keeper instructions >> ~/.codex/AGENTS.md` |
| Gemini CLI | `~/.gemini/GEMINI.md` | `context-keeper instructions >> ~/.gemini/GEMINI.md` |
| Windsurf | `~/.codeium/windsurf/memories/global_rules.md` — 6,000-character limit | `context-keeper instructions >> ~/.codeium/windsurf/memories/global_rules.md` |
| Cline | `~/Documents/Cline/Rules/` — a folder of rule files | `mkdir -p ~/Documents/Cline/Rules && context-keeper instructions > ~/Documents/Cline/Rules/context-keeper.md` |
| Cursor | Settings → Rules → User Rules — no file | `context-keeper instructions \| pbcopy` (macOS), then paste |
| Claude Code | — | Install the plugin: commands, a skill and the automatic hooks. |

Run each `>>` command once; running it again appends a second copy. For Windsurf, keep the
whole file under its 6,000-character limit — anything past it is ignored.

For MCP, register the server at user level (e.g. `~/.cursor/mcp.json`) so the tools exist in
every project — see [mcp/README.md](mcp/README.md).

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

- **Claude Code plugin + CLI:** Claude Code with plugin support (`/plugin`), or any shell. The
  hooks and `bin/context-keeper` are POSIX `sh` and use only standard tools (`sed`, `awk`, `cp`,
  `date`, `head`, `cut`). `jq` is used when present but is **not** required. No Node or Python
  needed.
- **MCP server (optional):** Node 18+ — needed only for the MCP tools. Its one external
  dependency (`@modelcontextprotocol/sdk`) is installed with the npm package; the plugin and
  CLI stay dependency-free.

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
