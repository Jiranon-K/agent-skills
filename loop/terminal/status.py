import json
import os
import subprocess
import sys
import time

STATES = {"busy": "working", "shell": "working", "idle": "done", "waiting": "waiting"}
CONFIG = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")
START_GRACE = float(os.environ.get("LOOP_START_GRACE", "30"))


def now():
    return int(time.time() * 1000)


def claude_sessions():
    answer = subprocess.run(["claude", "agents", "--json"], capture_output=True, text=True, timeout=30)
    if answer.returncode != 0:
        raise RuntimeError("claude agents failed")
    return [row for row in json.loads(answer.stdout) if row.get("pid") and row.get("kind") == "interactive"]


def told_change(pid):
    try:
        return int(json.load(open("%s/sessions/%d.json" % (CONFIG, pid)))["statusUpdatedAt"])
    except (OSError, ValueError, KeyError, TypeError):
        return None


def seen_change(tabs, pid, state):
    path = "%s/.seen-%d" % (tabs, pid)
    try:
        known_state, since = open(path).read().split()
        if known_state == state:
            return int(since)
    except (OSError, ValueError):
        pass
    since = now()
    os.makedirs(tabs, exist_ok=True)
    with open(path, "w") as out:
        out.write("%s %d" % (state, since))
    return since


def launched_at(pid):
    age = subprocess.run(["ps", "-o", "etime=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()
    seconds = 0
    days, _, clock = age.rpartition("-")
    for part in clock.split(":"):
        seconds = seconds * 60 + int(part or 0)
    return now() - (seconds + int(days or 0) * 86400) * 1000


def own_tabs():
    rows = []
    for line in sys.stdin:
        pid, folder, name, note = line.rstrip("\n").split("\t")
        rows.append({"pid": int(pid), "folder": folder, "name": name, "note": note})
    return rows


def orca_records(records):
    if not os.path.exists(records):
        return set()
    return {tuple(line.rstrip("\n").split("\t")) for line in open(records) if line.count("\t") == 2}


def orca_tabs(records, sessions, taken):
    rows = []
    for folder, _, name in orca_records(records):
        for session in sessions:
            same_folder = os.path.realpath(session.get("cwd", "")) == os.path.realpath(folder)
            if session.get("name") == name and same_folder and session["pid"] not in taken:
                rows.append({"pid": session["pid"], "folder": folder, "name": name, "note": ""})
    return rows


def with_state(row, sessions, tabs):
    session = next((s for s in sessions if s["pid"] == row["pid"]), None)
    if session is None:
        launched = launched_at(row["pid"])
        row["state"] = "waiting" if now() - launched >= START_GRACE * 1000 else "working"
        row["updated"] = launched
        return row
    row["state"] = STATES.get(session.get("status"), session.get("status") or "unknown")
    row["updated"] = told_change(row["pid"]) or seen_change(tabs, row["pid"], row["state"])
    return row


def main():
    records, tabs, command, *arguments = sys.argv[1:]
    rows = own_tabs()
    try:
        sessions = claude_sessions()
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
        if command not in ("alive", "alive-named"):
            return 1
        if any(folder == arguments[-1] for folder, _, _ in orca_records(records)):
            print(now())
            return 0
        sessions = []
    rows += orca_tabs(records, sessions, {row["pid"] for row in rows})
    if command == "alive":
        rows = [row for row in rows if row["folder"] == arguments[0]]
    if command == "alive-named":
        rows = [row for row in rows if row["name"] == arguments[0] and row["folder"] == arguments[1]]
    if command == "agent":
        rows = [row for row in rows if row["name"] == arguments[0]]
    rows = [with_state(row, sessions, tabs) for row in rows]
    newest = max(rows, key=lambda row: row["updated"], default=None)
    if command == "sessions":
        agents = [{"kind": "terminal", "agent": "claude", "title": row["name"] + (" · " + row["note"] if row["note"] else ""),
                   "state": row["state"], "updatedAt": row["updated"]} for row in rows]
        print(json.dumps({"ok": True, "result": {"agents": agents}}))
        return 0
    if command == "agent":
        print("none" if newest is None else "%s %d" % (newest["state"], (now() - newest["updated"]) / 60000))
        return 0
    if newest is None:
        return 1
    print(newest["updated"])
    return 0


sys.exit(main())
