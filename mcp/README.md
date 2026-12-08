# context-keeper MCP server

Exposes context-keeper as MCP tools so **any MCP-capable AI IDE** — Cursor, Windsurf, Cline,
GitHub Copilot (agent mode), Zed, and others — can checkpoint and resume work, so context
compaction never costs you progress.

The server owns no file logic: every tool shells out to the shared CLI
([`../bin/context-keeper`](../bin/context-keeper)), which owns the `.context-keeper/` layout.
Same behavior, same files, whether you drive it from the CLI, the Claude Code plugin, or here.

## Tools

| Tool | Args | Does |
|---|---|---|
| `checkpoint` | `state_markdown`, `note?`, `project_dir?` | Write `STATE.md` + a timestamped snapshot. |
| `resume` | `project_dir?` | Return the latest `STATE.md` (and `plan.md`) to re-orient a fresh session. |
| `plan` | `plan_markdown`, `project_dir?` | Write a phased plan to `plan.md`. |
| `list` | `project_dir?` | List saved checkpoints and transcript backups. |
| `template` | `which` (`state`\|`plan`) | Return a blank template to fill in. |

> There is no transcript-backup tool: an automatic "before compaction" backup needs a hook
> event only Claude Code exposes. In other IDEs, checkpoint explicitly at good moments — the
> tool descriptions tell the model when.

### Which project does it write to?

In order:

1. `CONTEXT_KEEPER_DIR` in the server's `env` config — pins one store explicitly.
2. The `project_dir` argument the agent passes on a call.
3. The workspace the IDE shares through MCP **roots**, if the client supports them.
4. The nearest `.git` / `.context-keeper` ancestor of the server's working directory.

If none of these identifies a project (e.g. the server was launched from `/` or your home
directory), the call fails with a message telling the agent to retry with `project_dir` —
it never falls back to a shared store in your home directory.

## Run it

The server ships in the `agent-context-keeper` npm package as the `context-keeper-mcp` command.
Requires Node 18+ and a POSIX `sh` (macOS, Linux, WSL).

- **npx** (nothing to install; used in the configs below):
  `npx -y -p agent-context-keeper context-keeper-mcp`
- **Global install:** `npm install -g agent-context-keeper`, then use `"command": "context-keeper-mcp"`
  with no `args`.
- **From a clone:** `npm install` in the repo, then `"command": "node"` with
  `"args": ["/absolute/path/to/context-keeper/mcp/server.mjs"]`.

Configure it at **user level** to have it in every project; each call still targets the right
project (see above).

### Cursor — `~/.cursor/mcp.json` (all projects) or `.cursor/mcp.json` (one project)

```json
{
  "mcpServers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"]
    }
  }
}
```

### Windsurf — `~/.codeium/windsurf/mcp_config.json`

```json
{
  "mcpServers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"]
    }
  }
}
```

### Cline — MCP Servers → "Configure MCP Servers"

```json
{
  "mcpServers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"]
    }
  }
}
```

### VS Code (GitHub Copilot, agent mode) — `.vscode/mcp.json`

```json
{
  "servers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"]
    }
  }
}
```

### Zed — `settings.json`

```json
{
  "context_servers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"],
      "env": {}
    }
  }
}
```

### Claude Code

```bash
claude mcp add context-keeper -- npx -y -p agent-context-keeper context-keeper-mcp
```

(If you installed the context-keeper plugin you already have the slash commands and automatic
hooks; the MCP server is for using the same tools in other editors.)

## Pinning a project explicitly

```json
{
  "mcpServers": {
    "context-keeper": {
      "command": "npx",
      "args": ["-y", "-p", "agent-context-keeper", "context-keeper-mcp"],
      "env": { "CONTEXT_KEEPER_DIR": "/path/to/your/project/.context-keeper" }
    }
  }
}
```
