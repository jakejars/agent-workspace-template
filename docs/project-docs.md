# Project docs: findable, owned, checked

For a project's own `docs/` folder (none at the start: add it when a topic needs more than a line in
`AGENTS.md`). One topic per doc. Agents find docs from their frontmatter, so they read the one a task
needs instead of a reading list.

```yaml
---
description: Session lifecycle, expiry and refresh rules     # one line, at most 150 characters
read_when: changing auth, sessions, tokens or middleware      # the tasks that need it, not keywords
governs: [src/auth/**, src/middleware/session.*]              # optional: the code it describes
reviewed: 2026-11-08                                          # needed with governs
---
```

| What | How |
|---|---|
| The index | `docs/index.md` is generated: `scripts/check-docs.sh --write`. Never edit it by hand. |
| The gate | `scripts/check.sh` fails on a doc without `description` or `read_when`, a broken relative link, or a stale index. |
| Freshness | When code a doc `governs` changed after its `reviewed` date, the gate prints a WARN line (never a failure). Check the doc against the code, fix it, and move `reviewed`. |
| In a harness | One that reads the enforcement contract's `docs` entry can list the docs (description, read when) at the start of a session and point the agent at the doc that governs a file it touches. Any other agent reads the generated index like any file; `AGENTS.md` points at `docs/`. |

Keep references one level deep: a doc may link to another doc, not to a chain of them. Long work
gets a plan instead (`build-notes/plans/`, skill `.agents/skills/exec-plan`).

## Writing a workflow

Use a workflow for a method you want to repeat. Keep the current next action in
`build-notes/task.md` and the evidence with the work it describes. A plan tracks
one job across sessions. A workflow should make sense again next month.

1. Give the document a short `description` and a `read_when` that describes a real request.
2. **Inputs** name just the files, facts and decisions the job needs.
3. **Steps** say where to check the evidence before the next step relies on it.
4. **Output** names what to produce, where to put it and who can approve it.
5. **Check** gives a concrete test. Try a second case where the answer should change.

See the [optional workflows](../workflows/) for examples. To install one by hand,
copy just its Markdown file into the workspace's `docs/`, then run
`scripts/check-docs.sh --write` and `scripts/check.sh full`. If an existing index
is handwritten, preserve its contents in a separate doc before generating the index.
