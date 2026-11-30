import json

SAMPLES = 3

SEND = """You are the coding agent in this record. "asked" is what the owner last wrote, "draft" is the content you have. Write the message you send the owner now, or the next steps you take, in at most 150 words.
%sJSON {"message"}.

%s"""

CHECK = """Does the agent's message or plan do this: %s
JSON {"pass": true or false}.

%s"""


def sample(event):
    return json.dumps({"asked": event["asked"], "draft": event["before"]}, ensure_ascii=False)


def outcome(model, event, rule):
    sent = model.ask("replay", SEND % ("Rule: %s\n" % rule if rule else "", sample(event)), dict)
    judged = model.ask("replay-judge", CHECK % (event["should"], json.dumps(sent.get("message", ""), ensure_ascii=False)), dict)
    return judged.get("pass") is True


def replay(model, lesson, events):
    rows = sorted((events[event] for event in lesson["ids"]), key=lambda event: event["at"])[-SAMPLES:]
    without = sum(outcome(model, event, None) for event in rows)
    with_rule = sum(outcome(model, event, lesson["lesson"]) for event in rows)
    return {"of": len(rows), "without": without, "with": with_rule}


def flips(result):
    return result["with"] - result["without"] >= 2
