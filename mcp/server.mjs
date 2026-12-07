#!/usr/bin/env node
import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import {
  ListToolsRequestSchema,
  CallToolRequestSchema,
} from "@modelcontextprotocol/sdk/types.js";
import { spawn } from "node:child_process";
import { readFileSync, statSync } from "node:fs";
import { dirname, isAbsolute, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const { version: VERSION } = JSON.parse(readFileSync(resolve(HERE, "..", "package.json"), "utf8"));
const CLI = process.env.CONTEXT_KEEPER_BIN || resolve(HERE, "..", "bin", "context-keeper");
const NO_PROJECT_EXIT = 3;

function readTemplate(name) {
  try {
    return readFileSync(resolve(HERE, "..", "templates", name), "utf8").trimEnd();
  } catch {
    return "(template unavailable — call the `template` tool)";
  }
}

function runCli(args, { stdin, projectDir } = {}) {
  const env = { ...process.env };
  if (projectDir && !process.env.CONTEXT_KEEPER_DIR) env.CLAUDE_PROJECT_DIR = projectDir;
  return new Promise((done) => {
    const child = spawn("sh", [CLI, ...args], { cwd: projectDir || process.cwd(), env });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (d) => (stdout += d));
    child.stderr.on("data", (d) => (stderr += d));
    child.stdin.on("error", () => {});
    child.on("error", (err) => done({ code: -1, stdout, stderr: String(err) }));
    child.on("close", (code) => done({ code: code ?? -1, stdout, stderr }));
    if (stdin !== undefined) child.stdin.write(stdin);
    child.stdin.end();
  });
}

function isDirectory(p) {
  try {
    return statSync(p).isDirectory();
  } catch {
    return false;
  }
}

async function workspaceFromRoots() {
  if (!server.getClientCapabilities()?.roots) return undefined;
  try {
    const { roots } = await server.listRoots(undefined, { timeout: 3000 });
    const first = roots.find((r) => r.uri.startsWith("file://"));
    return first ? fileURLToPath(first.uri) : undefined;
  } catch {
    return undefined;
  }
}

async function resolveProjectDir(args) {
  if (typeof args.project_dir === "string" && args.project_dir.trim()) {
    const dir = args.project_dir.trim();
    if (!isAbsolute(dir) || !isDirectory(dir)) {
      return { error: `project_dir must be an absolute path to an existing directory: ${dir}` };
    }
    return { dir };
  }
  return { dir: await workspaceFromRoots() };
}

function result(r, { okCodes = [0] } = {}) {
  let text = [r.stdout, r.stderr].filter(Boolean).join("\n").trim() || "(no output)";
  if (r.code === NO_PROJECT_EXIT) {
    text += "\n\nRetry with `project_dir` set to the absolute path of your workspace.";
  }
  return { content: [{ type: "text", text }], isError: !okCodes.includes(r.code) };
}

const PROJECT_DIR = {
  type: "string",
  description:
    "Absolute path to the project/workspace root. Optional when the IDE shares its workspace " +
    "with the server; pass it if a call reports that no project was found.",
};

const WHEN_TO_CHECKPOINT =
  "Checkpoint proactively (don't wait to be asked) when: a session has done substantial " +
  "work and isn't about to finish; before a context-heavy operation (large refactor, reading " +
  "many files, a long build/debug loop); when the user signals the window is filling or that " +
  "work seems lost; or right after a meaningful decision that would be expensive to " +
  "reconstruct. Keep checkpoints specific and truthful — never record progress that didn't happen.";

const TOOLS = [
  {
    name: "checkpoint",
    description:
      "Save a durable checkpoint of the current work to .context-keeper/STATE.md (plus a " +
      "timestamped snapshot), so a fresh session with an empty context window can resume " +
      "exactly here. " +
      WHEN_TO_CHECKPOINT +
      "\n\nProvide `state_markdown` filled in from this template:\n\n" +
      readTemplate("STATE.md"),
    inputSchema: {
      type: "object",
      properties: {
        state_markdown: {
          type: "string",
          description: "The full checkpoint as Markdown, following the STATE.md template.",
        },
        note: { type: "string", description: "Optional short note about this checkpoint." },
        project_dir: PROJECT_DIR,
      },
      required: ["state_markdown"],
    },
  },
  {
    name: "resume",
    description:
      "Load the latest checkpoint: returns .context-keeper/STATE.md (and plan.md if present) " +
      "so you can re-orient and continue where the last session left off. Call this at the " +
      "start of a fresh session, or after the conversation was summarized/compacted. If nothing " +
      "is saved yet, it says so — then reconstruct from git and offer to checkpoint.",
    inputSchema: { type: "object", properties: { project_dir: PROJECT_DIR } },
  },
  {
    name: "plan",
    description:
      "Save a phased implementation plan to .context-keeper/plan.md. Break the goal into " +
      "phases each small enough to finish in one session (before compaction) yet valuable on " +
      "its own.\n\nProvide `plan_markdown` following this template:\n\n" +
      readTemplate("plan.md"),
    inputSchema: {
      type: "object",
      properties: {
        plan_markdown: {
          type: "string",
          description: "The full plan as Markdown, following the plan.md template.",
        },
        project_dir: PROJECT_DIR,
      },
      required: ["plan_markdown"],
    },
  },
  {
    name: "list",
    description:
      "List the context-keeper store: whether STATE.md/plan.md exist, and the saved " +
      "checkpoints and transcript backups.",
    inputSchema: { type: "object", properties: { project_dir: PROJECT_DIR } },
  },
  {
    name: "template",
    description: "Return a blank context-keeper template: the checkpoint (state) or the plan.",
    inputSchema: {
      type: "object",
      properties: {
        which: { type: "string", enum: ["state", "plan"], description: "Which template." },
      },
    },
  },
];

const server = new Server(
  { name: "context-keeper", version: VERSION },
  { capabilities: { tools: {} } },
);

server.setRequestHandler(ListToolsRequestSchema, async () => ({ tools: TOOLS }));

server.setRequestHandler(CallToolRequestSchema, async (request) => {
  const { name, arguments: args = {} } = request.params;

  if (name === "template") {
    return result(await runCli(["template", args.which === "plan" ? "plan" : "state"]));
  }

  const project = await resolveProjectDir(args);
  if (project.error) {
    return { content: [{ type: "text", text: project.error }], isError: true };
  }
  const opts = { projectDir: project.dir };

  switch (name) {
    case "checkpoint": {
      if (typeof args.state_markdown !== "string" || !args.state_markdown.trim()) {
        return result({ code: 2, stdout: "", stderr: "checkpoint requires a non-empty `state_markdown`." });
      }
      const cliArgs = ["checkpoint", "-"];
      if (args.note) cliArgs.push("--note", String(args.note));
      return result(await runCli(cliArgs, { ...opts, stdin: args.state_markdown }));
    }
    case "plan": {
      if (typeof args.plan_markdown !== "string" || !args.plan_markdown.trim()) {
        return result({ code: 2, stdout: "", stderr: "plan requires a non-empty `plan_markdown`." });
      }
      return result(await runCli(["plan", "-"], { ...opts, stdin: args.plan_markdown }));
    }
    case "resume":
      return result(await runCli(["resume"], opts), { okCodes: [0, 1] });
    case "list":
      return result(await runCli(["list"], opts));
    default:
      return { content: [{ type: "text", text: `Unknown tool: ${name}` }], isError: true };
  }
});

await server.connect(new StdioServerTransport());
console.error(`context-keeper MCP server ${VERSION} running on stdio (CLI: ${CLI})`);
