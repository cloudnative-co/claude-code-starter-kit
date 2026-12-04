#!/bin/bash
# tests/unit/test-agent-workflow-docs.sh - Static checks for the agent workflow
# prompts adopted in docs/decisions/2026-12-ambition-bottleneck.md.
# Rule-bearing lines (verdict rules, gates, prohibitions, formats) are pinned
# verbatim so deleting or weakening a rule fails; explanatory prose is not.
# These only prove the rules are written down; whether a model follows them
# is checked in a real session, not here.

# _awd_has_lines FILE LINE... : every LINE occurs in FILE as a whole line.
_awd_has_lines() {
  local file="$1"; shift
  local line
  for line in "$@"; do
    if ! grep -qxF -- "$line" "$file"; then
      echo "  line missing in ${file#"$PROJECT_DIR"/}: $line" >&2
      return 1
    fi
  done
}

# _awd_frontmatter FILE : print the leading --- ... --- block.
_awd_frontmatter() {
  awk 'NR==1 && $0=="---" {in_fm=1; print; next} in_fm {print; if ($0=="---") exit}' "$1"
}

_awd_skill="$PROJECT_DIR/skills/verification-loop/SKILL.md"
_awd_verify="$PROJECT_DIR/commands/verify.md"
_awd_impossible="$PROJECT_DIR/commands/impossible.md"
_awd_patterns="$PROJECT_DIR/skills/prompt-patterns/SKILL.md"
_awd_planner="$PROJECT_DIR/agents/planner.md"

# --- verification-loop / /verify (candidate 4) ------------------------------

{
  test_name="agent-workflow-docs: verification-loop pins change set, verdict, PR gates and report format"
  if _awd_has_lines "$_awd_skill" \
      '- Tracked changes, staged and unstaged: `git diff HEAD --stat` and `git diff HEAD`' \
      '- Untracked files: `git ls-files --others --exclude-standard` (read each one)' \
      '- pre-commit: also `git diff --cached` — this is what the next commit contains' \
      '- pre-pr: also `git diff <base>...HEAD` against the PR base branch' \
      '- At minimum, review the added lines of the change set for credentials, tokens, and keys. Do not report PASS based on a repository-wide grep.' \
      'Listing the diff is not a review: report PASS only with the files and line ranges you read and what you found.' \
      'Checks in scope per mode: `quick` = Build (+ Types if the project has a type checker); `pre-commit` = Build, Types, Lint, Tests, Security; `full` and `pre-pr` = all six phases.' \
      '- `PASS` / `FAIL` — the check ran.' \
      '- `NOT RUN` — in scope but not executed; give the reason.' \
      '- `N/A` — the project has no such mechanism; give the reason.' \
      '- `SKIPPED (mode)` — out of scope for this mode; does not affect the verdict.' \
      'If the index differs from the working tree (pre-commit), tests ran against the working tree: say so in the evidence, and mark in-scope checks that could not cover the staged content `NOT RUN` (reason: index differs from working tree).' \
      '| Any in-scope check is FAIL | FAIL |' \
      '| No FAIL, but an in-scope check is NOT RUN | INCOMPLETE |' \
      '| Every in-scope check is PASS or N/A with a reason | PASS |' \
      'PR readiness is judged only in `pre-pr`. Report `READY for PR` only when all of these hold; otherwise `NOT READY`:' \
      '- Overall is PASS.' \
      '- The base branch was identified and `git diff <base>...HEAD` was covered by Security and Diff. Base unknown -> NOT READY.' \
      '- `git status --porcelain` was empty when verifying, so results do not depend on uncommitted edits. Dirty tree -> NOT READY.' \
      '- The verified commit SHA is in the report. SHA not recorded -> NOT READY.' \
      '`quick`, `full`, and `pre-commit` do not judge PR readiness.' \
      '- Automated check: `<command> -> <key output line>`.' \
      '- Review (Security without a scanner, Diff): the files and line ranges read, and the concrete findings.' \
      '- UI change: if the project'"'"'s test runner or a browser tool produced screenshots or traces, give their repository-relative paths. If none were produced, list the visual check under Not verified. Never require a tool the project does not have.' \
      'Mode:      [quick|full|pre-commit|pre-pr]' \
      'Commit:    <SHA> (working tree clean: yes/no)' \
      'Build:     [status] — evidence: ...' \
      'Types:     [status] — evidence: ...' \
      'Lint:      [status] — evidence: ...' \
      'Tests:     [status] (X/Y passed, Z% coverage) — evidence: ...' \
      'Security:  [status] — evidence: ...' \
      'Diff:      [status] (X files) — evidence: ...' \
      'Overall:   [PASS|FAIL|INCOMPLETE]' \
      'PR:        [READY for PR|NOT READY|not judged in this mode]' \
      'Commands run:' \
      'Not verified (reason):' \
      'Residual risk:' \
    && ! grep -qF 'git diff HEAD~1' "$_awd_skill"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: verification-loop frontmatter is unchanged"
  if [[ "$(_awd_frontmatter "$_awd_skill")" == $'---\nname: verification-loop\ndescription: Comprehensive verification system for Claude Code sessions. Use after implementation to validate correctness.\nwhen_to_use: Use when implementation is complete and the user wants verification before handoff, commit, or PR creation.\n---' ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: /verify defers to the skill and keeps the fallbacks"
  if _awd_has_lines "$_awd_verify" \
      'Use the `verification-loop` skill as the source of truth for phases, verdict rules, and the report format.' \
      '- `quick`: run the smallest build/type checks that fit the repository.' \
      '- `full` or empty: run build, type/lint, tests, security/log scan, and diff review where available.' \
      '- `pre-commit`: run checks relevant before committing, including the staged changes.' \
      '- `pre-pr`: run full verification plus the PR readiness checks; only this mode judges PR readiness.' \
      'Use the report format from the `verification-loop` skill. Even if that template lacks these fields, always report the commands run, each check not verified with its reason, and the residual risk. If the skill is not available, say so and report the overall verdict as INCOMPLETE.' \
    && ! grep -qF 'Overall PASS/FAIL' "$_awd_verify"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- /impossible (candidate 1) -----------------------------------------------

{
  test_name="agent-workflow-docs: /impossible pins subcommands, entry format and rules"
  if [[ "$(wc -l < "$_awd_impossible" | tr -d ' ')" -le 80 ]] \
    && _awd_has_lines "$_awd_impossible" \
      '- `add` (default): append one entry to `IMPOSSIBLE.md` at the project root. Create the file with a `# IMPOSSIBLE` heading if it does not exist. Number entries `IMP-001`, `IMP-002`, ... continuing from the highest existing ID.' \
      '- `review`: list entries whose Status is `open` or `retried-failed`. For `underspecified-goal` and `missing-check`, propose the better input or check that would allow a retry now. Flag entries whose Model differs from the current model as retry candidates. Do not retry anything automatically.' \
      '- `resolve <ID>`: ask the user for the retry result, append it to that entry'"'"'s Retry log (date, model, outcome), and set Status to `retried-succeeded` or `retried-failed`.' \
      '- Goal: <what done would have looked like>' \
      '- Model: <model used; self-reported by the agent>' \
      '- Prompt summary: <the request, summarized>' \
      '- Context: <relevant files, constraints, environment>' \
      '- Failed check: <the test, command, or review that did not pass, with its output; if no check existed or none was run, say so and why — never invent output>' \
      '- Cause: underspecified-goal | missing-check | model-limit | unknown' \
      '- Retry when: <the better input, the check to add first, or the model change to wait for>' \
      '- Status: open' \
      '- Retry log:' \
      '- Draft the entry or change, show it to the user, and write only after confirmation.' \
      '- Summarize prompts and context. Never write secrets, credentials, customer data, or absolute paths of private working directories.' \
      '- Whether to commit `IMPOSSIBLE.md` is the user'"'"'s decision; do not commit it yourself.' \
      '- Prefer `Cause: unknown` over guessing. Choose `model-limit` only when the goal and checks were clear and the agent still failed.'; then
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
  if grep -qxF "### 💬 スラッシュコマンド（${_awd_cmd_count}個）" "$PROJECT_DIR/README.md" \
    && grep -qF "├── commands/               # スラッシュコマンド（${_awd_cmd_count}個）" "$PROJECT_DIR/README.md" \
    && grep -qF '| `/impossible` |' "$PROJECT_DIR/README.md" \
    && grep -qF "**${_awd_cmd_count} slash commands**" "$PROJECT_DIR/README.en.md" \
    && grep -qF "├── commands/               # Slash commands (${_awd_cmd_count} files)" "$PROJECT_DIR/README.en.md" \
    && grep -qF '/impossible      #' "$PROJECT_DIR/README.en.md"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- prompt-patterns Goal-and-Check Brief (6B) -------------------------------

{
  test_name="agent-workflow-docs: prompt-patterns pins the Goal-and-Check Brief"
  if grep -qxF '### Goal-and-Check Brief' "$_awd_patterns" \
    && _awd_has_lines "$_awd_patterns" \
      'Goal: [the outcome, at the size you actually want]' \
      'Guardrails: [what must not change; what is off limits]' \
      'Done: [conditions a command can check; mark the rest human-check]' \
      'Check: [the exact commands that prove Done]' \
      'Escalate when: [when to stop and ask instead of guessing]' \
      'Do not ask me for step-by-step approval; choose the steps yourself.' \
      'Use this by default. Use the Phase-wise Gated Plan below only when the order of steps itself carries risk (migrations, data changes). If Done cannot be checked, add the missing check first.' \
    && ! grep -qF '/plan' "$_awd_patterns"; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

{
  test_name="agent-workflow-docs: prompt-patterns frontmatter is unchanged"
  if [[ "$(_awd_frontmatter "$_awd_patterns")" == $'---\nname: prompt-patterns\ndescription: Practical prompt patterns and techniques for effective Claude Code usage. Reference when crafting prompts, planning workflows, or debugging interactions.\nwhen_to_use: Use when the user wants help crafting prompts, planning an interaction strategy, or debugging prompt quality.\n---' ]]; then
    pass "$test_name"
  else
    fail "$test_name"
  fi
}

# --- planner output order (candidate 2) ---------------------------------------
# planner.md is the source of truth. commands/plan.md defers to it and carries a
# fallback in the same order for installs without agents (INSTALL_AGENTS and
# INSTALL_COMMANDS are independent). A real `claude -p` run showed the user-level
# ~/.claude/commands/plan.md wins over the built-in /plan, and that plan.md's own
# section list used to override planner.md's order (decision record, section 4).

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
    && _awd_has_lines "$_awd_planner" \
      'Prefer stating what must be true when done over scripting each step. Return these sections in this order:' \
      '- Done criteria: each with the command that would check it (state the command; do not assume you can run it). Mark criteria no command can check as `[human-check]`.'; then
    pass "$test_name"
  else
    echo "  planner order: $(_awd_planner_order)" >&2
    fail "$test_name"
  fi
}

_awd_plan="$PROJECT_DIR/commands/plan.md"

# _awd_plan_fallback_order : section labels of plan.md's no-planner fallback line.
_awd_plan_fallback_order() {
  grep -F -- '- If the `planner` agent is not available, write the plan yourself in this order: ' "$_awd_plan" \
    | sed -e 's/.*in this order: //' -e 's/ ([^)]*)//g' -e 's/\.$//' \
    | awk -v RS=', ' '{sub(/\n$/, ""); print}' | paste -sd '|' - \
    | sed 's/|assumptions|and open questions$//'
}

{
  test_name="agent-workflow-docs: /plan defers to the planner order and falls back to the same order"
  if _awd_has_lines "$_awd_plan" \
      'Use the `planner` agent to create a plan proportional to the task. Do not write code while planning unless the user explicitly asks to proceed.' \
      "- Follow the \`planner\` agent's Output sections and their order; do not ask it for a different structure." \
      '- If the `planner` agent is not available, write the plan yourself in this order: Done criteria (with the command that checks each, or `[human-check]`), Non-goals and guardrails, Verification, Files or modules likely affected, Steps (only where order matters), Risks, assumptions, and open questions.' \
      '4. Add implementation steps only where order or dependencies matter.' \
    && [[ "$(_awd_plan_fallback_order)" == "$_awd_expected_order" ]] \
    && ! grep -qiE 'step-by-step|Proposed steps' "$_awd_plan"; then
    pass "$test_name"
  else
    echo "  plan.md fallback order: $(_awd_plan_fallback_order)" >&2
    fail "$test_name"
  fi
}
