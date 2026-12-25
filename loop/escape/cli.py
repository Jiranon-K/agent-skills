import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

from cards import cards_of, read_cards, read_logged_risks, read_tickets, risk_of
from gitlab import first_pass, glab, glab_pages, project_of
from ledger import LEDGER, LOOP_DIR, WAITING, not_seen, rate, read_ledger, read_scan, write_ledger, write_scan
from signals import card_signals, epic_signals, note_signals, revert_signals

USAGE = """loop-escape counts the MRs whose verdict passed and that a person or a real system still found a defect in.

  loop-escape scan [<days>] --cards <file> [--cards <file>...]
        adds each MR whose first PASS came in the last <days> days (default 30) to the ledger, and shows
        the signals nobody has judged. <file> is the raw JSON answer of the tracker's query_view for one
        space, with include_description=true, done=all and updated_after=<the start of the window>.
  loop-escape judge <repo!number> yes <card|design|worker|verifier|integration> <what was wrong>
  loop-escape judge <repo!number> no <why it does not count>
        records what the owner decided about the signals of the last scan. A later signal asks again after a no.
  loop-escape rate      escaped / MRs with a verdict, with a 95% interval: the baseline, then the MRs since

Signals: a teammate's note on the MR, a review of its Epic's MR that names the card, a card made after the
verdict that names the card, a revert, a cancelled card. A signal is a lead, never a defect by itself.
The ledger is $LOOP_DIR/reflect/escapes.tsv. Baseline rows never change.
"""
GATES = ("card", "design", "worker", "verifier", "integration")


def fail(message):
    sys.stderr.write(f"loop-escape: {message}\n")
    raise SystemExit(1)


def read_config():
    command = '[ -f "$1" ] && . "$1"; for name in LOOP_MR_LABELS ${!LOOP_GLAB_REPO_@}; do printf "%s=%s\\n" "$name" "${!name:-}"; done'
    answer = subprocess.run(["bash", "-c", command, "_", os.path.join(LOOP_DIR, "config.sh")], capture_output=True, text=True, check=True)
    return dict(line.split("=", 1) for line in answer.stdout.splitlines())


def read_places(config):
    with open(os.path.join(LOOP_DIR, "repos")) as handle:
        rows = [line.split() for line in handle if line.strip() and not line.startswith("#")]
    places = [(row[0], *project_of(row[0], row[1], config)) for row in rows]
    return [(repo, host, project.replace("/", "%2F")) for repo, host, project in places]


def scan_mr(place, mr, mrs, facts):
    repo, host, project = place
    verdict = first_pass(host, project, mr["iid"])
    if not verdict or datetime.fromisoformat(verdict.replace("Z", "+00:00")) < facts["since"]:
        return None
    keys = cards_of(mr, facts["spaces"], facts["tickets"])
    if not keys:
        return None
    own = glab(host, "user")["username"]
    signals = note_signals(host, project, mr, verdict, own) + epic_signals(host, project, mr, keys, own)
    signals += card_signals(keys, facts["cards"], datetime.fromisoformat(verdict.replace("Z", "+00:00"))) + revert_signals(mr, mrs)
    space = keys[0].split("-")[0] if keys[0].split("-")[0] in facts["spaces"] else "other"
    row = {"mr": f"{repo}!{mr['iid']}", "space": space, "cards": ",".join(keys), "risk": risk_of(keys, facts["cards"], facts["risks"]), "verdict_at": verdict, "period": "live", "result": WAITING, "gate": "", "seen": "", "note": "", "url": mr["web_url"]}
    return {"row": row, "signals": signals, "closed": mr["state"] == "closed"}


def list_mrs(place, since):
    _, host, project = place
    return glab_pages(host, f"projects/{project}/merge_requests?state=all&updated_after={since:%Y-%m-%dT%H:%M:%SZ}")


def finish(jobs, failed):
    answers = []
    for job in jobs:
        try:
            answers.append(job.result())
        except LookupError as error:
            failed.append(str(error))
            answers.append(None)
    return answers


def scan(days, card_files):
    since = datetime.now(timezone.utc) - timedelta(days=days)
    config = read_config()
    cards = read_cards(card_files)
    if not cards:
        fail("the card files hold no card")
    facts = {"since": since, "cards": cards, "spaces": {key.split("-")[0] for key in cards}, "tickets": read_tickets(LOOP_DIR), "risks": read_logged_risks(LOOP_DIR)}
    label = config.get("LOOP_MR_LABELS", "").split(",")[0]
    places, failed = read_places(config), []
    with ThreadPoolExecutor(8) as pool:
        listings = finish([pool.submit(list_mrs, place, since) for place in places], failed)
        jobs = [pool.submit(scan_mr, place, mr, mrs, facts) for place, mrs in zip(places, listings) for mr in mrs or [] if not label or label in mr["labels"]]
        results = [result for result in finish(jobs, failed) if result]
    show(save([result for result in results if not is_replaced(result, results)]))
    for line in failed:
        sys.stderr.write(f"loop-escape: could not read {line}\n")
    return 1 if failed else 0


def is_replaced(result, results):
    others = [other["row"]["cards"].split(",") for other in results if not other["closed"]]
    return result["closed"] and any(set(result["row"]["cards"].split(",")) & set(keys) for keys in others)


def save(results):
    ledger, waiting = read_ledger(), {}
    for result in results:
        row = ledger.setdefault(result["row"]["mr"], result["row"])
        if row["period"] == "baseline" or row["result"] == "yes":
            continue
        fresh = not_seen(row, result["signals"])
        if fresh:
            waiting[row["mr"]] = fresh
    write_ledger(ledger)
    write_scan(waiting)
    return ledger, waiting


def show(saved):
    ledger, waiting = saved
    for mr, signals in sorted(waiting.items()):
        row = ledger[mr]
        print(f"{mr}  {row['cards']}  risk:{row['risk'] or '?'}  verdict {row['verdict_at'][:10]}  {row['url']}")
        for found in signals:
            print(f"  {found['id']}  {found['url']}\n    {found['text']}")
    print(f"{len(waiting)} MRs to judge")


def judge(mr, result, words):
    ledger = read_ledger()
    if mr not in ledger or ledger[mr]["period"] == "baseline":
        fail(f"{mr} is not a live row of {LEDGER}")
    gate = words.pop(0) if result == "yes" and words else ""
    note = re.sub(r"\s+", " ", " ".join(words)).strip()
    if (result == "yes" and gate not in GATES) or not note:
        fail(f"say {'the gate (' + ', '.join(GATES) + ') and ' if result == 'yes' else ''}one line of reason")
    shown = [found["id"] for found in read_scan().get(mr, [])]
    seen = [name for name in ledger[mr]["seen"].split(",") if name]
    ledger[mr].update(result=result, gate=gate, note=note, seen=",".join(dict.fromkeys(seen + shown)))
    write_ledger(ledger)
    print(f"{mr} {result} {gate}".rstrip())


def main(argv):
    command, words = (argv[0], argv[1:]) if argv else ("", [])
    if command == "rate" and not words:
        rate()
        return 0
    if command == "judge" and len(words) >= 2 and words[1] in ("yes", "no"):
        judge(words[0], words[1], words[2:])
        return 0
    days = int(words.pop(0)) if command == "scan" and words and words[0].isdigit() else 30
    if command == "scan" and words and len(words) % 2 == 0 and set(words[::2]) == {"--cards"}:
        try:
            return scan(days, words[1::2])
        except (LookupError, OSError, ValueError) as error:
            fail(f"could not read {error}")
    sys.stderr.write(USAGE)
    return 2
