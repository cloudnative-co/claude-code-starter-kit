#!/bin/bash
# tests/unit/test-agent-workflow-docs.sh - Static checks for the agent workflow
# prompts adopted in docs/decisions/2026-12-ambition-bottleneck.md.
# These only prove the rules are written down; whether a model follows them
# is checked in a real session, not here.

# _awd_has_all FILE PATTERN... : every fixed-string PATTERN occurs in FILE.
_awd_has_all() {
  local file="$1"; shift
  local pattern
  for pattern in "$@"; do
    if ! grep -qF -- "$pattern" "$file"; then
      echo "  missing in ${file#"$PROJECT_DIR"/}: $pattern" >&2
      return 1
    fi
  done
}

# _awd_frontmatter FILE : print the leading --- ... --- block.
_awd_frontmatter() {
  awk 'NR==1 && $0=="---" {in_fm=1; print; next} in_fm {print; if ($0=="---") exit}' "$1"
}

# --- verification-loop / /verify (candidate 4) ------------------------------

_awd_skill="$PROJECT_DIR/skills/verification-loop/SKILL.md"
_awd_verify="$PROJECT_DIR/commands/verify.md"

{
  test_name="agent-workflow-docs: verification-loop report carries evidence and gaps"
  if _awd_has_all "$_awd_skill" \
      'evidence:' 'Commands run:' 'Not verified (reason):' 'Residual risk:' \
      'repository-relative paths' 'Listing the diff is not a review'; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: verification-loop reviews staged, untracked and PR changes"
  if _awd_has_all "$_awd_skill" \
      'git diff HEAD' 'git ls-files --others --exclude-standard' \
      'git diff --cached' 'git diff <base>...HEAD' \
    && ! grep -qF 'git diff HEAD~1' "$_awd_skill"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: verification-loop defines statuses and the verdict table"
  if _awd_has_all "$_awd_skill" \
      '`NOT RUN`' '`N/A`' '`SKIPPED (mode)`' \
      '| Any in-scope check is FAIL | FAIL |' \
      '| No FAIL, but an in-scope check is NOT RUN | INCOMPLETE |' \
      '| Every in-scope check is PASS or N/A with a reason | PASS |' \
      'index differs from working tree' \
      '`quick` = Build (+ Types if the project has a type checker)' \
      '`pre-commit` = Build, Types, Lint, Tests, Security' \
      '`full` and `pre-pr` = all six phases'; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: PR readiness is judged only in pre-pr with all gates"
  if _awd_has_all "$_awd_skill" \
      'PR readiness is judged only in `pre-pr`' \
      '- Overall is PASS.' \
      'was covered by Security and Diff' 'Base unknown -> NOT READY' \
      'git status --porcelain' 'Dirty tree -> NOT READY' \
      'SHA not recorded -> NOT READY' \
      '`quick`, `full`, and `pre-commit` do not judge PR readiness'; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: verification-loop frontmatter is unchanged"
  _awd_expected_fm=$'---\nname: verification-loop\ndescription: Comprehensive verification system for Claude Code sessions. Use after implementation to validate correctness.\nwhen_to_use: Use when implementation is complete and the user wants verification before handoff, commit, or PR creation.\n---'
  if [[ "$(_awd_frontmatter "$_awd_skill")" == "$_awd_expected_fm" ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: /verify defers to the skill and keeps the fallbacks"
  if _awd_has_all "$_awd_verify" \
      'verification-loop' '`quick`' '`full`' '`pre-commit`' '`pre-pr`' \
      'Even if that template lacks these fields, always report the commands run, each check not verified with its reason, and the residual risk.' \
      'If the skill is not available' 'INCOMPLETE' \
    && ! grep -qF 'Overall PASS/FAIL' "$_awd_verify"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- /impossible (candidate 1) -----------------------------------------------

_awd_impossible="$PROJECT_DIR/commands/impossible.md"

{
  test_name="agent-workflow-docs: /impossible defines the ledger, subcommands and safety rules"
  if [[ -f "$_awd_impossible" ]] \
    && [[ "$(wc -l < "$_awd_impossible" | tr -d ' ')" -le 80 ]] \
    && _awd_has_all "$_awd_impossible" \
      'IMPOSSIBLE.md' '`add`' '`review`' '`resolve <ID>`' 'IMP-001' \
      '- Goal:' '- Model:' '- Prompt summary:' '- Context:' '- Failed check:' 'never invent output' \
      '- Cause: underspecified-goal | missing-check | model-limit | unknown' \
      '- Retry when:' '- Status: open' '- Retry log:' \
      'retried-succeeded' 'retried-failed' \
      'write only after confirmation' 'Never write secrets' \
      'do not commit it yourself' 'Do not retry anything automatically'; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: /impossible is user-invoked only and adds no hook"
  _awd_imp_fm="$(_awd_frontmatter "$_awd_impossible")"
  if [[ "$_awd_imp_fm" == *$'\n''disable-model-invocation: true'$'\n'* ]] \
    && [[ "$_awd_imp_fm" == *$'\n''description: '* ]] \
    && ! grep -rqs 'impossible' "$PROJECT_DIR/features" "$PROJECT_DIR/lib/features.sh" "$PROJECT_DIR/wizard/registry.sh"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: /learn points failures to /impossible"
  if grep -qF '/impossible' "$PROJECT_DIR/commands/learn.md"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: README command counts match commands/*.md"
  _awd_cmd_count="$(find "$PROJECT_DIR/commands" -maxdepth 1 -name '*.md' -type f | wc -l | tr -d ' ')"
  if _awd_has_all "$PROJECT_DIR/README.md" \
      "### 💬 スラッシュコマンド（${_awd_cmd_count}個）" \
      "├── commands/               # スラッシュコマンド（${_awd_cmd_count}個）" '`/impossible`' \
    && _awd_has_all "$PROJECT_DIR/README.en.md" \
      "**${_awd_cmd_count} slash commands**" \
      "├── commands/               # Slash commands (${_awd_cmd_count} files)" '/impossible'; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- prompt-patterns Goal-and-Check Brief (6B) -------------------------------

_awd_patterns="$PROJECT_DIR/skills/prompt-patterns/SKILL.md"

{
  test_name="agent-workflow-docs: prompt-patterns has the Goal-and-Check Brief with all five parts"
  if _awd_has_all "$_awd_patterns" \
      '### Goal-and-Check Brief' 'Goal:' 'Guardrails:' 'Done:' 'Check:' 'Escalate when:' \
      'choose the steps yourself' 'Phase-wise Gated Plan below only when' \
    && ! grep -qF '/plan' "$_awd_patterns"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: prompt-patterns frontmatter is unchanged"
  _awd_expected_fm=$'---\nname: prompt-patterns\ndescription: Practical prompt patterns and techniques for effective Claude Code usage. Reference when crafting prompts, planning workflows, or debugging interactions.\nwhen_to_use: Use when the user wants help crafting prompts, planning an interaction strategy, or debugging prompt quality.\n---'
  if [[ "$(_awd_frontmatter "$_awd_patterns")" == "$_awd_expected_fm" ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- planner output order (candidate 2, planner-only branch) -----------------
# commands/plan.md is deliberately unchanged: whether ~/.claude/commands/plan.md
# wins over Claude Code's built-in /plan could not be confirmed (see the
# decision record, section 4).

_awd_planner="$PROJECT_DIR/agents/planner.md"
_awd_expected_order='Done criteria|Non-goals and guardrails|Verification|Files or modules likely affected|Steps|Risks'

# _awd_planner_order : section labels of planner.md's "## Output" bullets, in order.
_awd_planner_order() {
  awk '/^## /{in_out=($0=="## Output"); next} in_out && /^- /{
         label=substr($0,3); sub(/:.*/,"",label); sub(/, assumptions.*/,"",label); print label}' \
    "$_awd_planner" | paste -sd '|' -
}

{
  test_name="agent-workflow-docs: planner outputs done criteria before steps"
  if [[ "$(_awd_planner_order)" == "$_awd_expected_order" ]] \
    && _awd_has_all "$_awd_planner" '`[human-check]`' 'do not assume you can run it' \
      'Prefer stating what must be true when done over scripting each step'; then
    pass "$test_name"
  else
    echo "  planner order: $(_awd_planner_order)" >&2
    fail "$test_name"
  fi
}
