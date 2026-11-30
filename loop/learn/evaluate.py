import datetime
import json
import random
import time

import cli
import events as transcripts
import lessons
from proposals import Proposals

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
                       "correction": row["label"] == "correction"}, ensure_ascii=False)


def numbers(values, size):
    found = {lessons.number(value, size) for value in values} if isinstance(values, list) else set()
    return found - {None}


def judged(model, rules, rows, labels, seed):
    order = list(enumerate(rules))
    random.Random(seed).shuffle(order)
    text = "\n".join("R%d: %s" % item for item in order)
    prompts = [JUDGE % (text, "\n".join(view(event, labels) for event in batch)) for batch in lessons.batches(rows, 30)]
    caught, wrong = {}, {}
    for answer in model.ask_all("judge", prompts, list, model="opus", effort="low"):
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


def arm(name, rules, cost, result, corrections, normal):
    words = sum(len(rule.split()) for rule in rules)
    print("%-34s rules %3d  words %5d  caught %3d/%d  wrong %d/%d  calls %d  $%.2f  %ds" % (name, len(rules), words, result[0], corrections, result[1], corrections + normal, *cost), flush=True)


def spent(model, before, began):
    return model.spent["calls"] - before["calls"], model.spent["usd"] - before["usd"], time.time() - began


def main(model, split, until=None):
    until = until or datetime.date.today().isoformat()
    start = (datetime.date.fromisoformat(split) - datetime.timedelta(days=LONGEST)).isoformat()
    learn = transcripts.collect(cli.PROJECTS, cli.LOOP_DIR, start, split)
    test = transcripts.collect(cli.PROJECTS, cli.LOOP_DIR, split, until)
    print("learn %s to %s: %d messages; held out %s to %s: %d messages" % (start, split, len(learn), split, until, len(test)), flush=True)
    labels = agreed_labels(model, test)
    right = [event for event in test if labels.get(event["id"], {}).get("label") == "correction"]
    normal = [event for event in test if labels.get(event["id"], {}).get("label") == "normal"]
    normal = random.Random(1).sample(normal, min(NORMAL, len(normal)))
    rows = right + normal
    report = lambda name, rules, cost: arm(name, rules, cost, measure(model, rules, rows, labels), len(right), len(normal))
    proposals = Proposals(cli.FOLDER + "/eval", cli.CONFIG, cli.LOOP_DIR)
    texts = cli.existing(proposals, before=split)
    report("nothing", [], (0, 0, 0))
    report("rules and memory before the split", list(texts.values()), (0, 0, 0))
    before, began = dict(model.spent), time.time()
    sources = lessons.corrections(learn, lessons.label(model, learn))
    written = lessons.write(model, sources)
    report("every lesson written", [lesson["lesson"] for lesson in written], spent(model, before, began))
    before2, began2 = dict(model.spent), time.time()
    known = {event["id"]: event for event in sources}
    proven, refused = cli.sift(model, written, known, texts)
    report("loop-learn", [lesson["lesson"] for lesson, _ in proven], spent(model, before2, began2))
    print("refused: " + ", ".join("%s %d" % (why, sum(reason.startswith(why) for _, reason in refused)) for why in ("evidence", "gate", "form", "length", "covered", "replay")))
    in_loop = sum(event["skill"] in ("work", "design") for event in right)
    print("reflect read only Worker and Designer sessions: %d of %d held-out corrections are in one" % (in_loop, len(right)))


LONGEST = 31
