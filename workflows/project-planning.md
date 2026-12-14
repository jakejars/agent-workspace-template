---
description: Turn a goal into a scoped plan with observable outcomes and a safe first step.
read_when: Scoping a new project, breaking down work or recovering a stalled plan.
---

# Plan a project

## Inputs

Read `build-notes/project.md` and `build-notes/task.md`. Check the current files
against those notes. If a plan is already active, resume it. Identify the user,
desired outcome, constraints and any existing behaviour that must survive.

## Steps

1. Describe the smallest useful result in the user's terms. Give one realistic
   example that should succeed and one case the result must handle or reject.
2. Separate required work, conveniences and later ideas. Call out exclusions and
   assumptions. Test the riskiest assumption before relying on it.
3. Order steps by dependencies. For each, name the output, the observable check
   and who can judge it. Include recovery for changes that could lose work.
4. Mark where an owner decision is genuinely needed. Keep independent steps
   moving. Planning alone does not authorise implementation or release.

## Output

For a small job, use the checklist and single next action in `build-notes/task.md`.
For work spanning sessions or many files, use the existing plan format in
`build-notes/plans/<slug>.md`. Include Done when, Context, Steps, Decision log,
Surprises and Resume. Link it from the task note. Keep progress in one place.
Record reasons for rejected options alongside decisions.

## Check

Trace every required outcome to a step and a test. Could a fresh session identify
what has actually passed, what can safely be repeated and what to do next?
Leave unverified steps unticked. Record the review separately from script results.
