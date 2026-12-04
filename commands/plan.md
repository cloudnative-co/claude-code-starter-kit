---
description: Restate the goal and done criteria, assess risks, and plan the change before writing code.
argument-hint: <task>
---

# /plan

Request: `$ARGUMENTS`

Use the `planner` agent to create a plan proportional to the task. Do not write code while planning unless the user explicitly asks to proceed.

## Steps

1. Restate the requested outcome, what must be true when done, and the non-goals.
2. Identify affected files, dependencies, and unknowns.
3. Define how each done criterion will be checked.
4. Add implementation steps only where order or dependencies matter.
5. Ask for confirmation only when the next action is ambiguous or risky.

## Output

- Follow the `planner` agent's Output sections and their order; do not ask it for a different structure.
- If the `planner` agent is not available, write the plan yourself in this order: Done criteria (with the command that checks each, or `[human-check]`), Non-goals and guardrails, Verification, Files or modules likely affected, Steps (only where order matters), Risks, assumptions, and open questions.
- When the plan needs a formal pass/fail eval, use `/eval define`.
