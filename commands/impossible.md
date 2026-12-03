---
description: Record a task the agent could not complete in the project's IMPOSSIBLE.md, review open entries for a retry, or resolve one after retrying.
argument-hint: "[add|review|resolve <ID>] [task]"
disable-model-invocation: true
---

# /impossible

Request: `$ARGUMENTS`

Keep a failure ledger next to the code: what the agent tried and failed at, with the
goal, prompt, context, and the check that failed. Many "impossible" tasks are only
underspecified, so each entry also records what better input or check to try next.
`/learn` promotes successes into skills; this command records failures.

## Subcommands

- `add` (default): append one entry to `IMPOSSIBLE.md` at the project root. Create the
  file with a `# IMPOSSIBLE` heading if it does not exist. Number entries `IMP-001`,
  `IMP-002`, ... continuing from the highest existing ID.
- `review`: list entries whose Status is `open` or `retried-failed`. For
  `underspecified-goal` and `missing-check`, propose the better input or check that
  would allow a retry now. Flag entries whose Model differs from the current model as
  retry candidates. Do not retry anything automatically.
- `resolve <ID>`: ask the user for the retry result, append it to that entry's Retry
  log (date, model, outcome), and set Status to `retried-succeeded` or
  `retried-failed`.

## Entry format

```markdown
## IMP-001: <short goal>
- Date: YYYY-MM-DD
- Goal: <what done would have looked like>
- Model: <model used; self-reported by the agent>
- Prompt summary: <the request, summarized>
- Context: <relevant files, constraints, environment>
- Failed check: <the test, command, or review that did not pass, with its output; if no check existed or none was run, say so and why — never invent output>
- Cause: underspecified-goal | missing-check | model-limit | unknown
- Retry when: <the better input, the check to add first, or the model change to wait for>
- Status: open
- Retry log:
```

## Rules

- Draft the entry or change, show it to the user, and write only after confirmation.
- Summarize prompts and context. Never write secrets, credentials, customer data, or
  absolute paths of private working directories.
- Whether to commit `IMPOSSIBLE.md` is the user's decision; do not commit it yourself.
- Prefer `Cause: unknown` over guessing. Choose `model-limit` only when the goal and
  checks were clear and the agent still failed.
