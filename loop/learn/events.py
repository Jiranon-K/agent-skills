import datetime
import glob
import json
import os
import re

from redaction import redact

def text_of(content):
    if isinstance(content, str):
        return content
    if not isinstance(content, list):
        return ""
    return " ".join(str(part.get("text", "")) for part in content if isinstance(part, dict) and part.get("type") == "text")


def rejected_calls(content):
    if not isinstance(content, list):
        return []
    results = [part for part in content if isinstance(part, dict) and part.get("type") == "tool_result" and part.get("is_error")]
    return [part.get("tool_use_id") for part in results if "doesn't want to proceed" in json.dumps(part.get("content"))]


def is_command(text):
    return text.startswith("<") or re.match(r"/[a-z]", text) is not None


def skill_of(text):
    found = re.search(r"(?:<command-name>/?|^/)jk-loop:([a-z0-9-]+)", text.strip())
    return found.group(1) if found else None


def transcript_events(path):
    events, asked, before, skill, first, calls = [], "", "", None, True, {}
    for number, line in enumerate(open(path, errors="replace"), 1):
        try:
            row = json.loads(line)
        except ValueError:
            continue
        if not isinstance(row, dict) or not isinstance(row.get("message"), dict):
            continue
        if row.get("isSidechain") or row.get("isMeta") or row.get("type") not in ("user", "assistant"):
            continue
        content = row["message"].get("content", "")
        text = text_of(content).strip()
        if row["type"] == "assistant":
            before = text or before
            for part in content if isinstance(content, list) else []:
                if isinstance(part, dict) and part.get("type") == "tool_use":
                    calls[part.get("id")] = part.get("name", "") + " " + json.dumps(part.get("input"), ensure_ascii=False)
            continue
        base = {"file": path, "line": number, "at": row.get("timestamp") or "", "skill": skill, "asked": redact(asked)[-600:], "before": redact(before)[-1500:]}
        events += [dict(base, kind="reject", owner=redact(calls.get(call, ""))[:300]) for call in rejected_calls(content)]
        if (row.get("origin") or {}).get("kind") != "human" or not text or "Request interrupted by user" in text:
            continue
        skill = skill or skill_of(text)
        if not first and not is_command(text):
            events.append(dict(base, kind="say", owner=redact(text)[:1500]))
        first, asked = False, text
    return events


def utc(local):
    return datetime.datetime.fromisoformat(local).astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")


def once(events):
    seen = {}
    for event in events:
        seen.setdefault((event["at"], event["kind"], event["owner"]), event)
    return list(seen.values())


def pushback_events(loop_dir):
    events = []
    for folder in ("designs", "archive"):
        for root, _, names in os.walk(os.path.join(loop_dir, folder), followlinks=True):
            path = os.path.join(root, "feedback.md")
            if "feedback.md" not in names:
                continue
            from_agent = False
            for number, line in enumerate(open(path, errors="replace"), 1):
                stamp = re.match(r"## (\d{4}-\d\d-\d\d) (\d\d:\d\d)", line)
                if stamp:
                    from_agent = line.rstrip().endswith(" design-check")
                if from_agent:
                    continue
                if stamp:
                    events.append({"file": path, "line": number, "at": utc("%sT%s:00" % stamp.groups()), "skill": "design", "kind": "say",
                                   "asked": "", "before": "The Designer proposed a design.", "owner": ""})
                elif events and events[-1]["file"] == path:
                    events[-1]["owner"] = redact(events[-1]["owner"] + " " + line.strip())[:1500]
    return events


def collect(projects, loop_dir, since, until="9999"):
    oldest = datetime.datetime.fromisoformat(since).replace(tzinfo=datetime.timezone.utc).timestamp()
    paths = [path for path in glob.glob(projects + "/*/*.jsonl") if os.path.getmtime(path) >= oldest]
    events = [event for path in paths for event in transcript_events(path)] + pushback_events(loop_dir)
    events = [event for event in events if since <= event["at"] < until and event["owner"].strip()]
    events = once(sorted(events, key=lambda event: (event["at"], event["file"], event["line"])))
    for number, event in enumerate(events):
        event["id"] = "E%04d" % number
    return events
