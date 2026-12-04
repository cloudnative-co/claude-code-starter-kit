#!/bin/bash
# tests/unit/test-codex-setup.sh - Unit tests for lib/codex-setup.sh state handling
#
# Sourced by run-unit-tests.sh (helpers.sh already loaded).
# shellcheck disable=SC2034

# Minimal stubs required by lib/codex-setup.sh
info() { printf '%s\n' "$*"; }
ok() { printf '%s\n' "$*"; }
warn() { printf '%s\n' "$*" >&2; }
section() { printf '%s\n' "$*"; }
is_true() { [[ "${1:-false}" == "true" ]]; }
is_msys() { return 1; }
_get_shell_rc_file() { printf '%s\n' "$HOME/.bashrc"; }

# shellcheck source=lib/prerequisites.sh
source "$PROJECT_DIR/lib/prerequisites.sh"

_get_shell_rc_file() { printf '%s\n' "$HOME/.bashrc"; }

# shellcheck disable=SC2034  # globals are consumed by sourced codex-setup.sh
STR_CODEX_SETUP_INCOMPLETE="Codex setup incomplete"
STR_CODEX_PLUGIN_ALREADY="Codex plugin already configured"
STR_CODEX_MCP_DRIFT_CLEANUP="Cleaning Codex MCP drift"
STR_CODEX_MCP_DRIFT_DONE="Removed duplicate Codex MCP"
STR_CODEX_MCP_DRIFT_KEEPING="Keeping MCP because cleanup failed"
STR_CODEX_MCP_KEEP_UNTIL_READY="Keeping MCP until plugin is fully ready"
STR_CODEX_MIGRATE_PROMPT="Migrate Codex MCP?"
STR_CODEX_MIGRATE_YES="Yes"
STR_CODEX_MIGRATE_NO="No"
STR_CODEX_MIGRATE_DONE="Migration complete"
STR_CODEX_MIGRATE_KEEP_MCP="Plugin setup incomplete. Keeping MCP."
STR_CODEX_MIGRATE_SKIP_NONINTERACTIVE="Migration needs interactive mode"
STR_CODEX_AUTH_NONINTERACTIVE_REQUIRED="Auth still needs interactive setup"
STR_CODEX_SETUP_TITLE="Codex setup"
STR_CODEX_SETUP_NOTE="Codex setup note"
STR_CODEX_CLI_ALREADY="Codex CLI already installed"
STR_CODEX_LOGIN_ALREADY="Codex login already complete"
STR_CODEX_AUTH_CHECKING="Checking Codex auth"
STR_CODEX_AUTH_REQUIRED="Codex auth required"
STR_CODEX_AUTH_CHATGPT="ChatGPT login"
STR_CODEX_AUTH_DEVICE="Device login"
STR_CODEX_API_KEY_PROMPT="API key login"
STR_CODEX_AUTH_SKIP="Skip"
STR_CODEX_AUTH_SKIPPED="Codex auth skipped"
STR_CODEX_AUTH_NOT_LOGGED_IN="Codex not logged in"
STR_CODEX_LOGIN_FAILED="Codex login failed"
STR_CODEX_LOGIN_RUNNING="Running Codex login"
STR_CODEX_LOGIN_DONE="Codex login done"
STR_CODEX_RESTART_HINT="Restart shell"
STR_CHOICE="Choice"

MOCK_HAS_PLUGIN=false
MOCK_HAS_MCP=false
MOCK_CLI_READY=false
MOCK_AUTH_READY=false
MOCK_SETUP_SUCCESS=false
MOCK_INSTALL_CLI_SUCCESS=true
MOCK_INSTALL_PLUGIN_SUCCESS=true
MOCK_REMOVE_MCP_SUCCESS=true
MOCK_SETUP_CALLS=0
MOCK_INSTALL_CLI_CALLS=0
MOCK_INSTALL_PLUGIN_CALLS=0
MOCK_REMOVE_MCP_CALLS=0

# shellcheck source=lib/codex-setup.sh
source "$PROJECT_DIR/lib/codex-setup.sh"

if _claude_plugin_list_has $'code-reviewer\ncodex@openai' "codex" \
  && ! _claude_plugin_list_has $'code-reviewer\ncodex-companion' "codex"; then
  pass "codex-setup: plugin list matching uses exact plugin names"
else
  fail "codex-setup: plugin list matching should not use substring matches"
fi

# Real `claude plugin list` (CLI v2.1.211+) renders the marker as "❯", not
# "-"/"*"/"+". Verified against live output on 2026-07-16.
_REAL_PLUGIN_LIST=$'Installed plugins:\n\n  ❯ claude-md-management@claude-plugins-official\n    Version: 1.0.0\n    Scope: user\n    Status: ✔ enabled\n\n  ❯ code-review@claude-plugins-official\n    Version: unknown\n    Scope: user\n    Status: ✔ enabled\n\n  ❯ codex@openai-codex\n    Version: 1.0.1\n    Scope: user\n    Status: ✔ enabled\n'
if _claude_plugin_list_has "$_REAL_PLUGIN_LIST" "codex" \
  && _claude_plugin_list_has "$_REAL_PLUGIN_LIST" "code-review" \
  && _claude_plugin_list_has "$_REAL_PLUGIN_LIST" "claude-md-management"; then
  pass "codex-setup: plugin list matching detects entries under the real ❯ marker"
else
  fail "codex-setup: plugin list matching should detect ❯-marked entries (real CLI output format)"
fi

if ! _claude_plugin_list_has "$_REAL_PLUGIN_LIST" "codex-tools" \
  && ! _claude_plugin_list_has "$_REAL_PLUGIN_LIST" "nonexistent-plugin"; then
  pass "codex-setup: plugin list matching under ❯ marker rejects non-matching/substring names"
else
  fail "codex-setup: plugin list matching under ❯ marker should not false-positive"
fi

if _claude_plugin_list_has $'  - foo-plugin@mkt\n' "foo-plugin" \
  && _claude_plugin_list_has $'  * foo-plugin@mkt\n' "foo-plugin" \
  && _claude_plugin_list_has $'  + foo-plugin@mkt\n' "foo-plugin" \
  && _claude_plugin_list_has $'foo-plugin@mkt\n' "foo-plugin"; then
  pass "codex-setup: plugin list matching still accepts legacy -/*/+ markers and bare name@marketplace lines"
else
  fail "codex-setup: plugin list matching regressed on legacy -/*/+ markers or bare name@marketplace lines"
fi

# macOS reports a 512-byte pipe limit (`ulimit -p` = 1). Bash 5.3 can block
# while materializing a large here-string before awk starts reading it, so keep
# the target entry beyond 4 KiB and exercise the production streaming path.
_LONG_PLUGIN_LIST="Installed plugins:"$'\n'
_long_plugin_index=0
while [[ "$_long_plugin_index" -lt 512 ]]; do
  _LONG_PLUGIN_LIST="${_LONG_PLUGIN_LIST}  filler-${_long_plugin_index}@marketplace"$'\n'
  _long_plugin_index=$((_long_plugin_index + 1))
done
_LONG_PLUGIN_LIST="${_LONG_PLUGIN_LIST}  ❯ codex@openai-codex"$'\n'
if [[ "${#_LONG_PLUGIN_LIST}" -gt 4096 ]] \
  && _claude_plugin_list_has "$_LONG_PLUGIN_LIST" "codex" \
  && ! _claude_plugin_list_has "$_LONG_PLUGIN_LIST" "codex-tools"; then
  pass "codex-setup: plugin list matching streams lists larger than 4 KiB"
else
  fail "codex-setup: plugin list matching should not block or misparse a large list"
fi
unset _LONG_PLUGIN_LIST _long_plugin_index

reset_codex_mocks() {
  # shellcheck disable=SC2034  # globals are consumed by sourced codex-setup.sh
  MOCK_HAS_PLUGIN=false
  MOCK_HAS_MCP=false
  MOCK_CLI_READY=false
  MOCK_AUTH_READY=false
  MOCK_SETUP_SUCCESS=false
  MOCK_INSTALL_CLI_SUCCESS=true
  MOCK_INSTALL_PLUGIN_SUCCESS=true
  MOCK_REMOVE_MCP_SUCCESS=true
  MOCK_SETUP_CALLS=0
  MOCK_INSTALL_CLI_CALLS=0
  MOCK_INSTALL_PLUGIN_CALLS=0
  MOCK_REMOVE_MCP_CALLS=0
  ENABLE_CODEX_PLUGIN=true
  WIZARD_NONINTERACTIVE=false
}

setup_fake_claude() {
  MOCK_CLAUDE_DIR="$(mktemp -d)"
  MOCK_CLAUDE_LOG="$MOCK_CLAUDE_DIR/claude.log"
  export MOCK_CLAUDE_LOG
  _SETUP_TMP_FILES+=("$MOCK_CLAUDE_DIR")
  cat >"$MOCK_CLAUDE_DIR/claude" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" > "${MOCK_CLAUDE_LOG}"
if [[ "${1:-}" == "mcp" && "${2:-}" == "list" ]]; then
  printf '%s' "${MOCK_CLAUDE_LIST_OUTPUT:-}"
  exit 0
fi
if [[ "${1:-}" == "plugin" && "${2:-}" == "list" ]]; then
  printf '%s' "${MOCK_CLAUDE_PLUGIN_LIST_OUTPUT:-}"
  exit 0
fi
if [[ "${1:-}" == "mcp" && "${2:-}" == "remove" ]]; then
  printf '%s' "${MOCK_CLAUDE_REMOVE_OUTPUT:-}"
  exit "${MOCK_CLAUDE_REMOVE_RC:-0}"
fi
exit 1
EOF
  chmod +x "$MOCK_CLAUDE_DIR/claude"
  MOCK_ORIG_PATH="$PATH"
  export PATH="$MOCK_CLAUDE_DIR:$PATH"
}

teardown_fake_claude() {
  export PATH="$MOCK_ORIG_PATH"
}

setup_fake_codex() {
  MOCK_CODEX_DIR="$(mktemp -d)"
  _SETUP_TMP_FILES+=("$MOCK_CODEX_DIR")
  cat >"$MOCK_CODEX_DIR/codex" <<'EOF'
#!/bin/bash
if [[ "${1:-}" == "login" && "${2:-}" == "status" ]]; then
  printf 'Logged in using ChatGPT\n' >&2
  exit 0
fi
if [[ "${1:-}" == "login" && "${2:-}" == "--with-api-key" ]]; then
  cat >/dev/null
  exit 0
fi
exit 1
EOF
  chmod +x "$MOCK_CODEX_DIR/codex"
  MOCK_ORIG_PATH="$PATH"
  export PATH="$MOCK_CODEX_DIR:$PATH"
}

teardown_fake_codex() {
  export PATH="$MOCK_ORIG_PATH"
}

# Legacy MCP detection should scan all scopes, not only -s user
setup_fake_claude
export MOCK_CLAUDE_LIST_OUTPUT=$'codex\n'
if _has_legacy_mcp \
  && assert_equals "mcp list" "$(cat "$MOCK_CLAUDE_LOG")"; then
  pass "codex-setup: _has_legacy_mcp checks all scopes via claude mcp list"
else
  fail "codex-setup: _has_legacy_mcp should not hardcode -s user"
fi
teardown_fake_claude

# install.sh runs setup.sh with stdin from /dev/tty; the Bun-based CLI fails on
# macOS with "EINVAL: invalid argument, kqueue" when it inherits that stdin.
# _claude_cli must hand the CLI an empty, non-terminal stdin instead.
_stdin_probe_dir="$(mktemp -d)"
_SETUP_TMP_FILES+=("$_stdin_probe_dir")
cat >"$_stdin_probe_dir/claude" <<'EOF'
#!/bin/bash
if [[ -t 0 ]]; then printf 'tty\n'; else printf 'stdin=[%s]\n' "$(cat)"; fi
EOF
chmod +x "$_stdin_probe_dir/claude"
if assert_equals "stdin=[]" \
  "$(printf 'inherited-input' | PATH="$_stdin_probe_dir:$PATH" _claude_cli plugin list)"; then
  pass "codex-setup: _claude_cli detaches stdin from the caller"
else
  fail "codex-setup: _claude_cli must run claude with stdin from /dev/null"
fi

# Every shipped `claude plugin|mcp|--version` call must detach stdin, either via
# _claude_cli or an explicit </dev/null (uninstall.sh is self-contained).
# Display lines are excluded only when the logging command (or a string-only
# continuation line) starts the line and no command separator or command
# substitution precedes the claude text, and the redirect only counts inside
# the claude command itself, so a bare call combined with `|| warn ...`,
# `warn ...; claude ...`, `info "$(claude ...)"` or `; cat </dev/null` is still
# reported.
if ! git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
  skip "codex-setup: shipped claude plugin/mcp/--version calls never inherit stdin" "needs a git checkout"
else
  _bare_claude_calls="$(
    cd "$PROJECT_DIR" && git grep -nE '(^|[^A-Za-z0-9_./-])claude[[:space:]]+(plugin|mcp|--version)' \
      -- setup.sh install.sh uninstall.sh 'lib/*.sh' 'wizard/*.sh' 'mdm/*.sh' 'features/*.sh' \
      | grep -vE ':[0-9]+:[[:space:]]*#' \
      | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(info|warn|printf|echo|_dryrun_log)[[:space:]]([^;|&$`]|[$][^(])*claude[[:space:]]+(plugin|mcp|--version)' \
      | grep -vE '^[^:]+:[0-9]+:[[:space:]]*"claude plugin (marketplace add|install) ' \
      | grep -vE '`claude plugin install`' \
      | grep -vE 'claude[[:space:]]+(plugin|mcp|--version)([^|;&#]|>&|&>)*<[[:space:]]*/dev/null' || true
  )"
  if assert_equals "" "$_bare_claude_calls"; then
    pass "codex-setup: shipped claude plugin/mcp/--version calls never inherit stdin"
  else
    fail "codex-setup: claude CLI calls must use _claude_cli or </dev/null: $_bare_claude_calls"
  fi
fi

# The CLI treats a word it does not know as a prompt (`claude [options]
# [command] [prompt]`) and starts a session, so a shipped script must only pass
# subcommands that exist. The allowlist holds the first-level subcommands the
# shipped scripts call today; confirm a new one against `claude --help` before
# adding it. Known invocations are marked (`claude=plugin`) rather than dropping
# their whole line, so an unknown one sharing the line is still reported.
# `_claude_cli` is matched anywhere; a bare `claude` only in command position,
# which keeps display strings out. Not covered: flags before the word,
# arguments held in variables, second-level subcommands, and wrappers other
# than the listed keywords.
if ! git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree &>/dev/null; then
  skip "codex-setup: shipped scripts only call claude subcommands that exist" "needs a git checkout"
else
  _claude_known_subcommands='plugin|mcp'
  _claude_grep_bol='^[^:]+:[0-9]+:'
  _unknown_claude_calls="$(
    cd "$PROJECT_DIR" && git grep -nE '(^|[^A-Za-z0-9_])(_claude_cli|claude)[[:space:]]+[a-z]' \
      -- setup.sh install.sh uninstall.sh 'lib/*.sh' 'wizard/*.sh' 'mdm/*.sh' 'features/*.sh' \
      | grep -vE "${_claude_grep_bol}[[:space:]]*#" \
      | sed -E "s/(_claude_cli|claude)[[:space:]]+(${_claude_known_subcommands})([^A-Za-z0-9_-]|\$)/\\1=\\2\\3/g" \
      | grep -E "((${_claude_grep_bol}|[;&|(){!\`])[[:space:]]*|(${_claude_grep_bol}|[^A-Za-z0-9_])(if|elif|while|until|then|do|else|exec|command|time)[[:space:]]+)claude[[:space:]]+[a-z]|(${_claude_grep_bol}|[^A-Za-z0-9_])_claude_cli[[:space:]]+[a-z]" || true
  )"
  if assert_equals "" "$_unknown_claude_calls"; then
    pass "codex-setup: shipped scripts only call claude subcommands that exist"
  else
    fail "codex-setup: claude was called with a word that is not a known subcommand: $_unknown_claude_calls"
  fi
fi

# Legacy MCP removal should rely on scope-agnostic CLI removal
setup_fake_claude
export MOCK_CLAUDE_LIST_OUTPUT=$'codex\n'
export MOCK_CLAUDE_REMOVE_OUTPUT="removed"
if _remove_legacy_mcp \
  && assert_equals "mcp remove codex" "$(cat "$MOCK_CLAUDE_LOG")"; then
  pass "codex-setup: _remove_legacy_mcp removes codex without scope pinning"
else
  fail "codex-setup: _remove_legacy_mcp should not hardcode -s user"
fi
teardown_fake_claude

# Codex plugin detection should not match substrings such as codex-companion
setup_fake_claude
export MOCK_CLAUDE_PLUGIN_LIST_OUTPUT=$'codex-companion\n'
if ! _has_codex_plugin; then
  pass "codex-setup: _has_codex_plugin does not match codex-companion"
else
  fail "codex-setup: _has_codex_plugin should require exact codex plugin name"
fi
teardown_fake_claude

command() {
  if [[ "$1" == "-v" && "$2" == "codex" ]]; then
    return 1
  fi
  builtin command "$@"
}
_install_codex_cli() { return 1; }
run_func _setup_codex_plugin
unset -f command
if assert_equals "1" "$_RF_RC" \
  && assert_matches "Codex setup incomplete" "$_RF_STDERR"; then
  pass "codex-setup: _setup_codex_plugin returns non-zero when CLI install fails"
else
  fail "codex-setup: _setup_codex_plugin should fail when CLI install fails"
fi

_ensure_openai_key_for_codex() {
  export OPENAI_API_KEY="test-key"
  return 0
}
# stdin を読み捨てる: 即 return すると `printf | _run_with_timeout` の writer が
# SIGPIPE になり、pipefail 下でログイン失敗扱いになるレースがある（macOS CI で顕在化）
_run_with_timeout() { cat >/dev/null; return 0; }
_confirm_api_key_auth_ready() { return 1; }
set +e
run_func _prompt_codex_auth "$HOME/.bashrc" <<< $'3\n4\n'
set -e
if assert_equals "1" "$_RF_RC" \
  && assert_matches "Codex setup incomplete" "$_RF_STDERR" \
  && ! [[ "$_RF_STDERR" =~ Codex\ login\ failed ]]; then
  pass "codex-setup: API key smoke-test failure does not report login failure"
else
  fail "codex-setup: smoke-test failure after login success should not be reported as login failure"
fi

# Restore real helpers after the focused interactive-auth stubs above.
# shellcheck source=lib/prerequisites.sh
source "$PROJECT_DIR/lib/prerequisites.sh"
# shellcheck source=lib/codex-setup.sh
source "$PROJECT_DIR/lib/codex-setup.sh"

# ---------------------------------------------------------------------------
# OpenAI API key smoke test (_smoke_test_openai_key): the Responses probe must
# not depend on any model, and 401/403 are the only Responses failures.
# ---------------------------------------------------------------------------
STR_CODEX_API_KEY_SMOKE_TESTING="Checking OpenAI API key access"
STR_CODEX_API_KEY_SMOKE_OK="OpenAI API key access verified"
STR_CODEX_API_KEY_SMOKE_FAILED="OpenAI API key access check failed"
STR_CODEX_API_KEY_RETRY_YES="Retry"
STR_CODEX_API_KEY_RETRY_NO="Later"

_FAKE_CURL_LOG="$(mktemp)"
_FAKE_CURL_ARGV_LOG="$(mktemp)"
FAKE_CURL_MODELS_CODE=200
FAKE_CURL_RESPONSES_CODE=400
# Stands in for curl as _smoke_test_openai_key calls it: records the URL, the
# -d body and the --config stdin, prints the status code chosen for the URL.
curl() {
  printf '%s\n' "$*" >> "$_FAKE_CURL_ARGV_LOG"
  local _url="" _data="" _stdin=""
  while (($#)); do
    case "$1" in
      -d) _data="$2"; shift 2; continue ;;
      https://*) _url="$1" ;;
    esac
    shift
  done
  _stdin="$(cat)"
  printf 'url=%s data=%s stdin=%s\n' "$_url" "$_data" "${_stdin//$'\n'/|}" >> "$_FAKE_CURL_LOG"
  case "$_url" in
    */v1/models) printf '%s' "$FAKE_CURL_MODELS_CODE" ;;
    */v1/responses) printf '%s' "$FAKE_CURL_RESPONSES_CODE" ;;
    *) printf '000' ;;
  esac
}
_reset_fake_curl() {
  : > "$_FAKE_CURL_LOG"
  : > "$_FAKE_CURL_ARGV_LOG"
  FAKE_CURL_MODELS_CODE=200
  FAKE_CURL_RESPONSES_CODE=400
}

_smoke_saved_key="${OPENAI_API_KEY-}"
export OPENAI_API_KEY="sk-test-smoke-key"

# A model-less request is rejected as 400 once auth passes: that is success.
_reset_fake_curl
if _smoke_test_openai_key \
  && assert_matches "url=https://api.openai.com/v1/responses data=\{\} " "$(cat "$_FAKE_CURL_LOG")"; then
  pass "codex-smoke: models 200 + responses 400 passes with a {} body"
else
  fail "codex-smoke: a valid key (models 200, responses 400) should pass with a {} body"
fi

# The probe must name no model, so a model shutdown cannot break it.
_smoke_body="$(declare -f _smoke_test_openai_key)"
if ! [[ "$_smoke_body" =~ \"model\" ]] \
  && ! [[ "$(grep -o 'data=[^ ]*' "$_FAKE_CURL_LOG")" =~ model ]]; then
  pass "codex-smoke: the Responses probe names no model"
else
  fail "codex-smoke: the Responses probe must not name a model (retired models and per-project model limits break it)"
fi

for _code in 401 403; do
  _reset_fake_curl
  FAKE_CURL_RESPONSES_CODE="$_code"
  if ! _smoke_test_openai_key; then
    pass "codex-smoke: responses $_code fails the check"
  else
    fail "codex-smoke: responses $_code (no Responses access) should fail the check"
  fi
done

_reset_fake_curl
FAKE_CURL_MODELS_CODE=401
if ! _smoke_test_openai_key; then
  pass "codex-smoke: models 401 fails the check"
else
  fail "codex-smoke: models 401 (bad key) should fail the check"
fi

# The key travels on stdin (--config -), never on argv.
_reset_fake_curl
_smoke_test_openai_key || true
if ! grep -q 'sk-test-smoke-key' "$_FAKE_CURL_ARGV_LOG" \
  && assert_equals "2" "$(grep -c 'stdin=header = "Authorization: Bearer sk-test-smoke-key"' "$_FAKE_CURL_LOG")"; then
  pass "codex-smoke: the key is passed on stdin, not argv"
else
  fail "codex-smoke: the key must reach curl via --config stdin only"
fi

_reset_fake_curl
OPENAI_API_KEY=""
if ! _smoke_test_openai_key && ! [[ -s "$_FAKE_CURL_LOG" ]]; then
  pass "codex-smoke: an empty key fails without calling the API"
else
  fail "codex-smoke: an empty key should fail before any API call"
fi

# Retry after a failed smoke test must ask for a new key: the current key still
# passes /v1/models, so _ensure_openai_key_for_codex would hand it back unchanged.
_SMOKE_RESULTS=()
_SMOKE_CALLS=0
_PROMPT_KEY_CALLS=0
_ENSURE_KEY_CALLS=0
_smoke_test_openai_key() {
  local _rc="${_SMOKE_RESULTS[$_SMOKE_CALLS]:-1}"
  _SMOKE_CALLS=$((_SMOKE_CALLS + 1))
  return "$_rc"
}
_prompt_openai_key() {
  _PROMPT_KEY_CALLS=$((_PROMPT_KEY_CALLS + 1))
  export OPENAI_API_KEY="sk-test-new-key"
  return 0
}
_ensure_openai_key_for_codex() {
  _ENSURE_KEY_CALLS=$((_ENSURE_KEY_CALLS + 1))
  return 0
}
_run_with_timeout() { cat >/dev/null; return 0; }

_SMOKE_RESULTS=(1 0)
run_func _confirm_api_key_auth_ready "$HOME/.bashrc" <<< $'1\n'
if assert_equals "0" "$_RF_RC" \
  && assert_equals "2" "$_SMOKE_CALLS" \
  && assert_equals "1" "$_PROMPT_KEY_CALLS" \
  && assert_equals "0" "$_ENSURE_KEY_CALLS"; then
  pass "codex-smoke: retry after a failed smoke test asks for a new key"
else
  fail "codex-smoke: retry should prompt for a new key, not reuse the current one (smoke=$_SMOKE_CALLS prompt=$_PROMPT_KEY_CALLS ensure=$_ENSURE_KEY_CALLS)"
fi

_SMOKE_RESULTS=(1)
_SMOKE_CALLS=0
_PROMPT_KEY_CALLS=0
run_func _confirm_api_key_auth_ready "$HOME/.bashrc" <<< $'2\n'
if assert_equals "1" "$_RF_RC" \
  && assert_equals "1" "$_SMOKE_CALLS" \
  && assert_equals "0" "$_PROMPT_KEY_CALLS"; then
  pass "codex-smoke: declining the retry returns failure without prompting"
else
  fail "codex-smoke: declining the retry should return 1 without prompting (rc=$_RF_RC prompt=$_PROMPT_KEY_CALLS)"
fi

unset -f curl _reset_fake_curl
rm -f "$_FAKE_CURL_LOG" "$_FAKE_CURL_ARGV_LOG"
if [[ -n "$_smoke_saved_key" ]]; then
  export OPENAI_API_KEY="$_smoke_saved_key"
else
  unset OPENAI_API_KEY
fi
# shellcheck source=lib/prerequisites.sh
source "$PROJECT_DIR/lib/prerequisites.sh"
# shellcheck source=lib/codex-setup.sh
source "$PROJECT_DIR/lib/codex-setup.sh"

_has_codex_plugin() { [[ "$MOCK_HAS_PLUGIN" == "true" ]]; }
_has_legacy_mcp() { [[ "$MOCK_HAS_MCP" == "true" ]]; }
_codex_cli_ready() { [[ "$MOCK_CLI_READY" == "true" ]]; }
_codex_auth_ready() { [[ "$MOCK_AUTH_READY" == "true" ]]; }
_codex_fully_ready() { [[ "$MOCK_CLI_READY" == "true" && "$MOCK_AUTH_READY" == "true" && "$MOCK_HAS_PLUGIN" == "true" ]]; }
_setup_codex_plugin() { MOCK_SETUP_CALLS=$((MOCK_SETUP_CALLS + 1)); [[ "$MOCK_SETUP_SUCCESS" == "true" ]]; }
_install_codex_cli() { MOCK_INSTALL_CLI_CALLS=$((MOCK_INSTALL_CLI_CALLS + 1)); [[ "$MOCK_INSTALL_CLI_SUCCESS" == "true" ]]; }
_install_codex_plugin() { MOCK_INSTALL_PLUGIN_CALLS=$((MOCK_INSTALL_PLUGIN_CALLS + 1)); [[ "$MOCK_INSTALL_PLUGIN_SUCCESS" == "true" ]]; }
_remove_legacy_mcp() { MOCK_REMOVE_MCP_CALLS=$((MOCK_REMOVE_MCP_CALLS + 1)); [[ "$MOCK_REMOVE_MCP_SUCCESS" == "true" ]]; }

# _run_with_timeout fallback must preserve stdout for command substitution
command() {
  if [[ "$1" == "-v" && "$2" == "timeout" ]]; then
    return 1
  fi
  builtin command "$@"
}
_timeout_result="$(_run_with_timeout 5 bash -lc 'printf "Logged in using ChatGPT"')"
_timeout_rc=$?
unset -f command
if assert_equals "0" "$_timeout_rc" \
  && assert_equals "Logged in using ChatGPT" "$_timeout_result"; then
  pass "codex-setup: _run_with_timeout fallback preserves stdout for command substitution"
else
  fail "codex-setup: _run_with_timeout fallback should preserve stdout"
fi
setup_fake_codex
if _status="$(_codex_login_status)"; then
  if assert_equals "Logged in using ChatGPT" "$_status"; then
    pass "codex-setup: _codex_login_status accepts stderr-based status output"
  else
    fail "codex-setup: _codex_login_status should preserve stderr-based status text"
  fi
else
  fail "codex-setup: _codex_login_status should succeed when status is printed to stderr"
fi
teardown_fake_codex
unset -f command 2>/dev/null || true

# State A: plugin present / MCP absent / auth incomplete should not be treated as done
reset_codex_mocks
MOCK_HAS_PLUGIN=true
run_func run_codex_setup
if assert_equals "0" "$_RF_RC" \
  && assert_equals "1" "$MOCK_SETUP_CALLS" \
  && assert_matches "Codex setup incomplete" "$_RF_STDERR"; then
  pass "codex-setup: State A keeps setup path when plugin exists but auth is incomplete"
else
  fail "codex-setup: State A should continue setup when auth is incomplete"
fi

# State B: cleanup failure should be visible and keep MCP
reset_codex_mocks
MOCK_HAS_PLUGIN=true
MOCK_HAS_MCP=true
MOCK_CLI_READY=true
MOCK_AUTH_READY=true
MOCK_REMOVE_MCP_SUCCESS=false
run_func run_codex_setup
if assert_equals "0" "$_RF_RC" \
  && assert_equals "1" "$MOCK_REMOVE_MCP_CALLS" \
  && assert_matches "Keeping MCP because cleanup failed" "$_RF_STDERR"; then
  pass "codex-setup: State B surfaces cleanup failure instead of silently swallowing it"
else
  fail "codex-setup: State B should warn when MCP cleanup fails"
fi

# State B: setup failure (not fully ready) must keep MCP — the legacy
# registration is the user's only working Codex path until setup succeeds
reset_codex_mocks
MOCK_HAS_PLUGIN=true
MOCK_HAS_MCP=true
MOCK_SETUP_SUCCESS=false
run_func run_codex_setup
if assert_equals "0" "$_RF_RC" \
  && assert_equals "1" "$MOCK_SETUP_CALLS" \
  && assert_equals "0" "$MOCK_REMOVE_MCP_CALLS"; then
  pass "codex-setup: State B keeps MCP when plugin setup fails"
else
  fail "codex-setup: State B must not remove MCP after a failed setup (setup_calls=$MOCK_SETUP_CALLS remove_calls=$MOCK_REMOVE_MCP_CALLS)"
fi

# State C: migration must keep MCP when setup is incomplete
reset_codex_mocks
MOCK_HAS_MCP=true
run_func run_codex_setup <<< $'1\n'
if assert_equals "0" "$_RF_RC" \
  && assert_equals "1" "$MOCK_SETUP_CALLS" \
  && assert_equals "0" "$MOCK_REMOVE_MCP_CALLS" \
  && assert_matches "Plugin setup incomplete. Keeping MCP." "$_RF_STDERR"; then
  pass "codex-setup: State C keeps MCP when plugin setup is incomplete"
else
  fail "codex-setup: State C should keep MCP until setup is fully ready"
fi

# State D: non-interactive fresh install should attempt both installs and warn on failure
reset_codex_mocks
WIZARD_NONINTERACTIVE=true
MOCK_INSTALL_CLI_SUCCESS=false
MOCK_INSTALL_PLUGIN_SUCCESS=false
run_func run_codex_setup
if assert_equals "0" "$_RF_RC" \
  && assert_equals "1" "$MOCK_INSTALL_CLI_CALLS" \
  && assert_equals "1" "$MOCK_INSTALL_PLUGIN_CALLS" \
  && assert_matches "Codex setup incomplete" "$_RF_STDERR"; then
  pass "codex-setup: State D reports incomplete non-interactive setup instead of silently ignoring failures"
else
  fail "codex-setup: State D should report incomplete setup on install failures"
fi
