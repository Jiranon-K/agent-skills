import re
import sys

HEADER = "| Criterion | How I checked it (exit code) | On base | On HEAD | Result |"
ITEM = re.compile(r"(?:[-*]|\d+[.)])\s+(?:\[[ xX]\]\s+)?(?P<work>.+)")
NO_WORK = re.compile(r"(none|nothing|(review|approve|merge|and|the|it|mr|merge request|!\d+|into \S+|[\s,])+)\.?", re.I)
RESULTS = {"PASS": {"PASS"}, "PASS+NOTES": {"PASS", "OWNER"}, "FAIL": {"PASS", "OWNER", "FAIL"}}


def cells(line):
    return [cell.strip() for cell in re.split(r"(?<!\\)\|", line.strip().strip("|"))]


def rows(lines):
    if HEADER not in lines:
        return []
    found = []
    for line in lines[lines.index(HEADER) + 2 :]:
        if not line.startswith("|"):
            break
        found.append(cells(line))
    return found


def owner_work(lines):
    if "## Owner must do" not in lines:
        return []
    work = []
    for line in lines[lines.index("## Owner must do") + 1 :]:
        if line.startswith("## "):
            break
        item = ITEM.fullmatch(line.strip())
        if item and not NO_WORK.fullmatch(item.group("work").strip()):
            work.append(line)
    return work


def row_problem(row, allowed):
    if len(row) != 5:
        return "the row '%s' needs the five columns of %s" % (row[0], HEADER)
    criterion, check, base, head, result = row
    if result not in allowed:
        return "the row '%s' has the result '%s'; this verdict takes %s" % (criterion, result, ", ".join(sorted(allowed)))
    if result != "PASS":
        return None
    codes = re.findall(r"\((\d+)\)", check)
    if not codes or set(codes) != {"0"}:
        return "the PASS row '%s' needs the exit code 0, as in 'command (0)'" % criterion
    if not base:
        return "the PASS row '%s' needs On base: red with its exit code, or 'n/a: <why>'" % criterion
    if not head:
        return "the PASS row '%s' needs On HEAD" % criterion
    return None


def problem(verdict, head, lines):
    if "Judged commit: " + head not in lines:
        return "the notes need the line 'Judged commit: %s'" % head
    found = rows(lines)
    if not found:
        return "the notes have no row under '%s'" % HEADER
    broken = [text for text in (row_problem(row, RESULTS[verdict]) for row in found) if text]
    if broken:
        return broken[0]
    if verdict == "FAIL" and not any(row[4] == "FAIL" for row in found):
        return "FAIL needs a row with the result FAIL"
    if verdict == "PASS+NOTES" and not owner_work(lines):
        return "nothing under '## Owner must do' but the merge: use PASS"
    if verdict == "PASS" and owner_work(lines):
        return "the owner has work under '## Owner must do': use PASS+NOTES"
    return None


if __name__ == "__main__":
    with open(sys.argv[3], errors="replace") as text:
        found = problem(sys.argv[1], sys.argv[2], [line.rstrip() for line in text])
    if found:
        print(found)
        sys.exit(1)
