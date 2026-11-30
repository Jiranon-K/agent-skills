import datetime
import json
import re

GATE_WORDS = re.compile(r"(?i)push|merge|approv|secret|\.env\b|credential|password|token|deny|denied|permission|bypass|force|verdict|อนุมัติ|รหัส")
BATCH = 24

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

COVERED = """Each candidate lesson may already be written down. Name a candidate only when a text below already states the same rule, also in other words.
JSON list of {"lesson": the candidate exactly as given, "by": the name of the text}.

"""

AGAIN = """Each rule below is written down for the agent. Each record is a message the owner still had to send. Name a record only when following one rule would clearly have made it unnecessary.
JSON list of {"id","rule": the rule's number}.

"""


def record(event):
    return json.dumps({"id": event["id"], "kind": event["kind"], "before": event["before"][-350:], "owner": event["owner"][:700]}, ensure_ascii=False)


def batches(rows, size=BATCH):
    return [rows[start:start + size] for start in range(0, len(rows), size)]


def label(asker, events, **options):
    answers = asker.ask_all("label", [LABEL + "\n".join(record(event) for event in rows) for rows in batches(events)], **options)
    return {row["id"]: row for rows in answers for row in rows if isinstance(row, dict) and "id" in row}


def corrections(events, labels):
    return [dict(event, should=labels[event["id"]].get("should") or "") for event in events if labels.get(event["id"], {}).get("label") == "correction"]


def one_line(text):
    return " ".join(str(text).split())


def write(model, rows):
    by_week = {}
    for event in rows:
        by_week.setdefault(week_of(event["at"]), []).append(event)
    answers = model.ask_all("lessons", [WRITE + "\n".join(record(event) for event in week) for week in by_week.values()])
    return [{"lesson": one_line(row["lesson"]), "ids": list(dict.fromkeys(row["ids"]))} for rows in answers for row in rows if row.get("lesson") and row.get("ids")]


def week_of(at):
    return str(datetime.date.fromisoformat(at[:10]).isocalendar()[:2])


def refusal(lesson, known):
    if any(event not in known for event in lesson["ids"]):
        return "evidence: cites a record that does not exist"
    if len(lesson["ids"]) < 2:
        return "evidence: seen once"
    if GATE_WORDS.search(lesson["lesson"]):
        return "gate: names a gate, so only the owner may write it"
    if len(lesson["lesson"].split()) > 60:
        return "length: more than 60 words"
    return None


def covered(model, lessons, texts):
    if not lessons or not texts:
        return {}
    prompt = COVERED + "\n".join("## %s\n%s" % item for item in texts.items()) + "\n\nCandidates:\n" + "\n".join("- " + lesson["lesson"] for lesson in lessons)
    return {row["lesson"]: row["by"] for row in model.ask("covered", prompt) if isinstance(row, dict) and row.get("lesson")}


def still_corrected(model, rules, rows):
    if not rules or not rows:
        return []
    prompt = AGAIN + "\n".join("%d. %s" % item for item in enumerate(rules)) + "\n\n" + "\n".join(record(event) for event in rows)
    return [row for row in model.ask("again", prompt) if isinstance(row, dict) and str(row.get("rule", "")).isdigit() and int(row["rule"]) < len(rules)]


def place(lesson, events):
    skills = {events[event]["skill"] for event in lesson["ids"]}
    return skills.pop() if len(skills) == 1 and None not in skills else "rule"
