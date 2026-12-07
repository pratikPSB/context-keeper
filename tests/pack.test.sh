#!/bin/sh
set -eu

REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT INT TERM
unset CONTEXT_KEEPER_DIR CLAUDE_PROJECT_DIR

fail() {
  echo "FAIL  $1"
  exit 1
}

cd "$REPO"
npm pack --pack-destination "$T" >/dev/null 2>&1 || fail "npm pack"
TARBALL="$(ls "$T"/context-keeper-*.tgz)"
echo "ok    packed $(basename "$TARBALL")"

tar -tzf "$TARBALL" | sed 's#^package/##' | sort >"$T/contents"
for f in bin/context-keeper lib/core.sh templates/STATE.md templates/plan.md templates/instructions.md mcp/server.mjs package.json README.md LICENSE; do
  grep -qx "$f" "$T/contents" || fail "tarball is missing $f"
done
echo "ok    tarball has the CLI, core, templates and MCP server"
if grep -qE '^(tests|scripts|hooks|commands|node_modules)/' "$T/contents"; then
  fail "tarball ships files it shouldn't: $(grep -E '^(tests|scripts|hooks|commands|node_modules)/' "$T/contents" | head -3 | tr '\n' ' ')"
fi
echo "ok    tarball excludes tests, plugin-only files and node_modules"

npm install --global --prefix "$T/prefix" --no-audit --no-fund "$TARBALL" >/dev/null 2>&1 || fail "npm install of the tarball"
BIN="$T/prefix/bin"
[ -x "$BIN/context-keeper" ] && [ -x "$BIN/context-keeper-mcp" ] || fail "both commands installed"
echo "ok    installs context-keeper and context-keeper-mcp"

mkdir -p "$T/proj/.git"
cd "$T/proj"
[ "$("$BIN/context-keeper" template state | head -n 1)" = "# Checkpoint — <timestamp>" ] || fail "installed CLI finds its templates"
printf '# INSTALLED\n' | "$BIN/context-keeper" checkpoint - >/dev/null || fail "installed CLI saves a checkpoint"
[ "$("$BIN/context-keeper" resume)" = "# INSTALLED" ] || fail "installed CLI resumes"
echo "ok    installed CLI works"

MCP_SERVER="$BIN/context-keeper-mcp" node "$REPO/tests/mcp.test.mjs"
