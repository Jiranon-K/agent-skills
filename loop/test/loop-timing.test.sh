#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_TRANSCRIPTS="$TMP/projects"
TIMING="$REPO/loop/bin/loop-timing"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
code() { "$@" >/dev/null 2>&1; echo $?; }

FOLDER="$LOOP_TRANSCRIPTS/-Users-me-repo--claude-worktrees-EX-1"
SUBS="$FOLDER/session/subagents"
mkdir -p "$SUBS"

python3 -I - "$FOLDER" "$SUBS" <<'PY'
import json, sys
folder, subs = sys.argv[1], sys.argv[2]

def stamp(minute):
    return f"2026-12-01T10:{minute:02d}:00Z"

def heavy(tool_id, minute, output):
    return [
        {"timestamp": stamp(minute), "message": {"content": [{"type": "tool_use", "id": tool_id, "name": "Bash", "input": {"command": "loop-heavy yarn test"}}]}},
        {"timestamp": stamp(minute + 1), "message": {"content": [{"type": "tool_result", "tool_use_id": tool_id, "content": output}]}},
    ]

def write(path, rows):
    with open(path, "w") as handle:
        handle.write("\n".join(json.dumps(row) for row in rows) + "\n")

write(f"{folder}/session.jsonl", heavy("m1", 0, "ok"))
write(f"{subs}/agent-a.jsonl", [{"timestamp": stamp(0)}] + heavy("a1", 2, "loop-heavy: waiting for another Worker's heavy command") + [{"timestamp": stamp(10)}])
json.dump({"agentType": "developer"}, open(f"{subs}/agent-a.meta.json", "w"))
write(f"{subs}/agent-b.jsonl", [{"timestamp": stamp(10)}, {"timestamp": stamp(16)}])
json.dump({"agentType": "loop-verifier"}, open(f"{subs}/agent-b.meta.json", "w"))
write(f"{subs}/agent-c.jsonl", [{"timestamp": stamp(16)}, {"timestamp": stamp(19)}])
json.dump({"agentType": "claude"}, open(f"{subs}/agent-c.meta.json", "w"))
PY

OUT=$("$TIMING" EX-1)
has "implement minutes from the developer seat" "$OUT" "implement 10"
has "verdict minutes from the verifier seat" "$OUT" "verdict 6"
has "an unmapped seat is listed apart" "$OUT" "other    claude 3"
has "heavy calls of every seat" "$OUT" "2 calls, 1 waited for the lock"
has "heavy calls by seat" "$OUT" "developer 1"
eq "a task with transcripts exits 0" "$(code "$TIMING" EX-1)" "0"
eq "a task without transcripts exits 1" "$(code "$TIMING" EX-404)" "1"
eq "no task is a usage error" "$(code "$TIMING")" "2"

echo "loop-timing: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
