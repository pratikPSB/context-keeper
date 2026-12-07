#!/bin/sh
set -u

REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
SH="${SH:-sh}"
T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT INT TERM
unset CONTEXT_KEEPER_DIR CLAUDE_PROJECT_DIR

PASS=0
FAIL=0

check() {
  if [ "$2" = "$3" ]; then
    PASS=$((PASS + 1))
    echo "ok    $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL  $1 — expected '$3', got '$2'"
  fi
}

hook() {
  perl -e 'alarm 10; exec @ARGV' "$SH" "$REPO/scripts/$1"
}

field() {
  node -e '
    const j = JSON.parse(require("fs").readFileSync(0, "utf8"));
    let v = j;
    for (const k of process.argv[1].split(".")) v = v == null ? v : v[k];
    process.stdout.write(String(v));
  ' "$1" 2>/dev/null || printf 'invalid-json'
}

contains() {
  case "$1" in *"$2"*) echo yes ;; *) echo no ;; esac
}

WS="$T/ws"
mkdir -p "$WS/.context-keeper"
printf '{"line":1}\n' >"$T/transcript.jsonl"

out="$(printf '{"transcript_path":"%s","session_id":"deadbeef99","trigger":"auto","cwd":"%s"}' "$T/transcript.jsonl" "$WS" | hook backup-transcript.sh)"
check "PreCompact emits valid hook JSON" "$(printf '%s' "$out" | field hookSpecificOutput.hookEventName)" "PreCompact"
check "  ...reports the backup" "$(contains "$(printf '%s' "$out" | field systemMessage)" "backed up to .context-keeper/transcripts/")" "yes"
check "  ...transcript copied" "$(ls "$WS/.context-keeper/transcripts/" | grep -c 'deadbeef-auto.jsonl$')" "1"

printf '{"transcript_path":"%s","session_id":"","trigger":"manual","cwd":"%s"}' "$T/transcript.jsonl" "$WS" | hook backup-transcript.sh >/dev/null
check "PreCompact without a session id still backs up" "$(ls "$WS/.context-keeper/transcripts/" | grep -c 'session-manual.jsonl$')" "1"

printf '{"transcript_path":"%s","session_id":"cafe0001","trigger":"auto","cwd":"%s"}' "$T/transcript.jsonl" "$WS" | CONTEXT_KEEPER_DIR="$T/elsewhere/.context-keeper" hook backup-transcript.sh >/dev/null
check "PreCompact ignores a global CONTEXT_KEEPER_DIR" "$([ -e "$T/elsewhere" ] && echo yes || echo no)" "no"
check "  ...and backs up into the session's project" "$(ls "$WS/.context-keeper/transcripts/" | grep -c 'cafe0001-auto.jsonl$')" "1"

out="$(printf '{"transcript_path":"/nonexistent.jsonl","trigger":"auto","cwd":"%s"}' "$WS" | hook backup-transcript.sh)"
check "PreCompact without a transcript still notifies" "$(contains "$(printf '%s' "$out" | field systemMessage)" "Could not back up")" "yes"

out="$(printf '{"source":"compact","cwd":"%s"}' "$WS" | hook session-start.sh)"
check "SessionStart is silent with no checkpoint" "$out" ""

printf '# Checkpoint — hooks\n\n## Task\nSurvive compaction.\n' >"$WS/.context-keeper/STATE.md"
out="$(printf '{"source":"compact","cwd":"%s"}' "$WS" | hook session-start.sh)"
ctx="$(printf '%s' "$out" | field hookSpecificOutput.additionalContext)"
check "SessionStart emits valid hook JSON" "$(printf '%s' "$out" | field hookSpecificOutput.hookEventName)" "SessionStart"
check "  ...injects the checkpoint" "$(contains "$ctx" "Survive compaction.")" "yes"
check "  ...says the conversation was compacted" "$(contains "$ctx" "just compacted")" "yes"

echo
echo "hooks ($SH): $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
