#!/bin/bash
# tests/unit/test-wce-recovery-supersede.sh
# An interrupted update-deps.mjs apply phase leaves package.json.bak,
# package-lock.json.bak and logs/.update-in-progress. A kit update that commits
# a new package pair must not be undone by those backups on the next hook run.
#
# Runs the real update functions and the real hook with an offline npm stand-in.
# Sourced by run-unit-tests.sh (helpers.sh already loaded, PROJECT_DIR set).

# Flags and STR_* below are read indirectly by the sourced libraries.
# shellcheck disable=SC2034
# shellcheck source=lib/colors.sh
source "$PROJECT_DIR/lib/colors.sh"
# shellcheck source=lib/prerequisites.sh
source "$PROJECT_DIR/lib/prerequisites.sh"
# shellcheck source=lib/features.sh
source "$PROJECT_DIR/lib/features.sh"
# shellcheck source=lib/template.sh
source "$PROJECT_DIR/lib/template.sh"
# shellcheck source=lib/json-builder.sh
source "$PROJECT_DIR/lib/json-builder.sh"
# shellcheck source=lib/snapshot.sh
source "$PROJECT_DIR/lib/snapshot.sh"
# shellcheck source=lib/merge.sh
source "$PROJECT_DIR/lib/merge.sh"
# shellcheck source=lib/dryrun.sh
source "$PROJECT_DIR/lib/dryrun.sh"
# shellcheck source=lib/deploy.sh
source "$PROJECT_DIR/lib/deploy.sh"
# shellcheck source=lib/update.sh
source "$PROJECT_DIR/lib/update.sh"

_wrs_tmp="$(mktemp -d)"
_wrs_tmp="$(builtin cd -P "$_wrs_tmp" && pwd -P)"
mkdir -p "$_wrs_tmp/bin"
# `npm test` fails; every other subcommand only records its name.
cat > "$_wrs_tmp/bin/npm" <<'NPM'
#!/bin/sh
printf '%s\n' "$1" >> "$WRS_TRACE"
[ "$1" = test ] && exit 1
exit 0
NPM
chmod +x "$_wrs_tmp/bin/npm"

# Pretty-printed like the pair renderer's output, so an unchanged pair stays
# byte-identical. Write a package pair: <dir> <version of a> <version of transitive b> [overrides]
_wrs_pair() {
  local dir="$1" a="$2" b="$3" overrides="${4:-}"
  mkdir -p "$dir"
  printf '{"dependencies":{"a":"%s"}%s}\n' "$a" \
    "${overrides:+,\"overrides\":$overrides}" | jq . > "$dir/package.json"
  printf '{"lockfileVersion":3,"packages":{"":{"dependencies":{"a":"%s"}},"node_modules/a":{"version":"%s"},"node_modules/b":{"version":"%s"}}}\n' \
    "$a" "$a" "$b" | jq . > "$dir/package-lock.json"
}

_wrs_same_pair() { # <left-dir> <right-dir> [right-suffix]
  cmp -s "$1/package.json" "$2/package.json${3:-}" \
    && cmp -s "$1/package-lock.json" "$2/package-lock.json${3:-}"
}

_wrs_copy_pair() { # <from-dir> <to-dir> [to-suffix]
  cp "$1/package.json" "$2/package.json${3:-}"
  cp "$1/package-lock.json" "$2/package-lock.json${3:-}"
}

# Build an install that was interrupted while moving a 1.0.0 to 9.0.0:
#   old/ = pair in the backups and snapshot, mid/ = untested current pair,
#   project/ = the kit. [overrides] is set only in the kit.
_wrs_setup() { # <case> <kit version of b> [overrides]
  _wrs_root="$_wrs_tmp/$1"
  _wrs_claude="$_wrs_root/home/.claude"
  _wrs_skill="$_wrs_claude/skills/web-content-extraction"
  _wrs_snapshot="$_wrs_claude/.starter-kit-snapshot"
  _wrs_snap_skill="$_wrs_snapshot/skills/web-content-extraction"
  _wrs_kit="$_wrs_root/project/skills/web-content-extraction"
  _wrs_marker="$_wrs_skill/logs/.update-in-progress"
  _wrs_pair "$_wrs_root/old" 1.0.0 1.0.0
  _wrs_pair "$_wrs_root/mid" 9.0.0 1.0.0
  _wrs_pair "$_wrs_kit" 1.0.0 "$2" "${3:-}"
  local dir
  for dir in "$_wrs_kit" "$_wrs_skill" "$_wrs_snap_skill"; do
    mkdir -p "$dir/scripts"
    cp "$PROJECT_DIR/skills/web-content-extraction/scripts/update-deps.mjs" \
      "$dir/scripts/update-deps.mjs"
  done
  mkdir -p "$_wrs_skill/logs"
  _wrs_copy_pair "$_wrs_root/old" "$_wrs_snap_skill"
  _wrs_copy_pair "$_wrs_root/mid" "$_wrs_skill"
  _wrs_copy_pair "$_wrs_root/old" "$_wrs_skill" .bak
  printf '{"pid":1,"specs":["a@9.0.0"]}' > "$_wrs_marker"
  : > "$_wrs_root/trace"
}

_wrs_kit_update() {
  (
    PROJECT_DIR="$_wrs_root/project" CLAUDE_DIR="$_wrs_claude"
    INSTALL_AGENTS=false INSTALL_RULES=false INSTALL_COMMANDS=false
    INSTALL_SKILLS=true KIT_MDM_MANAGED=false DRY_RUN=false
    _MERGE_INTERACTIVE=false _SNAPSHOT_BOOTSTRAPPED=false
    STR_UPDATE_SNAPSHOT=snapshot STR_UPDATE_SNAPSHOT_DONE="done"
    _UPDATE_ALL_UPDATED_FILES=(); _UPDATE_ALL_SKIPPED_FILES=()
    _progress_step() { :; }; _progress_tick() { :; }
    _update_phase_content "$PROJECT_DIR" "$_wrs_claude" "$_wrs_snapshot" \
      && _update_phase_snapshot "$_wrs_claude" "$_wrs_snapshot"
  ) > "$_wrs_root/kit.out" 2>&1
}

_wrs_pair_update() {
  (
    _SNAPSHOT_BOOTSTRAPPED=false DRY_RUN=false
    _update_auto_managed_wce_package_pair \
      "$_wrs_skill" "$_wrs_snap_skill" "$_wrs_kit"
  ) > "$_wrs_root/kit.out" 2>&1
}

_wrs_hook() {
  PATH="$_wrs_tmp/bin:$PATH" WRS_TRACE="$_wrs_root/trace" \
    node "$_wrs_skill/scripts/update-deps.mjs" --force \
    > "$_wrs_root/hook.out" 2>&1
}

# The archive holds the pre-update backups and the original marker.
_wrs_archived() {
  local archive
  archive="$(compgen -G "$_wrs_skill/logs/superseded-update.*")" || return 1
  _wrs_same_pair "$_wrs_root/old" "$archive" .bak \
    && grep -q 'a@9.0.0' "$archive/update-in-progress" \
    && [[ ! -e "$_wrs_skill/package.json.bak" ]] \
    && [[ ! -e "$_wrs_skill/package-lock.json.bak" ]]
}

# Nothing moved: pair, backups and marker are what the interruption left.
_wrs_untouched() {
  _wrs_same_pair "$_wrs_skill" "$_wrs_root/mid" \
    && _wrs_same_pair "$_wrs_root/old" "$_wrs_skill" .bak \
    && grep -q 'a@9.0.0' "$_wrs_marker" \
    && ! compgen -G "$_wrs_skill/logs/superseded-update.*" >/dev/null \
    && ! compgen -G "$_wrs_skill/*.stage.*" >/dev/null \
    && ! compgen -G "$_wrs_skill/*.backup.*" >/dev/null
}

if ! command -v node >/dev/null 2>&1; then
  fail "wce-recovery: node is required to run the real dependency hook"
else

# --- 1. Kit update across an interruption; the next hook run fails its tests ---
# "overrides" is the domutils fix; "lock-only" is a fix such as parse5, where
# overrides and dependency keys stay equal.
for _wrs_case in overrides lock-only; do
  _wrs_overrides=""
  [[ "$_wrs_case" == lock-only ]] || _wrs_overrides='{"b":"^2.0.0"}'
  _wrs_setup "$_wrs_case" 2.0.0 "$_wrs_overrides"
  _wrs_update_rc=0; _wrs_kit_update || _wrs_update_rc=$?
  _wrs_hook_rc=0; _wrs_hook || _wrs_hook_rc=$?
  if [[ "$_wrs_update_rc" == 0 && "$_wrs_hook_rc" == 1 ]] \
    && _wrs_same_pair "$_wrs_skill" "$_wrs_kit" \
    && [[ "$(< "$_wrs_root/trace")" == $'test\nci' ]] \
    && [[ ! -e "$_wrs_marker" ]]; then
    pass "wce-recovery: failed recovery after a kit update keeps the kit pair ($_wrs_case)"
  else
    fail "wce-recovery: old backups undid the kit update ($_wrs_case: update=$_wrs_update_rc hook=$_wrs_hook_rc)"
  fi
  if _wrs_archived \
    && grep -Fq "$_wrs_skill/logs/superseded-update" "$_wrs_root/kit.out"; then
    pass "wce-recovery: superseded backups stay available and are announced ($_wrs_case)"
  else
    fail "wce-recovery: superseded backups were lost or not announced ($_wrs_case)"
  fi
done

# --- 2. An install already updated by a kit without this step ---
_wrs_setup already-kit 2.0.0 '{"b":"^2.0.0"}'
_wrs_copy_pair "$_wrs_kit" "$_wrs_skill"
_wrs_copy_pair "$_wrs_kit" "$_wrs_snap_skill"
_wrs_update_rc=0; _wrs_kit_update || _wrs_update_rc=$?
_wrs_hook || true
if [[ "$_wrs_update_rc" == 0 ]] && _wrs_archived \
  && _wrs_same_pair "$_wrs_skill" "$_wrs_kit"; then
  pass "wce-recovery: a repeated kit update retires backups left by an older kit"
else
  fail "wce-recovery: backups left by an older kit can still undo it"
fi

# --- 3. Full re-setup has no real baseline ---
_wrs_setup fresh 2.0.0
_wrs_update_rc=0
(
  DRY_RUN=false _SNAPSHOT_BOOTSTRAPPED=false
  _wce_with_runtime_update_lock "$_wrs_skill" \
    _reconcile_fresh_wce_package_pair_locked "$_wrs_skill" "$_wrs_kit"
) > "$_wrs_root/kit.out" 2>&1 || _wrs_update_rc=$?
_wrs_hook || true
if [[ "$_wrs_update_rc" == 0 ]] && _wrs_archived \
  && _wrs_same_pair "$_wrs_skill" "$_wrs_kit"; then
  pass "wce-recovery: a full re-setup retires the old backups"
else
  fail "wce-recovery: a full re-setup left backups that undo it"
fi

# --- 4. No new kit generation: the interruption stays recoverable ---
_wrs_setup same-kit 1.0.0
_wrs_update_rc=0; _wrs_kit_update || _wrs_update_rc=$?
_wrs_kept=false
if _wrs_untouched; then _wrs_kept=true; fi
_wrs_hook || true
if [[ "$_wrs_update_rc" == 0 && "$_wrs_kept" == true ]] \
  && _wrs_same_pair "$_wrs_skill" "$_wrs_root/old" \
  && [[ ! -e "$_wrs_marker" && ! -e "$_wrs_skill/package.json.bak" ]]; then
  pass "wce-recovery: an interruption within one kit generation still rolls back"
else
  fail "wce-recovery: an unchanged kit broke the normal interruption recovery"
fi

# --- 5. A caught failure at any rename restores pair, backups and marker ---
_wrs_mv_original="$(declare -f _wce_package_pair_mv)"
_wrs_fail_result=""
_wrs_index=0
for _wrs_step in 'package.json.stage.*' 'package-lock.json.stage.*' \
  '.update-in-progress' 'package.json.bak' 'package-lock.json.bak'; do
  _wrs_index=$((_wrs_index + 1))
  for _wrs_mode in fail term; do
    _wrs_setup "fault-$_wrs_index-$_wrs_mode" 2.0.0 '{"b":"^2.0.0"}'
    # Only the forward rename has its source in the skill directory; the
    # restoring one starts from the archive and must succeed.
    _wce_package_pair_mv() {
      # shellcheck disable=SC2053 # the step is a glob on purpose
      if [[ "${1##*/}" == $_wrs_step && "$1" != *superseded-update* ]]; then
        [[ "$_wrs_mode" == term ]] || return 1
        mv -f "$1" "$2" || return 1
        kill -TERM "$BASHPID"
        return 0
      fi
      mv -f "$1" "$2"
    }
    _wrs_update_rc=0; _wrs_pair_update || _wrs_update_rc=$?
    eval "$_wrs_mv_original"
    _wrs_want=2; [[ "$_wrs_mode" == fail ]] || _wrs_want=143
    if [[ "$_wrs_update_rc" != "$_wrs_want" ]] || ! _wrs_untouched \
      || [[ -e "$_wrs_skill/logs/.update.lock" ]]; then
      _wrs_fail_result+=" $_wrs_step/$_wrs_mode(rc=$_wrs_update_rc)"
    fi
  done
done
if [[ -z "$_wrs_fail_result" ]]; then
  pass "wce-recovery: a failed or terminated kit commit restores the recovery state"
else
  fail "wce-recovery: partial kit commit left a mixed recovery state:$_wrs_fail_result"
fi

# --- 6. SIGKILL after any rename never leaves a mix of generations ---
_wrs_kill_result=""
for _wrs_step in 1 2 3 4 5; do
  _wrs_setup "kill-$_wrs_step" 2.0.0 '{"b":"^2.0.0"}'
  _wrs_count=0
  _wce_package_pair_mv() {
    mv -f "$1" "$2" || return 1
    _wrs_count=$((_wrs_count + 1))
    [[ "$_wrs_count" != "$_wrs_step" ]] || kill -KILL "$BASHPID"
  }
  _wrs_update_rc=0; _wrs_pair_update || _wrs_update_rc=$?
  eval "$_wrs_mv_original"
  _wrs_hook || true
  # Before the marker moves the old generation is still a complete way back;
  # from then on the kit pair must survive.
  _wrs_expected="$_wrs_root/old"
  [[ "$_wrs_step" -lt 3 ]] || _wrs_expected="$_wrs_kit"
  if [[ "$_wrs_update_rc" == 0 ]] \
    || ! _wrs_same_pair "$_wrs_skill" "$_wrs_expected"; then
    _wrs_kill_result+=" step$_wrs_step(rc=$_wrs_update_rc)"
  fi
done
if [[ -z "$_wrs_kill_result" ]]; then
  pass "wce-recovery: a killed kit commit recovers to one complete generation"
else
  fail "wce-recovery: a killed kit commit mixed generations:$_wrs_kill_result"
fi

# --- 7. Only a marker without backups is cleared by a successful npm ci ---
_wrs_setup clear 2.0.0
_wrs_npm_ci() {
  PATH="$_wrs_tmp/bin:$PATH" WRS_TRACE="$_wrs_root/trace" \
    _wce_run_non_mdm_npm_ci "$_wrs_skill"
}
_wrs_clear_ok=true
_wrs_npm_ci || _wrs_clear_ok=false
[[ -e "$_wrs_marker" ]] || _wrs_clear_ok=false
rm -f "$_wrs_skill/package.json.bak" "$_wrs_skill/package-lock.json.bak"
_wrs_npm_ci || _wrs_clear_ok=false
[[ ! -e "$_wrs_marker" ]] || _wrs_clear_ok=false
if [[ "$_wrs_clear_ok" == true ]]; then
  pass "wce-recovery: npm ci clears only a marker that has no backups"
else
  fail "wce-recovery: npm ci handled the interruption marker incorrectly"
fi

fi

rm -rf "$_wrs_tmp"
