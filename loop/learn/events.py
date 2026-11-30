import datetime
import glob
import json
import os
import re

REDACTIONS = [
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----|$)", "<KEY>"),
    (r"https://discord(app)?\.com/api/webhooks/\S+", "<WEBHOOK>"),
    (r"(?i)\b(host|user(?:name)?|dsn|endpoint)\s*[:=]\s*\S+", r"\1: <HIDDEN>"),
    (r"\b[\w-]+(?:\.[\w-]+)*\.(?:amazonaws|tidbcloud|mongodb)\.[\w.]+", "<HOST>"),
    (r"(?i)\b(glpat|ghp|gho|ghs|github_pat|xox[abprs]|sk|pk|rk|AKIA|ASIA|npm|hf|AIza)[-_A-Za-z0-9]{12,}", "<TOKEN>"),
    (r"eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}(\.[A-Za-z0-9_-]+)?", "<JWT>"),
    (r"(?i)(bearer|basic)\s+[A-Za-z0-9._~+/=-]{12,}", r"\1 <TOKEN>"),
    (r"([a-z][a-z0-9+.-]*://)[^/\s:@]+:[^/\s@]+@", r"\1<CRED>@"),
    (r"(?i)(pass(?:word|wd)?|รหัสผ่าน|รหัส|secret|token|api[_-]?key|otp)([\"']?\s*[:=]\s*|\s+(?:คือ|is)\s+)[\"']?[^\s\"',;]{3,}", r"\1\2<SECRET>"),
    (r"[\w.+-]+@[\w-]+\.[\w.]+", "<EMAIL>"),
    (r"\b(?:\d{1,3}\.){3}\d{1,3}\b", "<IP>"),
    (r"\b[A-Fa-f0-9]{32,}\b", "<HEX>"),
    (r"(?<![A-Za-z0-9/_.-])(?=[A-Za-z0-9_-]*\d)(?=[A-Za-z0-9_-]*[A-Z])(?=[A-Za-z0-9_-]*[a-z])[A-Za-z0-9_-]{14,}", "<BLOB>"),
    (r"\b0[689]\d[- ]?\d{3}[- ]?\d{4}\b", "<PHONE>"),
]


def redact(text):
    for pattern, replacement in REDACTIONS:
        text = re.sub(pattern, replacement, text)
    return text


def text_of(content):
    if isinstance(content, str):
        return content
    return " ".join(part.get("text", "") for part in content if isinstance(part, dict) and part.get("type") == "text")


def rejected_calls(content):
    if not isinstance(content, list):
        return []
    results = [part for part in content if isinstance(part, dict) and part.get("type") == "tool_result" and part.get("is_error")]
    return [part["tool_use_id"] for part in results if "doesn't want to proceed" in json.dumps(part.get("content"))]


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
        if row.get("isSidechain") or row.get("isMeta") or row.get("type") not in ("user", "assistant"):
            continue
        content = row.get("message", {}).get("content", "")
        text = text_of(content).strip()
        if row["type"] == "assistant":
            before = text or before
            for part in content if isinstance(content, list) else []:
                if part.get("type") == "tool_use":
                    calls[part["id"]] = part["name"] + " " + json.dumps(part.get("input"), ensure_ascii=False)[:300]
            continue
        base = {"file": path, "line": number, "at": row.get("timestamp") or "", "skill": skill, "asked": redact(asked[-600:]), "before": redact(before[-1500:])}
        events += [dict(base, kind="reject", owner=redact(calls.get(call, "")[:300])) for call in rejected_calls(content)]
        if (row.get("origin") or {}).get("kind") != "human" or not text or "Request interrupted by user" in text:
            continue
        skill = skill or skill_of(text)
        if not first and not is_command(text):
            events.append(dict(base, kind="say", owner=redact(text[:1500])))
        first, asked = False, text
    return events


def pushback_events(loop_dir):
    events = []
    for folder in ("designs", "archive"):
        for root, _, names in os.walk(os.path.join(loop_dir, folder), followlinks=True):
            path = os.path.join(root, "feedback.md")
            if "feedback.md" not in names:
                continue
            for number, line in enumerate(open(path, errors="replace"), 1):
                stamp = re.match(r"## (\d{4}-\d\d-\d\d) (\d\d:\d\d)", line)
                if stamp:
                    events.append({"file": path, "line": number, "at": "%sT%s:00" % stamp.groups(), "skill": "design", "kind": "say",
                                   "asked": "", "before": "The Designer proposed a design.", "owner": ""})
                elif events and events[-1]["file"] == path:
                    events[-1]["owner"] = redact((events[-1]["owner"] + " " + line.strip())[:1500])
    return events


def collect(projects, loop_dir, since, until="9999"):
    oldest = datetime.datetime.fromisoformat(since).replace(tzinfo=datetime.timezone.utc).timestamp()
    paths = [path for path in glob.glob(projects + "/*/*.jsonl") if os.path.getmtime(path) >= oldest]
    events = [event for path in paths for event in transcript_events(path)] + pushback_events(loop_dir)
    events = [event for event in events if since <= event["at"] < until and event["owner"].strip()]
    events.sort(key=lambda event: (event["at"], event["file"], event["line"]))
    for number, event in enumerate(events):
        event["id"] = "E%04d" % number
    return events
