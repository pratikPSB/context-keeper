import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";
import { ListRootsRequestSchema } from "@modelcontextprotocol/sdk/types.js";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const REPO = dirname(dirname(fileURLToPath(import.meta.url)));
const { version } = JSON.parse(readFileSync(join(REPO, "package.json"), "utf8"));
const server = process.env.MCP_SERVER
  ? { command: process.env.MCP_SERVER, args: [] }
  : { command: process.execPath, args: [join(REPO, "mcp", "server.mjs")] };

const T = realpathSync(mkdtempSync(join(tmpdir(), "ck-mcp-")));
const HOME = join(T, "home");
const WS_ARG = join(T, "ws-arg");
const WS_ROOTS = join(T, "ws-roots");
const EMPTY = join(T, "empty");
for (const d of [HOME, WS_ARG, WS_ROOTS, EMPTY]) mkdirSync(d, { recursive: true });

const env = { ...process.env, HOME };
delete env.CONTEXT_KEEPER_DIR;
delete env.CLAUDE_PROJECT_DIR;

let pass = 0;
let fail = 0;
function check(name, ok) {
  if (ok) pass++;
  else fail++;
  console.log(`${ok ? "ok  " : "FAIL"}  ${name}`);
}
const text = (r) => r.content[0].text;
const read = (p) => (existsSync(p) ? readFileSync(p, "utf8") : null);

async function connect({ roots } = {}) {
  const client = new Client({ name: "context-keeper-tests", version: "0" }, { capabilities: roots ? { roots: {} } : {} });
  if (roots) {
    client.setRequestHandler(ListRootsRequestSchema, async () => ({
      roots: [{ uri: pathToFileURL(roots).href, name: "workspace" }],
    }));
  }
  await client.connect(new StdioClientTransport({ ...server, cwd: "/", env, stderr: "ignore" }));
  return client;
}

try {
  const c = await connect();

  check(`server reports version ${version} from package.json`, c.getServerVersion()?.version === version);
  const { tools } = await c.listTools();
  check("lists checkpoint, resume, plan, list, template",
    tools.map((t) => t.name).sort().join() === "checkpoint,list,plan,resume,template");
  check("project_dir is offered on project tools",
    ["checkpoint", "resume", "plan", "list"].every((n) => tools.find((t) => t.name === n).inputSchema.properties.project_dir));
  check("checkpoint description embeds the STATE template",
    tools.find((t) => t.name === "checkpoint").description.includes("## Next step"));

  const noProject = await c.callTool({ name: "checkpoint", arguments: { state_markdown: "# X\n" } });
  check("no project (cwd=/, no roots) is an error", noProject.isError === true);
  check("  ...telling the agent to pass project_dir", text(noProject).includes("project_dir"));
  check("  ...without writing into $HOME", !existsSync(join(HOME, ".context-keeper")));

  const relative = await c.callTool({ name: "resume", arguments: { project_dir: "relative/path" } });
  check("relative project_dir is rejected", relative.isError === true);

  const saved = await c.callTool({ name: "checkpoint", arguments: { state_markdown: "# VIA ARG\n", note: "n", project_dir: WS_ARG } });
  check("checkpoint with project_dir", saved.isError === false);
  check("  ...writes STATE.md in that project", read(join(WS_ARG, ".context-keeper", "STATE.md")) === "# VIA ARG\n");

  const blank = await c.callTool({ name: "checkpoint", arguments: { state_markdown: "   ", project_dir: WS_ARG } });
  check("blank state_markdown is rejected", blank.isError === true);
  check("  ...STATE.md untouched", read(join(WS_ARG, ".context-keeper", "STATE.md")) === "# VIA ARG\n");

  const plan = await c.callTool({ name: "plan", arguments: { plan_markdown: "# PLAN\n", project_dir: WS_ARG } });
  check("plan with project_dir", plan.isError === false);

  const resumed = await c.callTool({ name: "resume", arguments: { project_dir: WS_ARG } });
  check("resume returns the checkpoint and plan", text(resumed).includes("# VIA ARG") && text(resumed).includes("# PLAN"));

  const nothing = await c.callTool({ name: "resume", arguments: { project_dir: EMPTY } });
  check("resume with nothing saved is informative, not an error",
    nothing.isError === false && text(nothing).includes("no checkpoint yet"));

  const listed = await c.callTool({ name: "list", arguments: { project_dir: WS_ARG } });
  check("list shows the snapshot", listed.isError === false && text(listed).includes("CHECKPOINT-"));

  const template = await c.callTool({ name: "template", arguments: { which: "plan" } });
  check("template needs no project", template.isError === false && text(template).startsWith("# Plan"));
  await c.close();

  const r = await connect({ roots: WS_ROOTS });
  const viaRoots = await r.callTool({ name: "checkpoint", arguments: { state_markdown: "# VIA ROOTS\n" } });
  check("roots-capable client: workspace detected without project_dir", viaRoots.isError === false);
  check("  ...writes into the root's project", read(join(WS_ROOTS, ".context-keeper", "STATE.md")) === "# VIA ROOTS\n");
  await r.close();
} finally {
  rmSync(T, { recursive: true, force: true });
}

console.log(`\nmcp (${process.env.MCP_SERVER ? "installed" : "source"}): ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
