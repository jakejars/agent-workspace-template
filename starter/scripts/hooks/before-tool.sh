#!/usr/bin/env bash
# Part of the Agent Workspace Template (version in scripts/TEMPLATE_VERSION). Upgrades replace it.
# before-tool.sh: stops actions that break a workspace rule, before they run, and says why.
# Shell: skipping the git hooks, force-push, hard reset, recursive delete outside the project.
# Writes: editing a committed memory log entry (a run in progress may still edit its own uncommitted run.md), editing a template-owned file,
# writing into .harness/ (a learning harness's own improver sets HARNESS_IMPROVER=1),
# changing an existing limits file (scripts/local/limits.env, scripts/ceilings.json: the owner's call), writing a private term.
# Private terms are checked in what gets written, not in shell commands, so an agent can still search for one.
. "$(dirname "$0")/lib.sh"
if [[ "$KIND" == shell ]]; then
  MSG="$(python3 -I - "$CMD" "$ROOT" <<'PY'
import os, re, sys

cmd, root = sys.argv[1], sys.argv[2]
real_root = os.path.realpath(root)
home = os.path.realpath(os.path.expanduser("~"))

# Strip heredoc bodies while preserving surrounding commands and respecting quotes.
def strip_heredocs(src: str) -> str:
    lines = src.splitlines(keepends=True)
    out = []
    i = 0
    while i < len(lines):
        line = lines[i]
        out.append(line)
        delims = []
        j = 0
        n = len(line)
        in_sq = False
        in_dq = False
        esc = False
        while j < n:
            ch = line[j]
            if esc:
                esc = False
                j += 1
                continue
            if in_sq:
                if ch == "'":
                    in_sq = False
                j += 1
                continue
            if in_dq:
                if ch == "\\":
                    esc = True
                elif ch == '"':
                    in_dq = False
                j += 1
                continue
            if ch == "\\":
                esc = True
                j += 1
                continue
            if ch == "'":
                in_sq = True
                j += 1
                continue
            if ch == '"':
                in_dq = True
                j += 1
                continue
            if ch == "#":
                break
            if ch == "<" and j + 1 < n and line[j + 1] == "<":
                if j + 2 < n and line[j + 2] == "<":
                    j += 3
                    continue
                strip_tabs = False
                k = j + 2
                if k < n and line[k] == "-":
                    strip_tabs = True
                    k += 1
                while k < n and line[k] in " \t":
                    k += 1
                if k < n and line[k] not in "\r\n;&|()<>":
                    if line[k] in ("'", '"'):
                        q = line[k]
                        k += 1
                        start = k
                        while k < n and line[k] != q:
                            k += 1
                        d = line[start:k]
                        if k < n:
                            k += 1
                    else:
                        if line[k] == "\\":
                            k += 1
                        start = k
                        while k < n and line[k] not in " \t\r\n;&|()<>":
                            k += 1
                        d = line[start:k].replace("\\", "")
                    if d:
                        delims.append((d, strip_tabs))
                    j = k
                    continue
            j += 1
        i += 1
        for d, strip_tabs in delims:
            while i < len(lines):
                body_line = lines[i].rstrip("\r\n")
                cmp_line = body_line.lstrip("\t") if strip_tabs else body_line
                i += 1
                if cmp_line == d:
                    break
    return "".join(out)

# Split shell text into simple command segments [(tokens, ...)], where each token is (text, was_quoted).
def split_segments(src: str):
    segments = []
    cur_tokens = []
    cur = []
    was_quoted = False
    has_token = False
    in_sq = False
    in_dq = False
    esc = False
    i = 0
    n = len(src)

    def flush_tok():
        nonlocal cur, was_quoted, has_token
        if has_token or cur:
            cur_tokens.append(("".join(cur), was_quoted))
        cur = []
        was_quoted = False
        has_token = False

    def flush_seg():
        nonlocal cur_tokens
        flush_tok()
        if cur_tokens:
            segments.append(cur_tokens)
        cur_tokens = []

    while i < n:
        ch = src[i]
        if esc:
            cur.append(ch)
            has_token = True
            esc = False
            i += 1
            continue
        if in_sq:
            if ch == "'":
                in_sq = False
            else:
                cur.append(ch)
            i += 1
            continue
        if in_dq:
            if ch == "\\" and i + 1 < n and src[i + 1] in ('"', "\\", "$", "`", "\n"):
                if src[i + 1] != "\n":
                    cur.append(src[i + 1])
                i += 2
                continue
            if ch == '"':
                in_dq = False
                i += 1
                continue
            if ch == "$" and i + 1 < n and src[i + 1] == "(":
                flush_seg()
                i += 2
                continue
            cur.append(ch)
            i += 1
            continue
        if ch == "\\":
            esc = True
            has_token = True
            i += 1
            continue
        if ch == "'":
            in_sq = True
            was_quoted = True
            has_token = True
            i += 1
            continue
        if ch == '"':
            in_dq = True
            was_quoted = True
            has_token = True
            i += 1
            continue
        if ch == "#":
            if not has_token and not cur:
                while i < n and src[i] != "\n":
                    i += 1
                continue
        if ch in " \t\r":
            flush_tok()
            i += 1
            continue
        if ch == "\n":
            flush_seg()
            i += 1
            continue
        if ch in ";|&(){}":
            if ch == "$" and i + 1 < n and src[i + 1] == "(":
                flush_seg()
                i += 2
                continue
            if ch == "&" and i > 0 and src[i - 1] in (">", "<"):
                cur.append(ch)
                has_token = True
                i += 1
                continue
            flush_seg()
            if ch in ("|", "&") and i + 1 < n and src[i + 1] == ch:
                i += 2
            else:
                i += 1
            continue
        if ch == "$" and i + 1 < n and src[i + 1] == "(":
            flush_seg()
            i += 2
            continue
        cur.append(ch)
        has_token = True
        i += 1
    flush_seg()
    return segments

def load_approved_deletes():
    approved = set()
    env_val = os.environ.get("OWNER_APPROVED_DELETE_PATHS", "")
    candidates = [p for p in env_val.split(":") if p.strip()]
    f = os.path.join(root, "scripts/local/approved-deletes")
    if os.path.isfile(f):
        try:
            with open(f, "r", encoding="utf-8") as fh:
                for ln in fh:
                    s = ln.strip()
                    if s and not s.startswith("#"):
                        candidates.append(s)
        except OSError:
            pass
    for raw in candidates:
        if any(c in raw for c in "*?[]"):
            continue
        exp = os.path.expanduser(raw)
        if not os.path.isabs(exp):
            exp = os.path.join(root, exp)
        norm = os.path.normpath(exp)
        real = os.path.realpath(exp)
        if norm in ("/", home) or real in ("/", home):
            continue
        approved.add(norm)
        approved.add(real)
    return approved

APPROVED = load_approved_deletes()
WRAPPERS = {"command", "env", "sudo", "nice", "ionice", "nohup", "time", "exec"}
SHELLS = {"sh", "bash", "zsh", "dash", "ksh"}

def is_env_assign(tok: str) -> bool:
    return bool(re.match(r"^[A-Za-z_][A-Za-z0-9_]*=.*", tok))

def expand_target(raw: str) -> tuple[str, str]:
    p = raw
    if p == "~":
        p = home
    elif p.startswith("~/"):
        p = os.path.join(home, p[2:])
    elif p.startswith("${HOME}"):
        p = home + p[7:]
    elif p.startswith("$HOME"):
        if len(p) == 5 or p[5] == "/":
            p = home + p[5:]
    joined = os.path.join(root, p) if not os.path.isabs(p) else p
    return os.path.normpath(joined), os.path.realpath(joined)

def inside_root(real_p: str) -> bool:
    return real_p == real_root or real_p.startswith(real_root + os.sep)

def strip_wrappers(tokens):
    idx = 0
    while idx < len(tokens):
        t, q = tokens[idx]
        if not q and is_env_assign(t):
            idx += 1
            continue
        base = os.path.basename(t)
        if base in WRAPPERS:
            idx += 1
            # skip wrapper options like nice -n 19 / ionice -c3 / env -i
            while idx < len(tokens) and not tokens[idx][1] and tokens[idx][0].startswith("-"):
                opt = tokens[idx][0]
                idx += 1
                if base == "nice" and opt == "-n" and idx < len(tokens):
                    idx += 1
                elif base == "sudo" and opt in ("-u", "-g", "-C", "-p") and idx < len(tokens):
                    idx += 1
            continue
        break
    return tokens[idx:]

def check_git(args):
    # Skip leading git global options to locate subcommand
    i = 0
    sub = None
    sub_idx = None
    while i < len(args):
        t, q = args[i]
        if not q and t in ("-C", "-c", "--git-dir", "--work-tree", "--namespace"):
            i += 2
            continue
        if not q and t.startswith("-"):
            i += 1
            continue
        sub = t
        sub_idx = i
        break
    if not sub:
        return None
    rest = args[sub_idx + 1:]
    if sub == "commit":
        for t, q in rest:
            if q:
                continue
            if t == "--":
                break
            if t == "--no-verify" or (t.startswith("-") and not t.startswith("--") and "n" in t[1:]):
                return "Blocked: skipping the git hooks skips the gate. Fix what scripts/check.sh reports instead."
    elif sub == "push":
        for t, q in rest:
            if q:
                continue
            if t == "--force" or (t.startswith("-") and not t.startswith("--") and "f" in t[1:]) or (t.startswith("+") and len(t) > 1):
                return "Blocked: force-push rewrites shared history. Use --force-with-lease, and only with the owner's yes."
    elif sub == "reset":
        for t, q in rest:
            if q:
                continue
            if t == "--hard":
                return "Blocked: git reset --hard throws away work. Use git stash, or ask the owner first."
    else:
        for t, q in rest:
            if not q and t == "--no-verify":
                return "Blocked: skipping the git hooks skips the gate. Fix what scripts/check.sh reports instead."
    return None

def check_rm(args):
    recursive = False
    targets = []
    after_dd = False
    for t, q in args:
        if not after_dd and not q and t == "--":
            after_dd = True
            continue
        if not after_dd and not q and t.startswith("-") and t != "-":
            if t == "--recursive" or (not t.startswith("--") and ("r" in t[1:] or "R" in t[1:])):
                recursive = True
            continue
        targets.append(t)
    if not recursive:
        return None
    for raw in targets:
        if not raw:
            continue
        norm_p, real_p = expand_target(raw)
        if inside_root(real_p):
            continue
        if norm_p in APPROVED or real_p in APPROVED:
            continue
        return f"Blocked: recursive delete outside this project ({raw}). Ask the owner first."
    return None

def inspect(text: str, depth: int = 0):
    if depth > 4:
        return None
    cleaned = strip_heredocs(text)
    for seg in split_segments(cleaned):
        core = strip_wrappers(seg)
        if not core:
            continue
        cmd_tok, cmd_q = core[0]
        if cmd_q:
            continue
        base = os.path.basename(cmd_tok)
        args = core[1:]
        if base == "ssh":
            # Remote shell segments run on another host, never locally.
            continue
        if base in SHELLS:
            # Inspect inline -c / -lc scripts while ignoring -c if absent
            j = 0
            while j < len(args):
                at, aq = args[j]
                if not aq and at.startswith("-") and not at.startswith("--") and "c" in at[1:]:
                    if j + 1 < len(args):
                        msg = inspect(args[j + 1][0], depth + 1)
                        if msg:
                            return msg
                    break
                j += 1
            continue
        if base == "git":
            msg = check_git(args)
            if msg:
                return msg
            continue
        if base == "rm":
            msg = check_rm(args)
            if msg:
                return msg
            continue
    return None

err = inspect(cmd)
if err:
    print(err)
PY
)"
  [[ -z "$MSG" ]] || block "$MSG"
elif [[ "$KIND" == write ]]; then
  while IFS= read -r f; do
    r="$(rel "$f")"; [[ -n "$r" ]] || continue
    [[ "$r" == memory/log/* ]] && git ls-files --error-unmatch -- "$r" >/dev/null 2>&1 &&
      block "Blocked: memory/log/ is append-only once committed. Add a new entry instead of changing $r."
    [[ "${TEMPLATE_DEV:-}" == 1 ]] || ! template_owned "$r" ||
      block "Blocked: $r belongs to the template and upgrades replace it. Put project checks in scripts/local/checks.sh."
    [[ "${HARNESS_IMPROVER:-}" == 1 ]] || ! harness_owned "$r" ||
      block "Blocked: .harness/ holds what a harness learned and tested, and only its improver writes it. Say what is wrong in your reply."
    owner_approved_deletes "$r" &&
      block "Blocked: $r lists owner-approved external delete paths, so only the owner writes it."
    owner_limit "$r" && [[ -e "$r" ]] &&
      block "Blocked: $r sets the limits the gate enforces, so the owner changes it. Propose the change and the reason in your reply."
  done <<<"$FILES"
fi
if [[ "$KIND" == write ]]; then
  hits="$(private_terms "$TEXTS")"
  [[ -z "$hits" ]] || block "Blocked: this contains a private term (.scrub-patterns line $(echo $hits)). Leave it out."
fi
exit 0
