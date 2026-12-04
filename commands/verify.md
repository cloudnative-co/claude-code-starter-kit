---
description: Run repository verification using the verification-loop skill.
argument-hint: "[quick|full|pre-commit|pre-pr]"
---

# /verify

Mode: `$ARGUMENTS`

Use the `verification-loop` skill as the source of truth for phases, verdict rules, and the report format.

## Behavior

- `quick`: run the smallest build/type checks that fit the repository.
- `full` or empty: run build, type/lint, tests, security/log scan, and diff review where available.
- `pre-commit`: run checks relevant before committing, including the staged changes.
- `pre-pr`: run full verification plus the PR readiness checks; only this mode judges PR readiness.

## Output

Use the report format from the `verification-loop` skill. Even if that template lacks these fields, always report the commands run, each check not verified with its reason, and the residual risk. If the skill is not available, say so and report the overall verdict as INCOMPLETE.
