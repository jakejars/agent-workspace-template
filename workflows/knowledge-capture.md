---
description: Save a reusable fact, preference, decision or procedure in one authoritative place.
read_when: Closing a task, correcting repeated mistakes or deciding what should survive a chat.
---

# Capture reusable knowledge

## Inputs

Start from the source, correction or outcome and the future question it would
help answer. Check the relevant notes and `docs/index.md` if present. In assistant
mode, use `memory/INDEX.md` to find an existing topic or thread.

## Steps

1. Separate observation, inference and owner preference. Keep a source locator,
   date and any expiry or condition. Omit private details that are unnecessary.
2. Find the current home before writing. If evidence conflicts, flag the conflict
   and what would resolve it. Keep one-off exceptions with the task or run.
3. Update the smallest appropriate record and link to it from elsewhere.

   | What should survive? | Where it belongs |
   |---|---|
   | Current work and next action | `build-notes/task.md` |
   | Adopted project decision and reason | `build-notes/project.md` |
   | Confirmed standing preference and a visible check | `build-notes/taste.md` |
   | Reusable method or project reference | One doc with `description` and `read_when` in `docs/` |
   | Assistant fact needed a second time | An indexed `memory/topics/` note |
   | Assistant goal spanning several tasks | An indexed `memory/threads/` note |
   | Assistant event or historical evidence | A new dated entry in `memory/log/` |

4. In project mode, skip assistant memory. For a repeated correction, keep an
   example where the rule applies and a counterexample where it should not.
   Leave harness-owned advice alone.

## Output

Report what changed, where, why and what stayed uncertain. Link new topics or
threads from the memory index. For a docs change, regenerate the index with
`scripts/check-docs.sh --write`. Correct committed log entries with a new entry.

## Check

Try the original question from the entry file with no chat history. Can a reader
find the current answer, its source and its limits? Check both examples for a
new rule. If nothing durable emerged, say so and skip creating a new record.
