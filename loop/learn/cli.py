import datetime
import glob
import json
import os
import sys
import time

import events as transcripts
import lessons
import replay
from model import Model, NoAnswer
from proposals import Proposals, Refused
from redaction import redact

HOME = os.path.expanduser("~")
LOOP_DIR = os.environ.get("LOOP_DIR") or HOME + "/loop"
FOLDER = LOOP_DIR + "/state/learn"
CONFIG = os.environ.get("CLAUDE_CONFIG_DIR") or HOME + "/.claude"
PROJECTS = CONFIG + "/projects"
DAYS = 7
MEMORY_DAYS = 21
EARLIER = 200
LONGEST = 31

USAGE = """loop-learn turns the owner's corrections into proposals. Nothing changes before the owner approves one.

  loop-learn run               read the corrections since the last run and propose rules
  loop-learn list [status]     pending approved rejected reverted refused
  loop-learn show <id>         evidence, diff, replay and how to undo it
  loop-learn approve <id>      write the line
  loop-learn reject <id>       never propose it again
  loop-learn revert <id>       take the line out again
  loop-learn status            last run, what waits, rules that did not help
  loop-learn eval <split> [until]   learn before <split>, measure on what came after (dates as YYYY-MM-DD)

A proposal has two or more corrections as evidence and a replay that fails without the rule and passes with it."""


def stamp(name):
    return os.path.join(FOLDER, name)


def since():
    age = LONGEST * 86400
    if os.path.exists(stamp("last-run")):
        age = min(age, time.time() - os.path.getmtime(stamp("last-run")) + 86400)
    else:
        age = DAYS * 86400
    return (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(seconds=age)).strftime("%Y-%m-%dT%H:%M:%S")


def existing(proposals, before=None):
    decided = [row for row in proposals.all() if row["status"] != "refused"][-EARLIER:]
    texts = {"earlier proposals": "\n".join("- " + row["lesson"] for row in decided)}
    written = glob.glob(CONFIG + "/rules/*.md") + glob.glob(PROJECTS + "/*/memory/*.md") + [CONFIG + "/CLAUDE.md"]
    for path in sorted(written):
        if not os.path.isfile(path) or os.path.basename(path) == "MEMORY.md" or (before and born(path) >= before):
            continue
        texts[os.path.basename(path)] = redact(open(path, errors="replace").read())[:2500]
    return {name: text for name, text in texts.items() if text.strip()}


def born(path):
    made = os.stat(path)
    return datetime.datetime.fromtimestamp(getattr(made, "st_birthtime", made.st_mtime)).strftime("%Y-%m-%d")


def sift(model, written, known, texts):
    kept, refused = [], []
    for lesson in written:
        why = lessons.refusal(lesson, known)
        refused += [(lesson, why)] if why else []
        kept += [] if why else [lesson]
    loose = lessons.loosening(model, kept)
    refused += [(kept[place], "gate: loosens one") for place in sorted(loose)]
    kept = [lesson for place, lesson in enumerate(kept) if place not in loose]
    by = lessons.covered(model, kept, texts)
    refused += [(kept[place], "covered: already in " + by[place]) for place in sorted(by, key=str) if place is not None]
    kept = [lesson for place, lesson in enumerate(kept) if place not in by]
    proven = []
    for lesson in kept:
        result = replay.replay(model, lesson, known)
        if replay.flips(result):
            proven.append((lesson, result))
        else:
            refused.append((lesson, "replay: %(without)d/%(of)d without it, %(with)d/%(of)d with it" % result))
    return proven, refused


def propose(model, proposals, rows):
    known = {event["id"]: event for event in rows}
    done = {row["lesson"] for row in proposals.all() if row["status"] != "refused"}
    written = [lesson for lesson in lessons.write(model, rows) if lesson["lesson"] not in done]
    proven, refused = sift(model, written, known, existing(proposals))
    for lesson, why in refused:
        proposals.add(lesson, "refused", why=why)
    for lesson, result in proven:
        place = lessons.place(lesson, known)
        place = place if place == "rule" or proposals.target(place).endswith(place + ".md") else "rule"
        evidence = [{"at": "%s:%d" % (known[i]["file"], known[i]["line"]), "owner": known[i]["owner"][:200]} for i in lesson["ids"]]
        proposals.add(lesson, "pending", place=place, target=proposals.target(place), evidence=evidence, replay=result)
    return len(proven)


def note_still_corrected(model, proposals, rows):
    approved = proposals.all("approved")
    for event_id, number in lessons.still_corrected(model, [item["lesson"] for item in approved], rows):
        item = proposals.load(approved[number]["id"])
        event = next((event for event in rows if event["id"] == event_id), None)
        if event is None or event["at"] < datetime.datetime.fromtimestamp(item["decided"], datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S"):
            continue
        place = "%s:%d" % (event["file"], event["line"])
        if place not in item.setdefault("again", []):
            item["again"].append(place)
            proposals.save(item)


def remembered(fresh):
    path, oldest = stamp("corrections.jsonl"), (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=MEMORY_DAYS)).strftime("%Y-%m-%dT%H:%M:%S")
    rows = [json.loads(line) for line in open(path)] if os.path.exists(path) else []
    rows = [row for row in transcripts.once(rows + fresh) if row["at"] >= oldest]
    rows.sort(key=lambda row: (row["at"], row["file"], row["line"]))
    for number, row in enumerate(rows):
        row["id"] = "E%04d" % number
    with open(path + ".tmp", "w") as out:
        out.writelines(json.dumps(row, ensure_ascii=False) + "\n" for row in rows)
    os.replace(path + ".tmp", path)
    return rows


def learn(model, proposals):
    found = transcripts.collect(PROJECTS, LOOP_DIR, since())
    fresh = lessons.corrections(found, lessons.label(model, found))
    note_still_corrected(model, proposals, fresh)
    rows = remembered(fresh)
    count = propose(model, proposals, rows) if rows else 0
    print("read %d owner messages, %d corrections, %d new proposals, %d model calls, $%.2f" % (len(found), len(fresh), count, model.spent["calls"], model.spent["usd"]))


def run():
    lock = stamp("lock")
    if os.path.isdir(lock) and time.time() - os.path.getmtime(lock) > 7200:
        os.rmdir(lock)
    try:
        os.mkdir(lock)
    except FileExistsError:
        raise Refused("another run is under way")
    try:
        learn(Model(FOLDER), Proposals(FOLDER, CONFIG, LOOP_DIR))
    except Exception as problem:
        why = "%s: %s" % (type(problem).__name__, problem) if not isinstance(problem, (NoAnswer, Refused)) else str(problem)
        open(stamp("last-error"), "w").write(why)
        raise Refused("the run failed, " + why)
    finally:
        os.rmdir(lock)
    if os.path.exists(stamp("last-error")):
        os.unlink(stamp("last-error"))
    open(stamp("last-run"), "w").write("%d" % time.time())


def show(proposals, proposal):
    row = proposals.load(proposal)
    print("%s %s\n%s" % (row["id"], row["status"], row["lesson"]))
    if "target" not in row:
        print(row.get("why", ""))
        return
    for item in row["evidence"]:
        print("evidence: %s  %s" % (item["at"], item["owner"]))
    print("replay: without the rule %(without)d/%(of)d, with it %(with)d/%(of)d" % row["replay"])
    print("file: " + row["target"])
    if row["status"] == "pending":
        try:
            print(proposals.diff(row))
        except Refused as problem:
            print("cannot be approved: %s" % problem)
    print("undo: loop-learn revert " + row["id"])


def listing(proposals, status):
    for row in proposals.all(status):
        print(" ".join(part for part in (row["id"], row["status"], row["lesson"], "(%s)" % row["why"] if row.get("why") else "") if part))


def status(proposals):
    if os.path.exists(stamp("last-error")):
        print("failed: " + open(stamp("last-error")).read())
    elif os.path.exists(stamp("last-run")):
        print("ok: last run " + time.strftime("%Y-%m-%d %H:%M", time.localtime(os.path.getmtime(stamp("last-run")))))
    else:
        print("never run")
    waiting = proposals.all("pending")
    print("%d proposals wait" % len(waiting))
    for row in proposals.all("approved"):
        if len(row.get("again", [])) >= 2:
            print("did not help, move it into a script: %s %s (%d corrections since)" % (row["id"], row["lesson"], len(row["again"])))


def main(arguments):
    command, rest = (arguments[0], arguments[1:]) if arguments else ("", [])
    os.makedirs(FOLDER, exist_ok=True)
    proposals = Proposals(FOLDER, CONFIG, LOOP_DIR)
    actions = {"approve": proposals.approve, "reject": proposals.reject, "revert": proposals.revert}
    if command == "run" and not rest:
        run()
    elif command == "list" and len(rest) <= 1:
        listing(proposals, rest[0] if rest else None)
    elif command == "status" and not rest:
        status(proposals)
    elif command == "show" and len(rest) == 1:
        show(proposals, rest[0])
    elif command in actions and len(rest) == 1:
        print(actions[command](rest[0]) or command + " " + rest[0])
    elif command == "eval" and len(rest) in (1, 2):
        import evaluate
        evaluate.main(Model(FOLDER), *rest)
    else:
        print(USAGE, file=sys.stderr)
        return 2
    return 0


def safely(arguments):
    try:
        return main(arguments)
    except (Refused, NoAnswer) as problem:
        print("loop-learn: %s" % problem, file=sys.stderr)
        return 1
