import csv
import json
import math
import os
from collections import Counter, defaultdict

from cards import RISKS

LOOP_DIR = os.environ.get("LOOP_DIR", os.path.expanduser("~/loop"))
LEDGER = os.path.join(LOOP_DIR, "reflect", "escapes.tsv")
LAST_SCAN = os.path.join(LOOP_DIR, "state", "escape-scan.json")
COLUMNS = ["mr", "space", "cards", "risk", "verdict_at", "period", "result", "gate", "seen", "note", "url"]
WAITING = "-"


def read_ledger():
    if not os.path.exists(LEDGER):
        return {}
    with open(LEDGER, newline="") as handle:
        return {row["mr"]: row for row in csv.DictReader(handle, delimiter="\t", quoting=csv.QUOTE_NONE)}


def write_ledger(ledger):
    os.makedirs(os.path.dirname(LEDGER), exist_ok=True)
    with open(f"{LEDGER}.new", "w", newline="") as handle:
        writer = csv.DictWriter(handle, COLUMNS, delimiter="\t", quoting=csv.QUOTE_NONE, quotechar=None, lineterminator="\n")
        writer.writeheader()
        writer.writerows(sorted(ledger.values(), key=lambda row: (row["verdict_at"], row["mr"])))
    os.replace(f"{LEDGER}.new", LEDGER)


def read_scan():
    if not os.path.exists(LAST_SCAN):
        return {}
    with open(LAST_SCAN) as handle:
        return json.load(handle)


def write_scan(waiting):
    os.makedirs(os.path.dirname(LAST_SCAN), exist_ok=True)
    with open(LAST_SCAN, "w") as handle:
        json.dump(waiting, handle, ensure_ascii=False, indent=1)


def not_seen(row, signals):
    return [found for found in signals if found["id"] not in row["seen"].split(",")]


def interval(hits, total):
    z, share = 1.96, hits / total
    middle, spread = share + z * z / (2 * total), z * math.sqrt(share * (1 - share) / total + z * z / (4 * total * total))
    return [abs(100 * (middle + sign * spread) / (1 + z * z / total)) for sign in (-1, 1)]


def print_rate(name, rows, unjudged):
    hits = sum(row["result"] == "yes" for row in rows)
    low, high = interval(hits, len(rows))
    waits = sum(row["mr"] in unjudged for row in rows)
    print(f"  {name:<12}{hits}/{len(rows)}  {100 * hits / len(rows):.0f}%  ({low:.0f}-{high:.0f}%)" + (f"  {waits} not judged yet" if waits else ""))


def print_period(rows, unjudged):
    print_rate("all", rows, unjudged)
    groups = defaultdict(list)
    for row in rows:
        groups[row["space"]].append(row)
    for name in sorted(groups):
        print_rate(name, groups[name], unjudged)
    for risk in RISKS:
        of_risk = [row for row in rows if row["risk"] == risk]
        if of_risk:
            print_rate(f"risk:{risk}", of_risk, unjudged)
    gates = Counter(gate for row in rows if row["result"] == "yes" for gate in row["gate"].split(",") if gate)
    print("  gate: " + (", ".join(f"{gate} {count}" for gate, count in gates.most_common()) or "none"))


def rate():
    ledger = read_ledger()
    unjudged = {mr for mr, signals in read_scan().items() if mr in ledger and not_seen(ledger[mr], signals)}
    for period in ("baseline", "live"):
        rows = [row for row in ledger.values() if row["period"] == period]
        print(f"{period}: {len(rows)} MRs with a verdict")
        if rows:
            print_period(rows, unjudged)
