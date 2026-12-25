import glob
import json
import os
import re
from datetime import datetime, timezone

RISKS = ("high", "medium", "low")


def created_at(card):
    if card.get("createdAt"):
        return datetime.fromisoformat(card["createdAt"].replace("Z", "+00:00"))
    return datetime.fromtimestamp(int(card["id"][1:9], 36) / 1000, timezone.utc)


def read_cards(paths):
    cards = {}
    for path in paths:
        with open(path) as handle:
            answer = json.load(handle)
        if answer.get("truncated"):
            raise LookupError(f"all of {path}: it is cut off, so ask query_view for a shorter window")
        for group in answer["groups"]:
            cards.update((card["key"], card) for card in group["tasks"] if card.get("key"))
    return cards


def read_tickets(loop_dir):
    tickets = {}
    for path in glob.glob(os.path.join(loop_dir, "state", "tickets", "*")):
        with open(path) as handle:
            found = re.search(r"(?m)^mr=(\S+)", handle.read())
        if found:
            tickets.setdefault(found[1], []).append(os.path.basename(path))
    return tickets


def read_logged_risks(loop_dir):
    risks = {}
    for path in sorted(glob.glob(os.path.join(loop_dir, "logs", "????-??-??.md"))):
        with open(path, errors="ignore") as handle:
            risks.update(re.findall(r"(?m)^## \d\d:\d\d worker started (\S+) \([^)]*risk:(\w+)", handle.read()))
    return risks


def names(text, key):
    return re.search(rf"(?<![\w-]){re.escape(key)}(?!\d)", text, re.I)


def cards_of(mr, spaces, tickets):
    key = rf"((?:{'|'.join(sorted(spaces))})-\d+)"
    named = re.findall(rf"(?i)(?<![a-z]){key}", f"{mr['title']} {mr['source_branch']}")
    linked = re.findall(rf"\[{key}[^\]]*\]\(", mr.get("description") or "")[:1]
    found = [name.upper() for name in linked + named] + tickets.get(mr["web_url"], [])
    return list(dict.fromkeys(found))


def risk_of(keys, cards, logged):
    risks = {label[5:] for key in keys for label in cards.get(key, {}).get("labels", []) if label.startswith("risk:")}
    risks |= {logged[key] for key in keys if key in logged}
    return next((risk for risk in RISKS if risk in risks), "")
