#!/bin/bash
set -u
REAL="$1" KIND="$2"
shift 2
out=$("$REAL" "$@")
status=$?
printf '%s\n' "$out"
[ "$status" -eq 0 ] || exit "$status"
python3 -I -c '
import datetime, json, os, sys, uuid
kind, command, out = sys.argv[1:]
session = os.path.expanduser("~/.claude/projects/p/s")
path = os.path.expanduser("~/.claude/projects/p/%s.jsonl" % kind)
if kind not in ("owner", "worker"):
    os.makedirs(session + "/subagents", exist_ok=True)
    path = session + "/subagents/agent-" + uuid.uuid4().hex + ".jsonl"
    json.dump({"agentType": kind}, open(path[:-6] + ".meta.json", "w"))
os.makedirs(os.path.dirname(path), exist_ok=True)
stamp = datetime.datetime.now(datetime.timezone.utc).isoformat()
call = uuid.uuid4().hex
rows = [("assistant", {"type": "tool_use", "id": call, "name": "Bash", "input": {"command": command}}),
        ("user", {"type": "tool_result", "tool_use_id": call, "content": out})]
with open(path, "a") as text:
    for role, block in rows:
        text.write(json.dumps({"type": role, "timestamp": stamp, "message": {"content": [block]}}) + "\n")
' "$KIND" "${WITNESS_COMMAND:-~/loop/bin/loop-verdict $*}" "$out"
