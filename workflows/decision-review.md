---
description: Compare options consistently and record the reason for a choice.
read_when: Choosing between alternatives or revisiting a decision after new evidence.
---

# Review a decision

## Inputs

Read the question, decision owner and constraints. Check `build-notes/project.md`
for scope, previous decisions and rejected options. Gather the evidence that has
changed since the last decision. Use `build-notes/taste.md` for relevant preferences.

## Steps

1. State what must be decided, by whom and by when, if known. Separate hard
   requirements from preferences. Identify the cost of delaying the choice.
2. Choose criteria before comparing options. Include the current approach when
   viable. Mark missing evidence as unknown. Avoid invented scores or weights.
3. Compare each option using the same criteria, including cost to maintain,
   reversibility and the consequence of being wrong. Cite evidence beside claims.
4. Argue for the strongest other option. Name the smallest observation or
   experiment that could change the recommendation.

## Output

Give a recommendation, a short comparison table, the deciding trade-off and
a trigger for reconsidering. Label the outcome proposed, decided or deferred.
For an adopted project decision, record the date, choice, reason, rejected
alternative and actual decision maker in `build-notes/project.md`. Keep a pending
decision and the next action in `build-notes/task.md`.

## Check

Could another reader explain why the runner-up lost and when it would win?
Confirm that every hard requirement has evidence. If one remains uncertain,
state the condition on the recommendation. A recommendation alone gives no
authority to act. Record who approved any commitment and where, if applicable.
