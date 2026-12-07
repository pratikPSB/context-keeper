#!/bin/sh
set -u

REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
CK="$REPO/bin/context-keeper"
SH="${SH:-sh}"
T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT INT TERM
unset CONTEXT_KEEPER_DIR CLAUDE_PROJECT_DIR

PASS=0
FAIL=0

ck() {
  perl -e 'alarm 10; exec @ARGV' "$SH" "$CK" "$@"
}

check() {
  if [ "$2" = "$3" ]; then
    PASS=$((PASS + 1))
    echo "ok    $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL  $1 — expected '$3', got '$2'"
  fi
}

state() {
  cat "$T/proj/.context-keeper/STATE.md" 2>/dev/null
}

mkdir -p "$T/proj/.git"
cd "$T/proj" || exit 1

printf '# GOOD\n' | ck checkpoint - >/dev/null
check "checkpoint reads stdin with '-'" "$(state)" "# GOOD"

ck checkpoint >/dev/null 2>&1
check "checkpoint with no input exits 2 instead of waiting on stdin" "$?" "2"
check "  ...STATE.md untouched" "$(state)" "# GOOD"

printf '' | ck checkpoint - >/dev/null 2>&1
check "empty input is refused" "$?" "1"
check "  ...STATE.md untouched" "$(state)" "# GOOD"

printf '  \n\t\n' | ck checkpoint - >/dev/null 2>&1
check "whitespace-only input is refused" "$?" "1"
check "  ...STATE.md untouched" "$(state)" "# GOOD"

printf 'x\n' | ck checkpoint - --note >/dev/null 2>&1
check "--note without a value exits 2 (no infinite loop)" "$?" "2"

ck backup-transcript --file >/dev/null 2>&1
check "--file without a value exits 2" "$?" "2"

rm -rf "$T/proj/.context-keeper/checkpoints"
printf 'A\n' | ck checkpoint - >/dev/null
printf 'B\n' | ck checkpoint - >/dev/null
printf 'C\n' | ck checkpoint - >/dev/null
check "rapid checkpoints get distinct snapshots" "$(ls "$T/proj/.context-keeper/checkpoints" | wc -l | tr -d ' ')" "3"
check "  ...every snapshot keeps its content" "$(cat "$T"/proj/.context-keeper/checkpoints/* | sort | tr -d '\n')" "ABC"

printf '# FROM FILE\n' >"$T/in.md"
ck checkpoint --file "$T/in.md" --note hi >/dev/null
check "checkpoint --file" "$(state)" "# FROM FILE"

ck checkpoint --file "$T/missing.md" >/dev/null 2>&1
check "unreadable --file exits 1" "$?" "1"

printf '# PLAN\n' | ck plan - >/dev/null
check "plan reads stdin" "$(cat "$T/proj/.context-keeper/plan.md")" "# PLAN"
check "resume prints the plan too" "$(ck resume | grep -c '^# PLAN$')" "1"

check "template state" "$(ck template state | head -n 1)" "# Checkpoint — <timestamp>"
check "template plan" "$(ck template plan | head -n 1)" "# Plan — <goal in a short title>"
ck template bogus >/dev/null 2>&1
check "unknown template exits 2" "$?" "2"

size="$(ck instructions | wc -c | tr -d ' ')"
fits=no
[ "$size" -gt 500 ] && [ "$size" -lt 6000 ] && fits=yes
check "instructions fit Windsurf's 6,000-character limit ($size bytes)" "$fits" "yes"

ck help >/dev/null
check "help exits 0" "$?" "0"
ck bogus >/dev/null 2>&1
check "unknown command exits 2" "$?" "2"

mkdir -p "$T/fresh/.git"
(cd "$T/fresh" && ck resume >/dev/null 2>&1)
check "resume with nothing saved exits 1" "$?" "1"

(cd / && ck path >/dev/null 2>&1)
check "run from / exits 3 (no project)" "$?" "3"

mkdir -p "$T/home"
(cd "$T/home" && HOME="$T/home" ck checkpoint - </dev/null >/dev/null 2>&1)
check "run from \$HOME exits 3 (no shared store)" "$?" "3"
check "  ...nothing created in \$HOME" "$([ -e "$T/home/.context-keeper" ] && echo yes || echo no)" "no"

mkdir -p "$T/wt/sub"
printf 'gitdir: /elsewhere\n' >"$T/wt/.git"
check "worktree with a .git file is a project" "$(cd "$T/wt/sub" && ck path)" "$T/wt/.context-keeper"

mkdir -p "$T/store-parent"
check "CONTEXT_KEEPER_DIR pins the store" "$(CONTEXT_KEEPER_DIR="$T/store-parent/custom" ck path)" "$T/store-parent/custom"
printf '{}\n' >"$T/t.jsonl"
rel="$(CONTEXT_KEEPER_DIR="$T/store-parent/custom" ck backup-transcript --file "$T/t.jsonl" --trigger auto --session abcdefghij)"
check "backup-transcript into a custom-named store" "$(ls "$T/store-parent/custom/transcripts/" | grep -c 'abcdefgh-auto.jsonl$')" "1"
check "  ...reports the path relative to the root" "$(printf '%s' "$rel" | cut -d/ -f1)" "custom"

mkdir -p "$T/bin"
ln -s "$CK" "$T/bin/context-keeper"
check "works through a symlink on PATH" "$(cd "$T/proj" && PATH="$T/bin:$PATH" perl -e 'alarm 10; exec @ARGV' context-keeper path)" "$T/proj/.context-keeper"

echo
echo "cli ($SH): $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
