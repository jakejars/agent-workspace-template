#!/usr/bin/env bash
# selftest.sh: sets up both starts in a temporary folder and proves the checks, hooks and upgrades.
# Run from anywhere: tests/selftest.sh. Prints one line per case; exits 1 if any case fails.
set -uo pipefail
TPL="$(cd "$(dirname "$0")/.." && pwd)"; W="$TPL/bin/workspace"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL="$TMP/gitconfig" GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
pass=0 fail=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "  ok    $1"; pass=$((pass + 1)); else echo "  FAIL  $1"; fail=$((fail + 1)); fi; }
no() { ok "$1" "! { $2; }"; }
jtrue() {  # jtrue <file> <python expression on d>: true when the JSON in <file> makes it true
  python3 -I -c 'import json, sys; d = json.load(open(sys.argv[1])); sys.exit(0 if eval(sys.argv[2]) else 1)' "$1" "$2"
}
edit() {  # edit <file> <old> <new>: replace text in a file (portable, no sed -i)
  python3 -I -c 'import sys; p, a, b = sys.argv[1:4]; s = open(p).read(); assert a in s, a; open(p, "w").write(s.replace(a, b, 1))' "$1" "$2" "$3"
}
hook() {  # hook <dir> <harness> <script> <json>: run one agent hook the way that agent would
  (cd "$1" && printf '%s' "$4" | AGENT_HARNESS="$2" CLAUDE_PROJECT_DIR="$1" "$1/scripts/hooks/$3")
}

echo "project start:"
P="$TMP/proj"; "$W" init project "$P" >/dev/null
ok "init made the core" "[[ -f $P/AGENTS.md && -f $P/build-notes/task.md && -x $P/scripts/check.sh ]]"
ok "version recorded" "[[ \$(cat $P/scripts/TEMPLATE_VERSION) == \$($W version) ]]"
ok "agent hooks installed for Claude, Codex, Antigravity, hbh" "[[ -f $P/.claude/settings.json && -f $P/.codex/hooks.json && -f $P/.agents/hooks.json && -f $P/.hbh/workspace.json ]]"
ok "git hooks switched on" "[[ \$(git -C $P config core.hooksPath) == .githooks ]]"
ok "fast gate passes" "(cd $P && scripts/check.sh)"
ok "first commit through the pre-commit hook" "(cd $P && git add -A && git commit -qm start)"
ok "init again keeps existing files" "$W init project $P | grep >/dev/null 'kept   AGENTS.md'"
for i in $(seq 1 55); do echo "line $i" >> "$P/AGENTS.md"; done
no "line ceiling catches a long AGENTS.md" "(cd $P && scripts/check.sh)"
git -C "$P" checkout -q AGENTS.md

echo "assistant start:"
A="$TMP/asst"; "$W" init assistant "$A" >/dev/null
ok "both starts leave workflows out" "[[ ! -e $P/docs && ! -e $A/docs ]]"
ok "memory folder and private terms file" "[[ -f $A/memory/INDEX.md && -f $A/.scrub-patterns ]]"
ok ".scrub-patterns is gitignored" "git -C $A check-ignore -q .scrub-patterns"
ok "gate passes" "(cd $A && scripts/check.sh)"
echo "Bellwether" >> "$A/.scrub-patterns"
echo "met Bellwether today" > "$A/memory/log/2026-11-04-first.md"
no "private term in a file fails" "(cd $A && scripts/check.sh)"
echo "met the client today" > "$A/memory/log/2026-11-04-first.md"
ok "clean log entry passes" "(cd $A && scripts/check.sh)"
(cd "$A" && git add -A && git commit -qm start)
echo "edited" >> "$A/memory/log/2026-11-04-first.md"
no "editing an old log entry fails" "(cd $A && scripts/check.sh)"
git -C "$A" checkout -q memory/log/2026-11-04-first.md
echo "# People" > "$A/memory/topics/people.md"
no "topic missing from the index fails" "(cd $A && scripts/check.sh)"
echo "| [people](topics/people.md) | who is who |" >> "$A/memory/INDEX.md"
ok "indexed topic passes" "(cd $A && scripts/check.sh)"
mv "$A/.scrub-patterns" "$TMP/sp"
no "missing .scrub-patterns fails" "(cd $A && scripts/check.sh)"
mv "$TMP/sp" "$A/.scrub-patterns"

echo "threads and runs:"
printf '# Thread: homelab\nState: live. Updated: 2026-11-04.\n\n## Goal\nquiet\n' > "$A/memory/threads/homelab.md"
no "thread missing from the index fails" "(cd $A && scripts/check.sh)"
echo "| [homelab](threads/homelab.md) | live | quiet so far | 2026-11-04 |" >> "$A/memory/INDEX.md"
ok "indexed thread passes" "(cd $A && scripts/check.sh)"
printf '# Thread: x\n\n## Goal\n' > "$A/memory/threads/nostate.md"; echo "| [nostate](threads/nostate.md) | | | |" >> "$A/memory/INDEX.md"
no "thread without a State line fails" "(cd $A && scripts/check.sh)"
rm "$A/memory/threads/nostate.md"; sed -i.bak '/nostate/d' "$A/memory/INDEX.md"; rm -f "$A/memory/INDEX.md.bak"
printf '# Thread: old\nState: live. Updated: 2025-01-01.\n' > "$A/memory/threads/old.md"; echo "| [old](threads/old.md) | live | | 2025-01-01 |" >> "$A/memory/INDEX.md"
ok "stale live thread warns but passes" "(cd $A && scripts/check.sh > $TMP/gate.out && grep -q 'WARN.*old.md' $TMP/gate.out)"
rm "$A/memory/threads/old.md"; sed -i.bak '/threads\/old.md/d' "$A/memory/INDEX.md"; rm -f "$A/memory/INDEX.md.bak"
mkdir -p "$A/memory/log/2026-11-04-first-run"
no "log folder without run.md fails" "(cd $A && scripts/check.sh)"
printf 'Thread: homelab\n\nDid the thing.\n' > "$A/memory/log/2026-11-04-first-run/run.md"; echo "result" > "$A/memory/log/2026-11-04-first-run/report.txt"
ok "run folder with run.md and a deliverable passes" "(cd $A && scripts/check.sh)"
ok "hook: editing an uncommitted run.md allowed" "hook $A claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$A/memory/log/2026-11-04-first-run/run.md\",\"new_string\":\"x\"}}'"
(cd "$A" && git add -A && git commit -qm run)
no "hook: editing a committed run.md blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$A/memory/log/2026-11-04-first-run/run.md\",\"new_string\":\"x\"}}'"
echo "edited" >> "$A/memory/log/2026-11-04-first-run/report.txt"
no "editing a committed deliverable fails the gate" "(cd $A && scripts/check.sh)"
git -C "$A" checkout -q memory/log/2026-11-04-first-run/report.txt
for i in $(seq 1 160); do echo "x" >> "$A/memory/threads/homelab.md"; done
no "thread over 150 lines fails" "(cd $A && scripts/check.sh)"
git -C "$A" checkout -q memory/threads/homelab.md

echo "agent hooks:"
ok "session start shows the next action" "hook $A claude session-start.sh '{}' | grep >/dev/null 'Next action'"
ok "session start shows the memory index" "hook $A claude session-start.sh '{}' | grep >/dev/null 'topics/people.md'"
ok "Antigravity session start is JSON" "hook $A agy session-start.sh '{}' | python3 -c 'import json,sys; json.load(sys.stdin)[\"injectSteps\"]'"
no "Claude: --no-verify blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git commit --no-verify -m x\"}}'"
no "Codex: force-push blocked" "hook $A codex before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git push -f origin main\"}}'"
ok "force-with-lease allowed" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git push --force-with-lease\"}}'"
no "hard reset blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git reset --hard HEAD~1\"}}'"
no "rm -rf outside the project blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"rm -rf ~/Documents\"}}'"
ok "rm -rf inside the project allowed" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"rm -rf $A/build\"}}'"
ok "heredoc prose naming rm -rf outside allowed (#41)" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"cat <<'\''EOF'\'' > notes.md\nrm -rf ~/Documents\ngit push --force\nEOF\"}}'"
ok "quoted text naming rm -rf outside allowed (#41)" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo \\\"never run rm -rf ~/Documents\\\" && git commit -m \\\"skip --no-verify note\\\"\"}}'"
ok "non-rm pipeline paths allowed beside local rm (#28)" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"rm -rf build-local && /bin/cp -c ~/.cache/foo build-local && du -sh ~/Projects/other\"}}'"
ok "ssh remote rm allowed while local rm still checked (#23)" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"ssh jake-desktop-linux '\''rm -rf ~/Projects/scratch/build'\''\"}}'"
no "ssh followed by local external rm still blocked (#23)" "hook $A claude before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"ssh jake-desktop-linux '\''rm -rf ~/ok'\'' && rm -rf ~/Documents\"}}'"
ok "owner-approved exact-path delete override allowed (#23)" "(cd $A && mkdir -p scripts/local && echo \"$TMP/approved-out\" > scripts/local/approved-deletes && printf '%s' '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"rm -rf $TMP/approved-out\"}}' | AGENT_HARNESS=claude CLAUDE_PROJECT_DIR=$A scripts/hooks/before-tool.sh && rm -f scripts/local/approved-deletes)"
no "unapproved sibling path still blocked with allowlist (#23)" "(cd $A && mkdir -p scripts/local && echo \"$TMP/approved-out\" > scripts/local/approved-deletes && printf '%s' '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"rm -rf $TMP/other-out\"}}' | AGENT_HARNESS=claude CLAUDE_PROJECT_DIR=$A scripts/hooks/before-tool.sh; rc=\$?; rm -f scripts/local/approved-deletes; exit \$rc)"
no "agent cannot write scripts/local/approved-deletes" "hook $A claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$A/scripts/local/approved-deletes\",\"content\":\"$HOME/Documents\"}}'"
no "editing an old log entry blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$A/memory/log/2026-11-04-first.md\",\"new_string\":\"x\"}}'"
ok "a new log entry allowed" "hook $A claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$A/memory/log/2026-11-05-next.md\",\"content\":\"x\"}}'"
no "editing a template script blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$A/scripts/check.sh\",\"new_string\":\"x\"}}'"
ok "editing scripts/local allowed" "hook $A claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$A/scripts/local/checks.sh\",\"new_string\":\"x\"}}'"
no "writing a private term blocked" "hook $A claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$A/notes.md\",\"content\":\"call bellwether\"}}'"
no "Codex apply_patch on an old log entry blocked" "hook $A codex before-tool.sh '{\"tool_name\":\"apply_patch\",\"tool_input\":{\"input\":\"*** Begin Patch\n*** Update File: memory/log/2026-11-04-first.md\n*** End Patch\"}}'"
ok "Antigravity block is a deny decision" "hook $A agy before-tool.sh '{\"toolCall\":{\"name\":\"run_command\",\"args\":{\"CommandLine\":\"git reset --hard\",\"Cwd\":\"$A\"}}}' | grep >/dev/null '\"decision\": \"deny\"'"
ok "Antigravity allows a safe command" "[[ -z \$(hook $A agy before-tool.sh '{\"toolCall\":{\"name\":\"run_command\",\"args\":{\"CommandLine\":\"ls\",\"Cwd\":\"$A\"}}}') ]]"
for i in $(seq 1 160); do echo "x" >> "$A/memory/topics/people.md"; done
no "after an edit: a too-long topic is reported" "hook $A claude after-edit.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$A/memory/topics/people.md\"}}'"
echo "# People" > "$A/memory/topics/people.md"
echo "change" > "$A/new-file.md"
no "before stop: asks for the gate after changes" "hook $A claude before-stop.sh '{}'"
ok "before stop: asks only once" "hook $A claude before-stop.sh '{}'"
(cd "$A" && scripts/check.sh >/dev/null)
echo "more" >> "$A/new-file.md"
ok "before stop: passing gate lets it stop" "(cd $A && scripts/check.sh) && hook $A claude before-stop.sh '{}'"

echo "json gate and receipt:"
ok "gate --json prints one JSON object that passes" "(cd $P && scripts/check.sh --json > $TMP/g.json) && jtrue $TMP/g.json \"d['result'] == 'PASS' and any(c['name'] == 'line ceilings' and c['status'] == 'ok' for c in d['checks'])\""
ok "JSON receipt written beside the text one" "jtrue \$(git -C $P rev-parse --absolute-git-dir)/last-check.json \"d['result'] == 'PASS' and d['tree']\""
ok "receipt --json: tree still matches" "(cd $P && scripts/check.sh receipt --json > $TMP/r.json) && jtrue $TMP/r.json \"d['tree_matches_now'] is True\""
echo "scratch" > "$P/scratch.md"
no "receipt --json: tree moved since" "(cd $P && scripts/check.sh receipt --json)"
rm "$P/scratch.md"
for i in $(seq 1 55); do echo "line $i" >> "$P/AGENTS.md"; done
ok "failing gate --json names the failing check and its output" "(cd $P && ! scripts/check.sh --json > $TMP/g.json) && jtrue $TMP/g.json \"d['result'] == 'FAIL' and any(c['name'] == 'line ceilings' and c['status'] == 'fail' and c['output_tail'] for c in d['checks'])\""
git -C "$P" checkout -q AGENTS.md

echo "hbh contract and the limits files:"
ok "hbh contract locks the limits and pins the Rules" "jtrue $P/.hbh/workspace.json \"'scripts/local/limits.env' in d['locked_paths'] and d['pinned_rules']['section'] == 'Rules'\""
no "hbh: --no-verify blocked" "hook $P hbh before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git commit --no-verify -m x\"}}'"
ok "hbh: a safe command allowed" "hook $P hbh before-tool.sh '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"ls\"}}'"
no "changing limits.env blocked" "hook $P claude before-tool.sh '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$P/scripts/local/limits.env\",\"new_string\":\"LINES_AGENTS=400\"}}'"
ok "creating a first ceilings.json allowed" "hook $P claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$P/scripts/ceilings.json\",\"content\":\"{}\"}}'"
echo '{}' > "$P/scripts/ceilings.json"
no "changing an existing ceilings.json blocked" "hook $P claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$P/scripts/ceilings.json\",\"content\":\"{}\"}}'"
rm "$P/scripts/ceilings.json"
ok "session start re-shows the Rules section" "hook $P claude session-start.sh '{}' | grep >/dev/null 'Rules (AGENTS.md)'"
ok "session start shows the task state" "hook $P claude session-start.sh '{}' | grep >/dev/null '(state: active)'"

echo "blocked exit:"
echo "work in progress" > "$P/wip.md"
no "before stop: asks when files changed and nothing passed" "hook $P claude before-stop.sh '{}'"
edit "$P/build-notes/task.md" "State: <active | blocked | done>." "State: blocked."
no "before stop: blocked without a reason still asks" "hook $P claude before-stop.sh '{}'"
ok "session start shows the blocked state" "hook $P claude session-start.sh '{}' | grep >/dev/null '(state: blocked)'"
edit "$P/build-notes/task.md" "<Known bugs, unverified parts, assumptions that could be wrong.>" "Waiting on the owner for the API key."
ok "before stop: blocked with a reason lets it stop" "hook $P claude before-stop.sh '{}'"
git -C "$P" checkout -q build-notes/task.md; rm "$P/wip.md"

echo "hbh contract v2:"
ok "the gate runs check.sh --json; before-stop is left to hbh's gate" "jtrue $P/.hbh/workspace.json \"d['schema'] == 2 and d['gate']['checks'][0]['run'] == 'scripts/check.sh --json' and 'before_stop' not in d['hooks'] and d['blocked']['file'] == 'build-notes/task.md'\""
ok "the contract tells the hooks the harness pins the Rules" "jtrue $P/.hbh/workspace.json \"d['hook_env']['RULES_PINNED'] == '1'\""
no "session start leaves the Rules out when the harness pins them" "(cd $P && printf '{}' | RULES_PINNED=1 AGENT_HARNESS=hbh scripts/hooks/session-start.sh) | grep >/dev/null 'Rules (AGENTS.md)'"
ok "hbh without the flag still gets the Rules (no harness names in the hooks)" "hook $P hbh session-start.sh '{}' | grep >/dev/null 'Rules (AGENTS.md)'"
ok "hbh: session start still shows the task state" "hook $P hbh session-start.sh '{}' | grep >/dev/null '(state: active)'"
ok "exec-plan skill installed" "[[ -f $P/.agents/skills/exec-plan/SKILL.md ]] && grep -q '^name: exec-plan' $P/.agents/skills/exec-plan/SKILL.md"

echo "project docs:"
mkdir -p "$P/docs"; printf '# Auth\n' > "$P/docs/auth.md"
no "a doc without frontmatter fails the gate" "(cd $P && scripts/check.sh)"
printf -- '---\ndescription: Auth rules\nread_when: changing auth\ngoverns: [src/**]\nreviewed: 2000-01-01\n---\n# Auth\nSee [the old notes](nope.md).\n' > "$P/docs/auth.md"
no "a broken link fails" "(cd $P && scripts/check-docs.sh --write >/dev/null; scripts/check-docs.sh)"
edit "$P/docs/auth.md" "See [the old notes](nope.md)." "See the code."
edit "$P/docs/auth.md" "description: Auth rules" "description: Session and auth rules"
no "a stale index fails" "(cd $P && scripts/check-docs.sh)"
ok "--write generates the index from the frontmatter" "(cd $P && scripts/check-docs.sh --write) && grep >/dev/null '| \[auth.md\](auth.md) | Session and auth rules | changing auth |' $P/docs/index.md"
mkdir -p "$P/src"; echo "x = 1" > "$P/src/a.txt"
ok "a commit with docs passes the pre-commit gate" "git -C $P add -A && git -C $P commit -qm 'docs and code'"
ok "governed code changed after review: a warning, not a failure" "(cd $P && scripts/check.sh) | grep >/dev/null 'WARN docs/auth.md: code it governs changed'"
git -C "$P" rm -q -r docs src; git -C "$P" commit -qm "drop docs" >/dev/null

echo "the .harness folder:"
ok "init made .harness with its README" "[[ -f $P/.harness/README.md && \$(cat $P/.harness/.gitignore) == '*' ]]"
echo "learned" > "$P/.harness/memory.md"
ok ".harness ignores itself: nothing shows in git status" "[[ -z \$(git -C $P status --porcelain) ]]"
ok "the gate still passes with .harness content" "(cd $P && scripts/check.sh)"
no "hook: an agent's write into .harness blocked" "hook $P claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$P/.harness/memory.md\",\"content\":\"x\"}}'"
no "hook: Codex apply_patch into .harness blocked" "hook $P codex before-tool.sh '{\"tool_name\":\"apply_patch\",\"tool_input\":{\"input\":\"*** Begin Patch\n*** Add File: .harness/skills/x/SKILL.md\n*** End Patch\"}}'"
ok "hook: the harness's improver may write there" "(cd $P && printf '%s' '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$P/.harness/memory.md\",\"content\":\"x\"}}' | HARNESS_IMPROVER=1 AGENT_HARNESS=claude CLAUDE_PROJECT_DIR=$P scripts/hooks/before-tool.sh)"
ok "hook: a write beside .harness still allowed" "hook $P claude before-tool.sh '{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$P/harness-notes.md\",\"content\":\"x\"}}'"
ok "session start names .harness once a harness wrote to it" "hook $P claude session-start.sh '{}' | grep >/dev/null '.harness/README.md'"
no "session start says nothing about an empty .harness" "hook $A claude session-start.sh '{}' | grep >/dev/null '.harness/README.md'"
ok "the contract names the folder as the harness's" "jtrue $P/.hbh/workspace.json \"d['harness_owned'] == ['.harness/**'] and not any(p.startswith('.harness') for p in d['locked_paths'])\""
ok "init again keeps what the harness wrote" "$W init project $P >/dev/null && [[ \$(cat $P/.harness/memory.md) == learned ]]"
ok "starter AGENTS.md links the folder and stays within 50 lines" "grep -q '.harness/README.md' $TPL/starter/AGENTS.md && (( \$(wc -l < $TPL/starter/AGENTS.md) <= 50 ))"

echo "optional workflows:"
names="decision-review knowledge-capture project-planning source-brief weekly-review"
ok "list exposes the five choices" "$W workflows list > $TMP/list && [[ \$(awk '{print \$1}' $TMP/list | sort | paste -sd ' ' -) == '$names' ]]"
F="$TMP/workflow project"
"$W" init project "$F" >/dev/null
no "unknown name rejects the whole request" "$W workflows add \"$F\" source-brief typo"
no "a path is not a workflow name" "$W workflows add \"$F\" ../README"
no "a workspace is required" "$W workflows add $TMP source-brief"
ok "rejected names wrote nothing" "[[ ! -e \"$F/docs\" && ! -e $TMP/docs ]]"
mkdir "$F/docs"
echo "Handwritten" > "$F/docs/index.md"
no "refuse to replace an unmanaged index" "$W workflows add \"$F\" all"
ok "failed preflight left docs alone" "[[ ! -e \"$F/docs/source-brief.md\" ]] && grep -qx Handwritten \"$F/docs/index.md\""
mv "$F/docs/index.md" "$TMP/handwritten.md"
ln -s "$TMP/handwritten.md" "$F/docs/weekly-review.md"
no "refuse a symlink destination" "$W workflows add \"$F\" weekly-review"
rm "$F/docs/weekly-review.md"
ok "add a selection to a path with spaces" "$W workflows add \"$F\" source-brief decision-review && (cd \"$F\" && scripts/check.sh full)"
ok "only selected workflows appear" "(cd \"$F/docs\" && [[ -f source-brief.md && -f decision-review.md && ! -e weekly-review.md ]] && grep -q source-brief.md index.md)"
echo "Owner's example" >> "$F/docs/source-brief.md"
cp "$F/docs/source-brief.md" "$TMP/custom.md"
ok "adding twice keeps edits" "$W workflows add \"$F\" source-brief && cmp \"$F/docs/source-brief.md\" $TMP/custom.md"
ok "upgrade preserves the edited workflow" "$W upgrade \"$F\" --yes && cmp \"$F/docs/source-brief.md\" $TMP/custom.md && [[ ! -e \"$F/docs/weekly-review.md\" ]]"
mv "$F/docs/decision-review.md" "$TMP/removed.md"
ok "removing a workflow only needs an index rebuild" "(cd \"$F\" && scripts/check-docs.sh --write && scripts/check.sh full && ! grep -q decision-review docs/index.md)"
ok "single workflow installs without a companion" "$W workflows add \"$F\" weekly-review && cmp $TPL/workflows/weekly-review.md \"$F/docs/weekly-review.md\""
mkdir "$A/docs"
printf -- '---\ndescription: Local notes\nread_when: reading local notes\n---\n' > "$A/docs/local.md"
(cd "$A" && scripts/check-docs.sh --write >/dev/null)
ok "add all alongside existing assistant docs" "$W workflows add $A all && (cd $A && grep -q local.md docs/index.md && scripts/check.sh full)"
for name in $names; do
  ok "$name is copied and indexed" "cmp $TPL/workflows/$name.md $A/docs/$name.md && grep -qF '($name.md)' $A/docs/index.md"
done
echo "versions and upgrades:"
ok "up to date" "$W status $P | grep >/dev/null 'up to date'"
echo 2.9.0 > "$P/scripts/TEMPLATE_VERSION"; echo "# old" >> "$P/scripts/check-lines.sh"
ok "older version: upgrade notice" "$W status $P --brief | grep >/dev/null 'upgrade available: 2.9.0'"
ok "older version: what changed, from the change log" "$W status $P | grep >/dev/null 'What to do'"
ok "older version: lists files to replace" "$W status $P | grep >/dev/null 'changed  scripts/check-lines.sh'"
ok "upgrade without --yes changes nothing" "$W upgrade $P >/dev/null && grep -q 2.9.0 $P/scripts/TEMPLATE_VERSION"
ok "upgrade --yes applies and keeps the edited copy" "$W upgrade $P --yes >/dev/null && grep -q \$($W version) $P/scripts/TEMPLATE_VERSION && [[ -f $P/scripts/check-lines.sh.before-\$($W version) ]]"
U="$TMP/up"; "$W" init project "$U" >/dev/null; mv "$U/.harness" "$TMP/gone"; echo 3.3.0 > "$U/scripts/TEMPLATE_VERSION"
ok "upgrade adds .harness when it is missing" "$W upgrade $U --yes >/dev/null && [[ -f $U/.harness/README.md && -f $U/.harness/.gitignore ]]"
echo "kept" > "$U/.harness/memory.md"; echo 3.3.0 > "$U/scripts/TEMPLATE_VERSION"
ok "upgrade never touches an existing .harness" "$W upgrade $U --yes >/dev/null && [[ \$(cat $U/.harness/memory.md) == kept ]]"
Q="$TMP/qsh"; "$W" init project "$Q" >/dev/null; mv "$Q/.hbh" "$Q/.qsh"; echo kept > "$Q/.qsh/notes.txt"
printf '/*/\n!/.qsh/\n' > "$Q/.gitignore"; echo 3.4.3 > "$Q/scripts/TEMPLATE_VERSION"
ok "upgrade moves .qsh/ to .hbh/ and keeps its contents" "$W upgrade $Q --yes >/dev/null && [[ ! -e $Q/.qsh && \$(cat $Q/.hbh/notes.txt) == kept ]] && jtrue $Q/.hbh/workspace.json \"d['hook_env']['AGENT_HARNESS'] == 'hbh'\""
ok "upgrade swaps the .gitignore exception" "grep -qxF '!/.hbh/' $Q/.gitignore && ! grep -qF .qsh $Q/.gitignore"
O="$TMP/old"; mkdir -p "$O/workspace" "$O/20_intent"; echo x > "$O/workspace/AGENTS.md"; git -C "$O" init -q
ok "old layout: told to move" "$W status $O --brief | grep >/dev/null 'old layout'"
no "old layout: init refuses" "$W init assistant $O"

echo "selftest: $pass passed, $fail failed"
(( fail == 0 ))
