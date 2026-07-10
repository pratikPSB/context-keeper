#!/bin/sh
# context-keeper — SessionStart hook.
#
# When a session starts, resumes, or begins right after a compaction, surface
# the living checkpoint (.context-keeper/STATE.md) so Claude re-orients to where
# the last session left off. Stays silent if no checkpoint exists.
#
# Reads the hook payload as JSON on stdin; writes JSON to stdout (or nothing).

set -u

INPUT="$(cat 2>/dev/null || true)"

json_get() {
  _k="$1"
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$INPUT" | jq -r --arg k "$_k" '.[$k] // empty' 2>/dev/null
  else
    printf '%s' "$INPUT" \
      | sed -n 's/.*"'"$_k"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
      | head -n1
  fi
}

json_escape() {
  printf '%s' "$1" \
    | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' \
    | awk 'BEGIN{ORS=""} NR>1{printf "\\n"} {printf "%s",$0}'
}

cwd="$(json_get cwd)"
src="$(json_get source)"
[ -n "$cwd" ] || cwd="${CLAUDE_PROJECT_DIR:-$PWD}"

state_file="$cwd/.context-keeper/STATE.md"

# No checkpoint for this project -> do nothing.
[ -f "$state_file" ] || exit 0

# Read up to ~8000 bytes to stay under the hook output cap.
content="$(head -c 8000 "$state_file" 2>/dev/null || true)"
[ -n "$content" ] || exit 0

case "$src" in
  compact) lead="The conversation was just compacted. Here is the checkpoint context-keeper saved for this project — treat it as the source of truth for where the work stands:" ;;
  resume)  lead="Resuming this project. context-keeper checkpoint from the last session:" ;;
  *)       lead="context-keeper found a saved checkpoint for this project. Where the last session left off:" ;;
esac

hint="(Run /context-keeper:resume to reload fully, or /context-keeper:checkpoint to update this as you work. Source: .context-keeper/STATE.md)"

ctx="$(printf '%s\n\n%s\n\n%s' "$lead" "$content" "$hint")"

printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' \
  "context-keeper: loaded checkpoint from .context-keeper/STATE.md" \
  "$(json_escape "$ctx")"
exit 0
