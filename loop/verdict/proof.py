import glob
import json
import os
import re
import subprocess
import sys
import time

RECORD = re.compile(r"(PASS\+NOTES|PASS|FAIL) ([0-9a-f]{40})")
OWNER_DAYS = 14
COMMAND = r"(?:^|[;&|\n])\s*(?:\w+=\S*\s+)*\S*loop-verdict\s+%s[\"']?%s[\"']?\s+(?P<verdict>%s)\s"


def read_lines(path):
    try:
        with open(path, errors="ignore") as lines:
            return list(lines)
    except OSError:
        return []


def entries(path):
    for line in read_lines(path):
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        if not isinstance(entry, dict) or not isinstance(entry.get("message"), dict):
            continue
        content = entry["message"].get("content")
        if entry.get("type") in ("user", "assistant") and isinstance(content, list):
            yield entry.get("timestamp", ""), [block for block in content if isinstance(block, dict)]


def asked_for(block, runs):
    if block.get("type") != "tool_use" or block.get("name") != "Bash":
        return None
    found = runs.search(block.get("input", {}).get("command", ""))
    return found.group("verdict") if found else None


def records(path, runs):
    direct, through_repl, readers, results = {}, set(), set(), []
    for stamp, blocks in entries(path):
        for block in blocks:
            call = str(block.get("id", ""))
            if block.get("type") == "tool_use" and block.get("name") in ("Poll", "REPL"):
                readers.add(call)
            verdict = asked_for(block, runs)
            if verdict and call.startswith("repl_"):
                through_repl.add(verdict)
            elif verdict:
                direct[call] = verdict
            if block.get("type") == "tool_result":
                results.append((block.get("tool_use_id"), stamp, json.dumps(block.get("content"))))
    for call, stamp, text in results:
        for verdict, patch in RECORD.findall(text):
            if direct.get(call) == verdict or (call in readers and verdict in through_repl):
                yield stamp, verdict, patch


def agent_type(meta):
    try:
        with open(meta) as text:
            return json.load(text).get("agentType")
    except (OSError, ValueError):
        return None


def verifier_records(projects, task):
    runs = re.compile(COMMAND % ("", re.escape(task), r"PASS\+NOTES|PASS|FAIL"))
    for meta in glob.glob(projects + "/*/*/subagents/*.meta.json"):
        if agent_type(meta) == "loop-verifier":
            yield from records(meta[: -len(".meta.json")] + ".jsonl", runs)


def owner_records(projects, task, patch, worker_session):
    runs = re.compile(COMMAND % (r"owner\s+", re.escape(task), "PASS"))
    for path in glob.glob(projects + "/*/*.jsonl"):
        if os.path.basename(path) == worker_session + ".jsonl":
            continue
        if os.path.getmtime(path) < time.time() - OWNER_DAYS * 86400:
            continue
        with open(path, "rb") as text:
            if patch.encode() not in text.read():
                continue
        yield from records(path, runs)


def latest(found, patch):
    matching = sorted(record for record in found if record[2] == patch)
    return matching[-1] if matching else None


def git(home, *arguments):
    result = subprocess.run(["git", "-C", home, *arguments], capture_output=True, text=True, env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
    return result.stdout if result.returncode == 0 else ""


def cloud_record(home, task, patch):
    """The latest verdict a cloud session committed for this patch, or None."""
    git(home, "fetch", "-q", "origin", "+refs/heads/*:refs/remotes/origin/*")
    refs = [ref for ref in git(home, "for-each-ref", "--format=%(refname)", "refs/remotes/origin").split()
            if "/loop-claim/" not in ref and not ref.endswith("/HEAD")]
    if not refs:
        return None
    record = "docs/loop/cloud/%s/verify/%s.md" % (task, patch)
    first = {}
    for line in git(home, "log", "--reverse", "--date-order", "--format=%H %ct", *refs, "--", record).splitlines():
        commit, stamp = line.split()
        blob = git(home, "rev-parse", "-q", "--verify", "%s:%s" % (commit, record)).strip()
        if blob and blob not in first:
            first[blob] = (int(stamp), commit)
    if not first:
        return None
    blob, (_, commit) = max(first.items(), key=lambda item: item[1][0])
    session = git(home, "log", "-1", "--format=%(trailers:key=Claude-Session,valueonly)", commit).strip()
    found = RECORD.match(git(home, "cat-file", "blob", blob))
    if not session or not found or found.group(2) != patch:
        return None
    return found.group(1)


def proven(projects, task, verdict, patch, worker_session, home=None):
    judged = latest(verifier_records(projects, task), patch)
    if judged and judged[1] == verdict:
        return True
    if not judged and home and cloud_record(home, task, patch) == verdict:
        return True
    if verdict != "PASS":
        return False
    owned = latest(owner_records(projects, task, patch, worker_session), patch)
    return bool(owned) and (judged is None or owned[0] > judged[0])


def cloud_verdict(projects, task, patch, home):
    if latest(verifier_records(projects, task), patch):
        return None
    return cloud_record(home, task, patch)


def main(arguments):
    projects = os.path.expanduser("~/.claude/projects")
    home = os.environ.get("LOOP_HOME") or os.path.expanduser("~/Home")
    if arguments[1:2] == ["cloud"]:
        verdict = cloud_verdict(projects, arguments[0], arguments[2], home)
        if verdict:
            print(verdict)
        return 0 if verdict else 1
    return 0 if proven(projects, *arguments[:4], home=home) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
