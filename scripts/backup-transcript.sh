#!/bin/sh
# context-keeper — PreCompact hook.
#
# Backs up the full conversation transcript to disk *before* Claude Code
# compacts (summarizes) it, so nothing is silently lost. Emits a systemMessage
# telling the user where the backup went, plus additionalContext noting the
# backup path for post-compaction recovery.
#
# Reads the hook payload as JSON on stdin; writes a JSON object to stdout.

set -u

INPUT="$(cat 2>/dev/null || true)"

# --- helpers ---------------------------------------------------------------

json_get() {
  # Extract a top-level string field from $INPUT. Uses jq when available,
  # otherwise a POSIX sed fallback (the fields we read are simple ASCII).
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
  # Escape a string for embedding between JSON double-quotes (handles \, " and
  # newlines — enough for our single-line messages).
  printf '%s' "$1" \
    | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' \
    | awk 'BEGIN{ORS=""} NR>1{printf "\\n"} {printf "%s",$0}'
}

emit() {
  # $1 = hookEventName  $2 = additionalContext  $3 = systemMessage
  printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' \
    "$(json_escape "$3")" "$1" "$(json_escape "$2")"
}

# --- resolve inputs --------------------------------------------------------

transcript_path="$(json_get transcript_path)"
session_id="$(json_get session_id)"
trigger="$(json_get trigger)"
cwd="$(json_get cwd)"

[ -n "$cwd" ] || cwd="${CLAUDE_PROJECT_DIR:-$PWD}"
[ -n "$trigger" ] || trigger="auto"

backup_dir="$cwd/.context-keeper/transcripts"
ts="$(date +%Y%m%d-%H%M%S 2>/dev/null || echo unknown)"
sid_short="$(printf '%s' "$session_id" | cut -c1-8)"
[ -n "$sid_short" ] || sid_short="session"

rel_dest=".context-keeper/transcripts/${ts}-${sid_short}-${trigger}.jsonl"
dest="$cwd/$rel_dest"

# --- back up ---------------------------------------------------------------

if [ -n "$transcript_path" ] && [ -f "$transcript_path" ]; then
  mkdir -p "$backup_dir" 2>/dev/null || true
  if cp "$transcript_path" "$dest" 2>/dev/null; then
    sys="context-keeper: conversation is compacting (${trigger}). Full transcript backed up to ${rel_dest} — run /context-keeper:resume next session if context feels lost."
    ctx="A context compaction is occurring (trigger: ${trigger}). context-keeper saved the full pre-compaction transcript to ${rel_dest}. If earlier decisions or context appear missing afterward, recover them from that file, or from .context-keeper/STATE.md if a checkpoint exists."
    emit "PreCompact" "$ctx" "$sys"
    exit 0
  fi
fi

# Backup not possible (no transcript path / copy failed): still notify.
sys="context-keeper: conversation is compacting (${trigger}). Could not back up the transcript automatically — consider /context-keeper:checkpoint to save state."
ctx="A context compaction is occurring (trigger: ${trigger}). The transcript could not be backed up automatically by context-keeper."
emit "PreCompact" "$ctx" "$sys"
exit 0
