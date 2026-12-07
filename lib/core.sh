ck_root() {
  if [ -n "${CONTEXT_KEEPER_DIR:-}" ]; then
    dirname "$CONTEXT_KEEPER_DIR"
    return 0
  fi
  if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
    printf '%s\n' "$CLAUDE_PROJECT_DIR"
    return 0
  fi
  _dir="$PWD"
  while [ -n "$_dir" ] && [ "$_dir" != "/" ]; do
    if [ -e "$_dir/.git" ] || [ -d "$_dir/.context-keeper" ]; then
      printf '%s\n' "$_dir"
      return 0
    fi
    _dir="$(dirname "$_dir")"
  done
  case "$PWD" in
    /|"${HOME:-/}") return 1 ;;
  esac
  printf '%s\n' "$PWD"
}

ck_dir() {
  if [ -n "${CONTEXT_KEEPER_DIR:-}" ]; then
    printf '%s\n' "$CONTEXT_KEEPER_DIR"
    return 0
  fi
  _root="$(ck_root)" || return 1
  printf '%s/.context-keeper\n' "$_root"
}

ck_timestamp() {
  date +%Y%m%d-%H%M%S 2>/dev/null || echo unknown
}

ck_unique() {
  _p="$1$2"
  _n=2
  while [ -e "$_p" ]; do
    _p="$1-$_n$2"
    _n=$((_n + 1))
  done
  printf '%s\n' "$_p"
}

ck_init() {
  _d="$(ck_dir)" || return 1
  mkdir -p "$_d/checkpoints" "$_d/transcripts" || return 1
  printf '%s\n' "$_d"
}

ck_capture_stdin() {
  cat >"$1" || { rm -f "$1"; return 1; }
  if ! grep -q '[^[:space:]]' "$1"; then
    rm -f "$1"
    return 3
  fi
}

ck_write_state() {
  _d="$(ck_dir)" || return 1
  mkdir -p "$_d/checkpoints" || return 1
  _tmp="$_d/.STATE.md.tmp.$$"
  ck_capture_stdin "$_tmp" || return $?
  _snap="$(ck_unique "$_d/checkpoints/CHECKPOINT-$(ck_timestamp)" .md)"
  cp "$_tmp" "$_snap" || { rm -f "$_tmp"; return 1; }
  mv "$_tmp" "$_d/STATE.md" || { rm -f "$_tmp"; return 1; }
  printf '%s\n' "$_snap"
}

ck_write_plan() {
  _d="$(ck_dir)" || return 1
  mkdir -p "$_d" || return 1
  _tmp="$_d/.plan.md.tmp.$$"
  ck_capture_stdin "$_tmp" || return $?
  mv "$_tmp" "$_d/plan.md" || { rm -f "$_tmp"; return 1; }
  printf '%s\n' "$_d/plan.md"
}

ck_latest() {
  _d="$(ck_dir)" || return 1
  [ -f "$_d/STATE.md" ] || return 1
  cat "$_d/STATE.md"
  if [ -f "$_d/plan.md" ]; then
    printf '\n\n---\n\n# Plan (.context-keeper/plan.md)\n\n'
    cat "$_d/plan.md"
  fi
}

ck_list() {
  _d="$(ck_dir)" || return 1
  if [ ! -d "$_d" ]; then
    echo "No .context-keeper directory yet (run: context-keeper init)."
    return 0
  fi
  echo "context-keeper store: $_d"
  echo
  [ -f "$_d/STATE.md" ] && echo "STATE.md: present" || echo "STATE.md: (none)"
  [ -f "$_d/plan.md" ] && echo "plan.md:  present" || echo "plan.md:  (none)"
  for _sub in checkpoints transcripts; do
    echo
    echo "$_sub/"
    if [ -d "$_d/$_sub" ] && [ -n "$(ls -A "$_d/$_sub" 2>/dev/null)" ]; then
      ls -1 "$_d/$_sub" | sort | sed 's/^/  /'
    else
      echo "  (none)"
    fi
  done
}

ck_backup_transcript() {
  _src="$1"; _trigger="${2:-manual}"; _sid="${3:-}"
  [ -n "$_src" ] && [ -f "$_src" ] || return 1
  _d="$(ck_dir)" || return 1
  mkdir -p "$_d/transcripts" || return 1
  _sid_short="$(printf '%s' "$_sid" | cut -c1-8)"
  [ -n "$_sid_short" ] || _sid_short="session"
  _dest="$(ck_unique "$_d/transcripts/$(ck_timestamp)-${_sid_short}-${_trigger}" .jsonl)"
  cp "$_src" "$_dest" 2>/dev/null || return 1
  _root="$(ck_root)"
  case "$_dest" in
    "$_root"/*) printf '%s\n' "${_dest#"$_root"/}" ;;
    *)          printf '%s\n' "$_dest" ;;
  esac
}
