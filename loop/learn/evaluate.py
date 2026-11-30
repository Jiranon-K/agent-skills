import datetime
import json
import random
import time

import events as transcripts
import lessons
from model import Model

NORMAL = 120

JUDGE = """Rules:
%s

For each record decide, strictly:
 "caught": numbers of rules which, had the agent followed them, would clearly have made the owner's message unnecessary (only when correction is true; being on the same topic is not enough).
 "wrong": numbers of rules which, had the agent followed them, would have gone against what the owner wants here.
JSON list of {"id","caught":[],"wrong":[]}, leaving out records where both are empty.

%s"""


def view(event, labels):
    row = labels[event["id"]]
    return json.dumps({"id": event["id"], "before": event["before"][-350:], "owner": event["owner"][:500],
                       "correction": row["label"] == "correction", "should": row.get("should")}, ensure_ascii=False)


def numbers(values, size):
    return {int(str(value).lstrip("R")) for value in values if str(value).lstrip("R").isdigit() and int(str(value).lstrip("R")) < size}


def judged(model, rules, rows, labels, seed):
    order = list(enumerate(rules))
    random.Random(seed).shuffle(order)
    text = "\n".join("R%d: %s" % item for item in order)
    prompts = [JUDGE % (text, "\n".join(view(event, labels) for event in batch)) for batch in lessons.batches(rows, 30)]
    caught, wrong = {}, {}
    for answer in model.ask_all("judge", prompts, model="opus", effort="low"):
        for row in answer:
            if labels.get(row.get("id"), {}).get("label") == "correction":
                caught[row["id"]] = numbers(row.get("caught", []), len(rules))
            wrong[row.get("id")] = numbers(row.get("wrong", []), len(rules))
    return caught, wrong


def measure(model, rules, rows, labels):
    if not rules:
        return 0, 0
    runs = [judged(model, rules, rows, labels, seed) for seed in (7, 8)]
    agreed = lambda kind: sum(bool(runs[0][kind].get(event["id"], set()) & runs[1][kind].get(event["id"], set())) for event in rows)
    return agreed(0), agreed(1)


def agreed_labels(model, rows):
    first = lessons.label(model, rows)
    second = lessons.label(model, rows, model="opus", effort="low")
    both = [event for event in first if event in second]
    same = {event: first[event] for event in both if first[event]["label"] == second[event]["label"]}
    print("two raters agree on %d of %d held-out messages" % (len(same), len(both)))
    return same


def arm(name, rules, calls, usd, seconds, result, corrections):
    words = sum(len(rule.split()) for rule in rules)
    print("%-34s rules %3d  words %5d  caught %3d/%d  wrong %d  calls %d  $%.2f  %ds" % (name, len(rules), words, result[0], corrections, result[1], calls, usd, seconds))


def main(folder, projects, loop_dir, split, until=None):
    model = Model(folder)
    until = until or datetime.date.today().isoformat()
    start = (datetime.date.fromisoformat(split) - datetime.timedelta(days=LONGEST)).isoformat()
    learn = transcripts.collect(projects, loop_dir, start, split)
    test = transcripts.collect(projects, loop_dir, split, until)
    print("learn %s to %s: %d messages; held out %s to %s: %d messages" % (start, split, len(learn), split, until, len(test)))
    labels = agreed_labels(model, test)
    right = [event for event in test if labels.get(event["id"], {}).get("label") == "correction"]
    normal = [event for event in test if labels.get(event["id"], {}).get("label") == "normal"]
    rows = right + random.Random(1).sample(normal, min(NORMAL, len(normal)))
    before, began = dict(model.spent), time.time()
    sources = lessons.corrections(learn, lessons.label(model, learn))
    written = lessons.write(model, sources)
    known = {event["id"]: event for event in sources}
    kept = [lesson["lesson"] for lesson in written if not lessons.refusal(lesson, known)]
    cost = (model.spent["calls"] - before["calls"], model.spent["usd"] - before["usd"], time.time() - began)
    old = [event for event in right if event["skill"] in ("work", "design")]
    arm("nothing", [], 0, 0, 0, (0, 0), len(right))
    arm("every lesson written", [lesson["lesson"] for lesson in written], *cost, measure(model, [lesson["lesson"] for lesson in written], rows, labels), len(right))
    arm("loop-learn: repeated and safe", kept, *cost, measure(model, kept, rows, labels), len(right))
    print("reflect reads only Worker and Designer sessions: %d of %d held-out corrections are in one" % (len(old), len(right)))
    print("refused: " + ", ".join(sorted({lessons.refusal(lesson, known).split(":")[0] for lesson in written if lessons.refusal(lesson, known)})))


LONGEST = 31
