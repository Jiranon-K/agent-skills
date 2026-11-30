import datetime
import glob
import os
import sys
import time

import events as transcripts
import lessons
import replay
from model import Model, NoAnswer
from proposals import Proposals, Refused

HOME = os.path.expanduser("~")
LOOP_DIR = os.environ.get("LOOP_DIR") or HOME + "/loop"
FOLDER = LOOP_DIR + "/state/learn"
PROJECTS = (os.environ.get("CLAUDE_CONFIG_DIR") or HOME + "/.claude") + "/projects"
DAYS = 7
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


def existing(proposals):
    texts = {"earlier proposals": "\n".join("- " + row["lesson"] for row in proposals.all())}
    memory = glob.glob(PROJECTS + "/*/memory/*.md")
    for path in sorted(glob.glob(HOME + "/.claude/rules/*.md")) + sorted(memory) + [HOME + "/.claude/CLAUDE.md"]:
        if os.path.exists(path) and os.path.basename(path) != "MEMORY.md":
            texts[os.path.basename(path)] = transcripts.redact(open(path, errors="replace").read()[:2500])
    return {name: text for name, text in texts.items() if text.strip()}


def propose(model, proposals, rows):
    known = {event["id"]: event for event in rows}
    fresh = []
    for lesson in lessons.write(model, rows):
        why = lessons.refusal(lesson, known)
        if why:
            proposals.add(lesson, "refused", why=why)
            continue
        fresh.append(lesson)
    done = {row["lesson"] for row in proposals.all()}
    fresh = [lesson for lesson in fresh if lesson["lesson"] not in done]
    covered = lessons.covered(model, fresh, existing(proposals))
    count = 0
    for lesson in fresh:
        if lesson["lesson"] in covered:
            proposals.add(lesson, "refused", why="covered: already in " + str(covered[lesson["lesson"]]))
            continue
        result = replay.replay(model, lesson, known)
        if not replay.flips(result):
            proposals.add(lesson, "refused", why="replay: %(without)d/%(of)d without it, %(with)d/%(of)d with it" % result)
            continue
        place = lessons.place(lesson, known)
        evidence = [{"at": "%s:%d" % (known[i]["file"], known[i]["line"]), "owner": known[i]["owner"][:200]} for i in lesson["ids"]]
        proposals.add(lesson, "pending", place=place, target=proposals.target(place), evidence=evidence, replay=result)
        count += 1
    return count


def note_still_corrected(model, proposals, rows):
    approved = proposals.all("approved")
    for row in lessons.still_corrected(model, [item["lesson"] for item in approved], rows):
        item = proposals.load(approved[int(row["rule"])]["id"])
        event = next((event for event in rows if event["id"] == row.get("id")), None)
        if event is None or event["at"] < datetime.datetime.fromtimestamp(item["decided"], datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S"):
            continue
        place = "%s:%d" % (event["file"], event["line"])
        if place not in item.setdefault("again", []):
            item["again"].append(place)
            proposals.save(item)


def run():
    model, proposals = Model(FOLDER), Proposals(FOLDER, HOME, LOOP_DIR)
    lock = stamp("lock")
    if os.path.isdir(lock) and time.time() - os.path.getmtime(lock) > 7200:
        os.rmdir(lock)
    try:
        os.mkdir(lock)
    except FileExistsError:
        raise Refused("another run is under way")
    try:
        found = transcripts.collect(PROJECTS, LOOP_DIR, since())
        rows = lessons.corrections(found, lessons.label(model, found))
        note_still_corrected(model, proposals, rows)
        count = propose(model, proposals, rows) if rows else 0
    except NoAnswer as problem:
        open(stamp("last-error"), "w").write(str(problem))
        raise Refused(str(problem))
    finally:
        os.rmdir(lock)
    if os.path.exists(stamp("last-error")):
        os.unlink(stamp("last-error"))
    open(stamp("last-run"), "w").write("%d" % time.time())
    print("read %d owner messages, %d corrections, %d new proposals, %d model calls, $%.2f" % (len(found), len(rows), count, model.spent["calls"], model.spent["usd"]))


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
        print(proposals.diff(row))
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
    proposals = Proposals(FOLDER, HOME, LOOP_DIR)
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
        evaluate.main(FOLDER, PROJECTS, LOOP_DIR, *rest)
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
