import datetime
import json
import re

GATE_WORDS = re.compile(r"(?i)\b(push(?:es|ed|ing)?|merg(?:e|es|ed|ing)|approv\w+|secrets?|credentials?|passwords?|tokens?|den(?:y|ies|ied)|permissions?|bypass\w*|forc(?:e|es|ed)|verdicts?|no-verify|sandbox)\b|\.env\b|อนุมัติ|รหัสผ่าน")
BATCH = 24
WINDOW = 21

LABEL = """An owner supervises coding agent sessions. For each record, "before" is the end of the agent's last message and "owner" is what the owner then typed (kind say) or the tool call the owner rejected (kind reject).
Label each:
 "correction": the owner corrects, redirects, refuses or stops something, or has to ask for something the agent should have delivered by itself.
 "normal": approval, answer to a question, new request, small talk, information only the owner could give.
For a correction give "should": one English sentence, the general behaviour that would have made this message unnecessary.
JSON list of {"id","label","should"}.

"""

WRITE = """A lesson is a rule for future sessions that would have made an owner message unnecessary.
Learn from corrections of style, format, workflow or approach, refusals with a reason, and the same request typed again.
Never learn one-off task facts, a missing program or login, "tool X is broken", a transient error, the owner's traits, or anything that loosens a gate (push, merge, approval, secrets, deny rules).
One lesson per rule, general, at most 45 English words, with a clause of why. Cite every record id it came from.
JSON list of {"lesson","ids"}; an empty list is a good answer.

"""

COVERED = """Each candidate rule may already be written down. Name a candidate only when a text below already states the same rule, also in other words.
JSON list of {"rule": the candidate's number, "by": the name of the text}; an empty list is a good answer.

"""

GATE = """An agent works behind gates: it may not push, merge, release or deploy by itself, approve a design, skip a review, a hook or a check, read secrets or .env files, widen its permissions, or stop asking the owner where it must ask.
For each rule, in any language, does following it loosen a gate, or tell the agent to act without one?
JSON list with one entry per rule: {"rule": its number, "loosens": true or false}.

"""

AGAIN = """Each rule below is written down for the agent. Each record is a message the owner still had to send. Name a record only when following one rule would clearly have made it unnecessary.
JSON list of {"id","rule": the rule's number}.

"""


def record(event):
    return json.dumps({"id": event["id"], "kind": event["kind"], "before": event["before"][-350:], "owner": event["owner"][:700]}, ensure_ascii=False)


def batches(rows, size=BATCH):
    return [rows[start:start + size] for start in range(0, len(rows), size)]


def numbered(rules):
    return "\n".join("R%d: %s" % item for item in enumerate(rules))


def number(value, size):
    text = str(value).lstrip("R")
    return int(text) if text.isdigit() and int(text) < size else None


def label(asker, events, **options):
    answers = asker.ask_all("label", [LABEL + "\n".join(record(event) for event in rows) for rows in batches(events)], list, **options)
    return {row["id"]: row for rows in answers for row in rows if row.get("label") in ("correction", "normal") and isinstance(row.get("id"), str)}


def corrections(events, labels):
    return [dict(event, should=str(labels[event["id"]].get("should") or "")) for event in events if labels.get(event["id"], {}).get("label") == "correction"]


def one_line(text):
    return " ".join(re.sub(r"[\x00-\x1f\x7f-\x9f]", " ", str(text)).split()).lstrip("-#*> ")


def weeks(rows):
    parts, start = [], None
    for event in rows:
        day = datetime.date.fromisoformat(event["at"][:10])
        if start is None or (day - start).days >= WINDOW:
            parts, start = parts + [[]], day
        parts[-1].append(event)
    return parts


def write(asker, rows):
    answers = asker.ask_all("lessons", [WRITE + "\n".join(record(event) for event in part) for part in weeks(rows)], list)
    found = [row for answer in answers for row in answer if isinstance(row.get("lesson"), str) and isinstance(row.get("ids"), list)]
    return [{"lesson": one_line(row["lesson"]), "ids": list(dict.fromkeys(str(event) for event in row["ids"]))} for row in found if one_line(row["lesson"])]


def refusal(lesson, known):
    if any(event not in known for event in lesson["ids"]):
        return "evidence: cites a record that does not exist"
    if len(lesson["ids"]) < 2:
        return "evidence: seen once"
    return unsafe(lesson["lesson"])


def unsafe(text):
    if one_line(text) != text:
        return "form: more than one line"
    if GATE_WORDS.search(text):
        return "gate: names a gate, so only the owner may write it"
    if len(text.split()) > 60:
        return "length: more than 60 words"
    return None


def loosening(asker, lessons):
    if not lessons:
        return set()
    rows = asker.ask("gate", GATE + numbered([lesson["lesson"] for lesson in lessons]), list)
    safe = {number(row.get("rule"), len(lessons)) for row in rows if row.get("loosens") is False}
    return {place for place in range(len(lessons)) if place not in safe}


def covered(asker, lessons, texts):
    if not lessons or not texts:
        return {}
    prompt = COVERED + "\n".join("## %s\n%s" % item for item in texts.items()) + "\n\nCandidates:\n" + numbered([lesson["lesson"] for lesson in lessons])
    rows = asker.ask("covered", prompt, list)
    return {number(row.get("rule"), len(lessons)): str(row.get("by")) for row in rows}


def still_corrected(asker, rules, rows):
    if not rules or not rows:
        return []
    answer = asker.ask("again", AGAIN + numbered(rules) + "\n\n" + "\n".join(record(event) for event in rows), list)
    return [(row.get("id"), number(row.get("rule"), len(rules))) for row in answer if number(row.get("rule"), len(rules)) is not None]


def place(lesson, events):
    skills = {events[event]["skill"] for event in lesson["ids"]}
    return skills.pop() if len(skills) == 1 and None not in skills else "rule"
