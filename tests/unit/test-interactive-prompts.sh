#!/bin/bash
# tests/unit/test-interactive-prompts.sh - Interactive prompt branches via _TTY_INPUT
#
# Covers the tty-injected interactive branches in lib/deploy.sh:
#   - _build_claude_md_safe → _claude_md_migration_prompt ([M]erge / [S]kip)
#   - _copy_dir_safe ([O]verwrite / [N]ew files only / [S]kip)
# Replies are injected by pointing _TTY_INPUT at a temp file
# (read -r x < "${_TTY_INPUT:-/dev/tty}").

source "$PROJECT_DIR/lib/colors.sh"

# Provide _sed/_awk stubs (normally from lib/prerequisites.sh)
_GNU_SED=""
_GNU_AWK=""
_sed() { sed "$@"; }
_awk() { awk "$@"; }

source "$PROJECT_DIR/lib/template.sh"
source "$PROJECT_DIR/lib/features.sh"
source "$PROJECT_DIR/lib/json-builder.sh"
source "$PROJECT_DIR/lib/snapshot.sh"
source "$PROJECT_DIR/lib/merge.sh"
source "$PROJECT_DIR/lib/dryrun.sh"

declare -a _SETUP_TMP_FILES=()

# i18n strings (STR_CLAUDEMD_*, STR_FRESH_*)
source "$PROJECT_DIR/i18n/en/strings.sh"

LANGUAGE="en"
# shellcheck disable=SC2034  # globals are consumed by sourced deploy.sh
INSTALL_SKILLS="false"
# shellcheck disable=SC2034  # globals are consumed by sourced deploy.sh
ENABLE_CODEX_PLUGIN="false"
# shellcheck disable=SC2034  # consumed by _copy_dir_safe / _build_claude_md_safe
_MERGE_INTERACTIVE="true"

source "$PROJECT_DIR/lib/deploy.sh"

# Shared reply file injected via _TTY_INPUT
_TTY_INPUT="$(mktemp)"
_SETUP_TMP_FILES+=("$_TTY_INPUT")

{
  test_name="interactive-prompts: _build_claude_md_safe [M]erge writes kit section + preserves user content"
  CLAUDE_DIR="$(mktemp -d)"
  _SETUP_TMP_FILES+=("$CLAUDE_DIR")
  printf '# My Rules\n\n- my custom user line\n' > "$CLAUDE_DIR/CLAUDE.md"
  printf 'm\n' > "$_TTY_INPUT"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _build_claude_md_safe >/dev/null 2>&1 || _rc=$?
  _kit_end_line="$(grep -nF "$_KIT_MARKER_END" "$CLAUDE_DIR/CLAUDE.md" | head -1 | cut -d: -f1)"
  _user_line="$(grep -nF "my custom user line" "$CLAUDE_DIR/CLAUDE.md" | head -1 | cut -d: -f1)"
  if [[ "$_rc" -eq 0 ]] \
    && grep -qF "$_KIT_MARKER_BEGIN" "$CLAUDE_DIR/CLAUDE.md" \
    && grep -qF "$_KIT_MARKER_END" "$CLAUDE_DIR/CLAUDE.md" \
    && grep -qF "$(_user_section_heading)" "$CLAUDE_DIR/CLAUDE.md" \
    && [[ -n "$_kit_end_line" ]] && [[ -n "$_user_line" ]] \
    && [[ "$_user_line" -gt "$_kit_end_line" ]] \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 0 ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="interactive-prompts: _build_claude_md_safe [S]kip leaves file untouched and registers skip"
  CLAUDE_DIR="$(mktemp -d)"
  _SETUP_TMP_FILES+=("$CLAUDE_DIR")
  printf '# My Rules\n\n- my custom user line\n' > "$CLAUDE_DIR/CLAUDE.md"
  _before="$(mktemp)"
  _SETUP_TMP_FILES+=("$_before")
  cp "$CLAUDE_DIR/CLAUDE.md" "$_before"
  printf 's\n' > "$_TTY_INPUT"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _build_claude_md_safe >/dev/null 2>&1 || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && cmp -s "$_before" "$CLAUDE_DIR/CLAUDE.md" \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 1 ]] \
    && [[ "${_FRESH_SKIPPED_FILES[0]}" == "$CLAUDE_DIR/CLAUDE.md" ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# Helper: build src tree (a.md + sub/b.md) and dest with pre-existing a.md
_ip_setup_copy_dirs() {
  _ip_src="$(mktemp -d)"
  _ip_dest="$(mktemp -d)"
  _SETUP_TMP_FILES+=("$_ip_src" "$_ip_dest")
  printf 'new-a\n' > "$_ip_src/a.md"
  mkdir -p "$_ip_src/sub"
  printf 'new-b\n' > "$_ip_src/sub/b.md"
  printf 'old-a\n' > "$_ip_dest/a.md"
}

{
  test_name="interactive-prompts: _copy_dir_safe [O]verwrite replaces existing and copies new files"
  _ip_setup_copy_dirs
  printf 'o\n' > "$_TTY_INPUT"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _copy_dir_safe "true" "$_ip_src" "$_ip_dest" >/dev/null 2>&1 || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && [[ "$(cat "$_ip_dest/a.md")" == "new-a" ]] \
    && [[ "$(cat "$_ip_dest/sub/b.md")" == "new-b" ]] \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 0 ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="interactive-prompts: _copy_dir_safe [S]kip preserves dest and registers skip"
  _ip_setup_copy_dirs
  printf 's\n' > "$_TTY_INPUT"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _copy_dir_safe "true" "$_ip_src" "$_ip_dest" >/dev/null 2>&1 || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && [[ "$(cat "$_ip_dest/a.md")" == "old-a" ]] \
    && [[ ! -e "$_ip_dest/sub/b.md" ]] \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 1 ]] \
    && [[ "${_FRESH_SKIPPED_FILES[0]}" == "$_ip_dest" ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="interactive-prompts: _copy_dir_safe [N]ew-only keeps existing and adds new files"
  _ip_setup_copy_dirs
  printf 'n\n' > "$_TTY_INPUT"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _copy_dir_safe "true" "$_ip_src" "$_ip_dest" >/dev/null 2>&1 || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && [[ "$(cat "$_ip_dest/a.md")" == "old-a" ]] \
    && [[ "$(cat "$_ip_dest/sub/b.md")" == "new-b" ]] \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 0 ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# When the prompt terminal cannot be opened (no controlling terminal, as under
# `claude -p` or CI), the read falls back to its default without printing the
# shell's open error. Bash applies redirections left to right, so the stderr
# redirect has to precede the input redirect: `read -r x < /dev/tty 2>/dev/null`
# printed "/dev/tty: Device not configured" before falling back.
_ip_tty_saved="$_TTY_INPUT"
_ip_tty_missing="$(mktemp -d)"
_SETUP_TMP_FILES+=("$_ip_tty_missing")
_TTY_INPUT="$_ip_tty_missing/no-such-tty"
_ip_err="$(mktemp)"
_SETUP_TMP_FILES+=("$_ip_err")
# The fallback also ends the prompt line, so the next message does not start
# right after "? " on the same line.
_ip_ends_with_newline() { [[ -s "$1" ]] && [[ "$(tail -c 1 "$1" | wc -l | tr -d ' ')" == "1" ]]; }

{
  test_name="interactive-prompts: _copy_dir_safe falls back to new-only without an open error and ends the prompt line when the tty cannot be opened"
  _ip_setup_copy_dirs
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _copy_dir_safe "true" "$_ip_src" "$_ip_dest" >/dev/null 2>"$_ip_err" || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && [[ "$(cat "$_ip_dest/a.md")" == "old-a" ]] \
    && [[ "$(cat "$_ip_dest/sub/b.md")" == "new-b" ]] \
    && ! grep -qF "$_TTY_INPUT" "$_ip_err" \
    && ! grep -qi 'no such file' "$_ip_err" \
    && _ip_ends_with_newline "$_ip_err"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="interactive-prompts: _build_claude_md_safe falls back to skip without an open error and ends the prompt line when the tty cannot be opened"
  CLAUDE_DIR="$(mktemp -d)"
  _SETUP_TMP_FILES+=("$CLAUDE_DIR")
  printf '# My Rules\n\n- my custom user line\n' > "$CLAUDE_DIR/CLAUDE.md"
  _before="$(mktemp)"
  _SETUP_TMP_FILES+=("$_before")
  cp "$CLAUDE_DIR/CLAUDE.md" "$_before"
  _FRESH_SKIPPED_FILES=()
  _rc=0
  _build_claude_md_safe >/dev/null 2>"$_ip_err" || _rc=$?
  if [[ "$_rc" -eq 0 ]] \
    && cmp -s "$_before" "$CLAUDE_DIR/CLAUDE.md" \
    && [[ ${#_FRESH_SKIPPED_FILES[@]} -eq 1 ]] \
    && ! grep -qF "$_TTY_INPUT" "$_ip_err" \
    && ! grep -qi 'no such file' "$_ip_err" \
    && _ip_ends_with_newline "$_ip_err"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}
_TTY_INPUT="$_ip_tty_saved"

# Every shipped prompt read from the terminal must redirect stderr before
# opening it, so the fallback stays silent. A read whose terminal redirect
# comes first, or that has no stderr redirect at all, is reported.
if ! git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
  skip "interactive-prompts: shipped terminal reads silence the open error" "needs a git checkout"
else
  _ip_tty_reads="$(
    git -C "$PROJECT_DIR" grep -nE '(^|[^A-Za-z0-9_])read[[:space:]].*/dev/tty' \
      -- '*.sh' ':!tests' \
      | grep -vE ':[0-9]+:[[:space:]]*#' || true
  )"
  _ip_bad_reads="$(
    printf '%s\n' "$_ip_tty_reads" \
      | grep -vE 'read[[:space:]]+(-[A-Za-z]+[[:space:]]+)*[A-Za-z_][A-Za-z0-9_]*[[:space:]]+2>/dev/null[[:space:]]+<[[:space:]]*("\$\{_TTY_INPUT:-/dev/tty\}"|/dev/tty)([^A-Za-z0-9_]|$)' \
      | grep -v '^$' || true
  )"
  if [[ -n "$_ip_tty_reads" ]] && [[ -z "$_ip_bad_reads" ]]; then
    pass "interactive-prompts: shipped terminal reads silence the open error"
  else
    printf '    terminal reads to fix:\n%s\n' "${_ip_bad_reads:-    (no terminal reads found)}" >&2
    fail "interactive-prompts: shipped terminal reads silence the open error"
  fi

  # Each of those reads must print a newline in its fallback branch, the way
  # lib/plugin-adoption.sh already did: in the `else` branch of
  # `if read ...; then ...; else ...; fi`, or in the `then` branch of the
  # negated `if ! read ...; then ...; fi`. A newline in the other branch would
  # leave the fallback line open and add a blank line after real input. A `fi`
  # followed by a comment or by more code (`fi; case ...`, `fi || return 1`)
  # still closes the block, and only the text before it counts. A nested `if`
  # inside the block is reported for a manual look rather than guessed at. Awk
  # also reports how many reads it checked, and that count must match the
  # grep above, so an awk that recognises none of them cannot pass silently.
  _ip_no_newline="$(
    git -C "$PROJECT_DIR" grep -lE 'read[[:space:]].*2>/dev/null[[:space:]]+<.*/dev/tty' -- '*.sh' ':!tests' \
      | while IFS= read -r _ip_f; do
          awk -v f="$_ip_f" '
            function has_nl(s) { return s ~ /printf "\\n" >&2/ }
            /^[[:space:]]*#/ { next }
            !open && /read[[:space:]].*2>\/dev\/null[[:space:]]+<.*\/dev\/tty/ {
              open = 1; start = FNR; in_else = 0; then_nl = 0; else_nl = 0
              neg = ($0 ~ /![[:space:]]+read[[:space:]]/)
              line = $0
              if (!sub(/^.*\/dev\/tty[^;]*;[[:space:]]*then/, "", line)) { print f ":" start " (no then)"; open = 0; next }
            }
            open {
              if (FNR != start) line = $0
              sub(/[[:space:]]+#.*$/, "", line)
              closed = 0
              if (match(line, /(^|[;[:space:]])fi([;|&)[:space:]]|$)/)) { line = substr(line, 1, RSTART); closed = 1 }
              if (line ~ /(^|[;[:space:]])if[[:space:]]/) { print f ":" start " (nested if: check by hand)"; checked++; open = 0; next }
              if (!in_else && match(line, /(^|[;[:space:]])else([;[:space:]]|$)/)) {
                if (has_nl(substr(line, 1, RSTART))) then_nl = 1
                if (has_nl(substr(line, RSTART + RLENGTH))) else_nl = 1
                in_else = 1
              } else if (has_nl(line)) {
                if (in_else) else_nl = 1; else then_nl = 1
              }
              if (closed) {
                good = neg ? (then_nl && !else_nl) : (else_nl && !then_nl)
                if (!good) print f ":" start
                checked++
                open = 0
              }
            }
            END { if (open) print f ":" start " (no closing fi)"; print "#checked " checked + 0 }
          ' "$PROJECT_DIR/$_ip_f"
        done
  )"
  _ip_checked=0
  while IFS= read -r _ip_n; do
    _ip_checked=$((_ip_checked + ${_ip_n#\#checked }))
  done < <(printf '%s\n' "$_ip_no_newline" | grep '^#checked ' || true)
  _ip_no_newline="$(printf '%s\n' "$_ip_no_newline" | grep -v '^#checked ' | grep -v '^$' || true)"
  _ip_read_count="$(printf '%s\n' "$_ip_tty_reads" | grep -c . || true)"
  if [[ "$_ip_checked" -ne "$_ip_read_count" ]]; then
    _ip_no_newline="${_ip_no_newline:+$_ip_no_newline
}checked $_ip_checked of $_ip_read_count terminal reads"
  fi
  if [[ -n "$_ip_tty_reads" ]] && [[ -z "$_ip_no_newline" ]]; then
    pass "interactive-prompts: shipped terminal reads end the prompt line when they fall back"
  else
    printf '    fallbacks without a newline:\n%s\n' "${_ip_no_newline:-    (no terminal reads found)}" >&2
    fail "interactive-prompts: shipped terminal reads end the prompt line when they fall back"
  fi
fi

# Reset shared-process state so later test files see defaults
unset _TTY_INPUT
unset _MERGE_INTERACTIVE
_FRESH_SKIPPED_FILES=()
