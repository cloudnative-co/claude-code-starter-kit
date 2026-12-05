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

# git grep with its output pinned, so a developer's git config
# (color.ui/color.grep=always, grep.column, grep.lineNumber, grep.fullName)
# cannot change the "file:line:text" lines the checks below parse, and the
# GIT_*_PATHSPECS variables cannot change which files '*.sh' selects.
_ip_git_grep() {
  env -u GIT_GLOB_PATHSPECS -u GIT_NOGLOB_PATHSPECS -u GIT_LITERAL_PATHSPECS -u GIT_ICASE_PATHSPECS \
    git -C "$PROJECT_DIR" -c color.ui=never -c color.grep=never -c grep.column=false \
    -c grep.lineNumber=false -c grep.fullName=false grep "$@"
}

# Every shipped prompt read from the terminal must redirect stderr before
# opening it, so the fallback stays silent. A read whose terminal redirect
# comes first, or that has no stderr redirect at all, is reported.
if ! git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
  skip "interactive-prompts: shipped terminal reads silence the open error" "needs a git checkout"
else
  _ip_tty_reads="$(
    _ip_git_grep -nE '(^|[^A-Za-z0-9_])read[[:space:]].*/dev/tty' \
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

  # Each of those reads must print a newline when it falls back, the way
  # lib/plugin-adoption.sh already did. Parsing shell to find "the fallback
  # branch" kept missing cases (elif, `else` inside a message, a newline after
  # `return`), so the reads must instead match one of three exact shapes
  # (leading whitespace aside). Anything else fails, and the fix is to use a
  # shape below or to extend this list after checking the new shape by hand:
  #   if read -r V 2>/dev/null < TTY; then true; else V="x"; printf "\n" >&2; fi
  #   if read -r V 2>/dev/null < TTY; then / true / else / V="x" / printf "\n" >&2 / fi
  #   if ! read -r V 2>/dev/null < TTY; then / printf "\n" >&2 / return N / fi
  # where TTY is /dev/tty or "${_TTY_INPUT:-/dev/tty}". The fallback newline
  # goes to stderr, so the prompt must too. Walking back from the read over
  # blank, `local`, assignment and if/else/fi/while lines (up to 8 lines),
  # every printf/echo line met before any other statement must be a single
  # statement (no `;`, `&&`, `||`) ending in `>&2` or `1>&2` (one exact
  # plugin-list line excepted). So a prompt chosen by if/else is checked on
  # both branches, `2>&2` does not count, and no stdout line can slip into a
  # prompt function's captured answer. There must be at least one. Awk
  # also reports how many reads it checked; that must match the grep above.
  _ip_no_newline="$(
    _ip_git_grep -lE '(^|[^A-Za-z0-9_])read[[:space:]].*/dev/tty' -- '*.sh' ':!tests' \
      | while IFS= read -r _ip_f; do
          awk -v f="$_ip_f" '
            function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
            function next_line(   l) { if ((getline l) > 0) return trim(l); return "<EOF>" }
            BEGIN {
              tty = "(/dev/tty|\"[$][{]_TTY_INPUT:-/dev/tty[}]\")"
              id = "[A-Za-z_][A-Za-z0-9_]*"
              nl = "printf \"\\\\n\" >&2"
              one = "^if read -r " id " 2>/dev/null < " tty "; then true; else " id "=\"[A-Za-z]\"; " nl "; fi$"
              head = "^if read -r " id " 2>/dev/null < " tty "; then$"
              neg = "^if ! read -r " id " 2>/dev/null < " tty "; then$"
            }
            # `>&2` (or `1>&2`) must end the line and be its only redirect:
            # `2>/dev/null >&2` would send the prompt to /dev/null.
            function to_stderr(l,   t) {
              t = l
              return l ~ /(^|[^0-9&])1?>&2$/ && gsub(/>/, "", t) == 1 && index(l, "<") == 0
            }
            # No stdout output is allowed next to a prompt: some prompt
            # functions return their answer on stdout (`x="$(_prompt_...)"`),
            # where a stray line would end up in the value. The one exception
            # is the plugin list line in lib/plugin-adoption.sh, matched
            # exactly; its caller does not capture stdout.
            function ends_line(l) {
              return f == "lib/plugin-adoption.sh" && l == "printf \"  ${BOLD:-}%s${NC:-}%s\\n\" \"$entry\" \"${desc:+ — $desc}\""
            }
            function stderr_prompt(   i, l, seen) {
              seen = 0; in_if = 0
              for (i = 1; i <= 8; i++) {
                l = prev[i]
                c = l; sub(/[[:space:]]+#[^"]*$/, "", c)
                # Any line holding printf/echo is checked, even one that starts
                # with if/local/an assignment (a one-line if/else prompt).
                if (l ~ /(^|[;[:space:]])(printf|echo)([[:space:]]|$)/) {
                  # One statement per line: a line that chains commands is
                  # not interpreted, it fails.
                  if (l ~ /;|&&|[|][|]/) return 0
                  if (to_stderr(l)) seen = 1
                  else if (!ends_line(l)) return 0
                  continue
                }
                # Inside an if/else (entered at `fi` or `else`), the walk must
                # reach the `if` header; stopping earlier would leave a branch
                # unchecked, so it fails. Trailing comments are ignored here.
                if (c ~ /^(fi|else)$/) { in_if = 1; continue }
                if (c ~ /^(if|elif)[[:space:]]/) { in_if = 0; continue }
                if (c == "" || c ~ /^(local[[:space:]]|[A-Za-z_][A-Za-z0-9_]*=|then$|do$|done$|while[[:space:]])/) continue
                break
              }
              if (in_if) return 0
              return seen
            }
            /^[[:space:]]*#/ { next }
            /(^|[^A-Za-z0-9_])read[[:space:]].*\/dev\/tty/ {
              line = trim($0); start = FNR; checked++; after_read = 1
              if (!stderr_prompt()) print f ":" start " (prompt not written to stderr just before the read)"
              split(line, w, " "); var = (w[2] == "!") ? w[5] : w[4]
              if (line ~ one) {
                if (index(line, "else " var "=\"") == 0) print f ":" start
              } else if (line ~ head) {
                l1 = next_line(); l2 = next_line(); l3 = next_line(); l4 = next_line(); l5 = next_line()
                if (!(l1 == "true" && l2 == "else" && l3 ~ ("^" var "=\"[A-Za-z]\"$") && l4 ~ ("^" nl "$") && l5 == "fi")) print f ":" start
              } else if (line ~ neg) {
                l1 = next_line(); l2 = next_line(); l3 = next_line()
                if (!(l1 ~ ("^" nl "$") && l2 ~ /^return [0-9]+$/ && l3 == "fi")) print f ":" start
              } else {
                print f ":" start
              }
            }
            # After a read block, forget the lines before it: the next read
            # must have its own prompt, not borrow this one (getline also
            # skipped the block body, which never reaches prev).
            after_read { for (i = 1; i <= 8; i++) prev[i] = ""; after_read = 0; next }
            { for (i = 8; i > 1; i--) prev[i] = prev[i - 1]; prev[1] = trim($0) }
            END { print "#checked " checked + 0 }
          ' "$PROJECT_DIR/$_ip_f" || printf '%s: the check could not read this file\n' "$_ip_f"
        done
  )" || true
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
  # Both checks only see reads that name /dev/tty on the read line itself. A
  # read through a variable holding the terminal path (in any spelling:
  # `t=/dev/tty`, `${X-/dev/tty}`, `${X:=/dev/tty}`, ...) would escape them.
  # So every other line that mentions /dev/tty must be one of these, none of
  # which reads a reply: the interactive installer handing the terminal to
  # setup.sh, and the plugin-adoption probe that only tests the terminal.
  _ip_tty_other="$(
    _ip_git_grep -nE '/dev/tty' -- '*.sh' ':!tests' \
      | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' \
      | grep -vE '^[^:]+:[0-9]+:.*(^|[^A-Za-z0-9_])read[[:space:]].*/dev/tty' \
      | grep -vE '^install[.]sh:[0-9]+:[[:space:]]*exec bash "[$]INSTALL_DIR/setup[.]sh" [$][{]_setup_args\[@\][+]"[$][{]_setup_args\[@\][}]"[}] </dev/tty$' \
      | grep -vE '^lib/plugin-adoption[.]sh:[0-9]+:[[:space:]]*\[\[ -r "[$][{]_TTY_INPUT:-/dev/tty[}]" \]\] [|][|] return 1$' \
      | grep -vE '^lib/plugin-adoption[.]sh:[0-9]+:[[:space:]]*\( : < "[$][{]_TTY_INPUT:-/dev/tty[}]" \) 2>/dev/null$' || true
  )"
  if [[ -n "$_ip_tty_other" ]]; then
    _ip_no_newline="${_ip_no_newline:+$_ip_no_newline
}other uses of /dev/tty (read the reply inline in one of the shapes above): $_ip_tty_other"
  fi
  if [[ -n "$_ip_tty_reads" ]] && [[ -z "$_ip_no_newline" ]]; then
    pass "interactive-prompts: shipped terminal reads end the prompt line when they fall back"
  else
    printf '    fallbacks without a newline:\n%s\n' "${_ip_no_newline:-    (no terminal reads found)}" >&2
    fail "interactive-prompts: shipped terminal reads end the prompt line when they fall back"
  fi
fi

# Reset shared-process state so later test files see defaults
unset -f _ip_git_grep
unset _TTY_INPUT
unset _MERGE_INTERACTIVE
_FRESH_SKIPPED_FILES=()
