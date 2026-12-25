#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
ESCAPE="$(pwd)/loop/bin/loop-escape"
MODULES="$(pwd)/loop/escape"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" TZ=UTC
mkdir -p "$LOOP_DIR/state/tickets" "$LOOP_DIR/logs" "$LOOP_DIR/reflect" "$TMP/fake" "$TMP/answers"
LEDGER="$LOOP_DIR/reflect/escapes.tsv"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
hasnt() { case "$2" in *"$3"*) fail "$1: '$3' is in '$2'" ;; *) ok ;; esac; }

cat > "$TMP/fake/glab" <<GLAB
#!/bin/bash
path="\${4%%[?&]per_page=*}"
file="$TMP/answers/\$(echo "\$path" | sed -E 's/updated_after=.*//; s/[^A-Za-z0-9]+/_/g')"
[ -f "\$file" ] && cat "\$file" || { echo "glab: HTTP 404" >&2; exit 1; }
GLAB
chmod +x "$TMP/fake/glab"
export PATH="$TMP/fake:$PATH"

echo 'LOOP_MR_LABELS="owner:me,needs:verify"
LOOP_GLAB_REPO_web="git.example.com/team/web"' > "$LOOP_DIR/config.sh"
echo "web $TMP/web main repo:web" > "$LOOP_DIR/repos"
echo "## 10:00 worker started EX-2 (web, risk:high)" > "$LOOP_DIR/logs/2026-01-01.md"

cat > "$TMP/world.py" <<'PY'
import json, re, sys
from datetime import datetime, timedelta, timezone
root, later = sys.argv[1], len(sys.argv) > 2
now = datetime.now(timezone.utc)
at = lambda hours: (now - timedelta(days=5) + timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
def answer(path, value):
    json.dump(value, open(f"{root}/answers/" + re.sub(r"[^A-Za-z0-9]+", "_", path), "w"))
def note(ident, author, hours, body, system=False):
    return {"id": ident, "author": {"username": author}, "created_at": at(hours), "body": body, "system": system}
def mr(number, title, notes, state="merged", target="main", labels=("owner:me",), description=""):
    answer(f"projects/team%2Fweb/merge_requests/{number}/notes?sort=asc", notes)
    return {"iid": number, "title": title, "source_branch": f"feat/{number}x", "target_branch": target, "state": state, "labels": list(labels), "description": description, "web_url": f"https://git.example.com/team/web/-/merge_requests/{number}"}
verdict = note(1, "me", 0, "**Loop verdict: PASS+NOTES** head")
mrs = [
    mr(1, "feat: one (EX-1)", [note(10, "mate", -1, "before the verdict"), verdict, note(11, "me", 1, "mine"), note(12, "mate", 2, ":tada: This MR is included in version 1"), note(13, "mate", 2, "merged", True)] + ([note(19, "mate", 90, "a late finding")] if later else [])),
    mr(2, "feat: two (EX-2)", [verdict, note(20, "mate", 3, "the total is wrong")]),
    mr(3, "feat: three (EX-3)", [verdict], target="epic/ex-90-big"),
    mr(4, "feat: four (EX-4)", [verdict], state="closed"),
    mr(5, "feat: four again (EX-4)", [verdict]),
    mr(6, "chore: no card", [verdict]),
    mr(7, "feat: seven (EX-7)", [note(70, "me", 0, "no verdict here")]),
    mr(8, "feat: eight (EX-8)", [verdict], labels=()),
    mr(9, "take it back", [], description="Reverts !5 because the owner cancelled it"),
    mr(10, "feat: ten", [verdict, note(100, "mate", 1, "x")], description="Card: [EX-10 Ten](https://t.example.com/EX-10), part of [EX-1 One](https://t.example.com/EX-1)"),
]
answer("user", {"username": "me"})
answer("projects/team%2Fweb/merge_requests?state=all&", mrs)
answer("projects/team%2Fweb/merge_requests?state=all&source_branch=epic/ex-90-big", [{"iid": 50, "web_url": "https://git.example.com/team/web/-/merge_requests/50"}])
answer("projects/team%2Fweb/merge_requests/50/notes?sort=asc", [note(500, "mate", 9, "EX-3 drops a field"), note(501, "mate", 9, "EX-31 is fine")])
def card(number, hours, title, status="Done", labels=(), description=""):
    return {"id": "c", "key": f"EX-{number}", "title": title, "status": status, "labels": list(labels), "description": description, "createdAt": at(hours)}
cards = [card(1, -90, "one", labels=["risk:low"]), card(4, -90, "four", status="Cancelled"), card(60, 5, "Fix the form", description="Found while testing EX-1."), card(61, -5, "Older card", description="EX-1 comes first"), card(62, 5, "Other", description="EX-10 only")]
json.dump({"truncated": False, "groups": [{"tasks": cards}]}, open(f"{root}/cards.json", "w"))
PY
python3 -I "$TMP/world.py" "$TMP"

OUT=$("$ESCAPE" scan 30 --cards "$TMP/cards.json" 2>"$TMP/err"); eq "a clean scan exits 0" "$?" "0"
eq "a clean scan says nothing on stderr" "$(cat "$TMP/err")" ""
column() { awk -F'\t' -v mr="$1" -v name="$2" 'NR == 1 { for (i = 1; i <= NF; i++) at[$i] = i; next } $1 == mr { print $at[name] }' "$LEDGER"; }
block() { printf '%s\n' "$OUT" | awk -v mr="$1" '/^web!/ { on = ($1 == mr) } on'; }
eq "the ledger holds each Loop MR once" "$(cut -f1 "$LEDGER" | sort | tr '\n' ' ')" "mr web!1 web!10 web!2 web!3 web!5 "
has "a teammate's note after the verdict is a signal" "$(block 'web!2')" "note:20"
hasnt "a note before the verdict is none" "$OUT" "note:10 "
hasnt "my own note is none" "$OUT" "note:11"
hasnt "a release note is none" "$OUT" "note:12"
hasnt "a system note is none" "$OUT" "note:13"
has "an Epic review that names the card is a signal" "$(block 'web!3')" "epic:500"
hasnt "a longer key is another card" "$OUT" "epic:501"
has "a later card that names the card is a signal" "$(block 'web!1')" "card:EX-60"
hasnt "an older card is none" "$OUT" "card:EX-61"
hasnt "a card that names EX-10 does not name EX-1" "$(block 'web!1')" "card:EX-62"
has "a revert is a signal" "$(block 'web!5')" "revert:9"
has "a cancelled card is a signal" "$(block 'web!5')" "cancelled:EX-4"
eq "the Card link gives the card, not its parent" "$(column 'web!10' cards)" "EX-10"
eq "the risk comes from the card" "$(column 'web!1' risk)" "low"
eq "the risk falls back to the log" "$(column 'web!2' risk)" "high"

"$ESCAPE" judge 'web!2' yes worker "wrong  total" >/dev/null
eq "a yes is recorded" "$(column 'web!2' result) $(column 'web!2' gate) $(column 'web!2' note)" "yes worker wrong total"
"$ESCAPE" judge 'web!1' no "EX-60 is a new wish" >/dev/null
"$ESCAPE" judge 'web!3' yes nobody "x" >/dev/null 2>&1; eq "an unknown gate is refused" "$?" "1"
"$ESCAPE" judge 'web!3' no >/dev/null 2>&1; eq "a judgement needs a reason" "$?" "1"
"$ESCAPE" judge 'web!77' no "x" >/dev/null 2>&1; eq "an unknown MR is refused" "$?" "1"
RATE=$("$ESCAPE" rate)
has "the rate counts the yes" "$RATE" "all         1/5  20%  (4-62%)  3 not judged yet"
has "the rate names the gate" "$RATE" "gate: worker 1"
has "no baseline yet" "$RATE" "baseline: 0 MRs"

OUT=$("$ESCAPE" scan 30 --cards "$TMP/cards.json")
eq "a judged MR is not asked again" "$(block 'web!1')$(block 'web!2')" ""
eq "a second scan keeps the judgement" "$(column 'web!2' result)" "yes"
python3 -I "$TMP/world.py" "$TMP" later
OUT=$("$ESCAPE" scan 30 --cards "$TMP/cards.json")
has "a later signal asks again after a no" "$(block 'web!1')" "note:19"
hasnt "the judged signal stays judged" "$(block 'web!1')" "card:EX-60"

awk -F'\t' -v OFS='\t' '$1 == "web!3" { $6 = "baseline" } { print }' "$LEDGER" > "$TMP/ledger" && mv "$TMP/ledger" "$LEDGER"
OUT=$("$ESCAPE" scan 30 --cards "$TMP/cards.json")
eq "a baseline row is never asked about" "$(block 'web!3')" ""
"$ESCAPE" judge 'web!3' no "x" >/dev/null 2>&1; eq "a baseline row is never changed" "$?" "1"
has "the baseline has its own rate" "$("$ESCAPE" rate)" "baseline: 1 MRs"

rm "$TMP/answers/projects_team_2Fweb_merge_requests_2_notes_sort_asc"
"$ESCAPE" scan 30 --cards "$TMP/cards.json" >/dev/null 2>"$TMP/err"; eq "an unread MR exits 1" "$?" "1"
has "an unread MR is named" "$(cat "$TMP/err")" "merge_requests/2/notes"
sed -i.bak 's/"truncated": false/"truncated": true/' "$TMP/cards.json"
"$ESCAPE" scan 30 --cards "$TMP/cards.json" >/dev/null 2>"$TMP/err"; eq "a cut card file is refused" "$?" "1"
has "a cut card file says why" "$(cat "$TMP/err")" "cut off"
"$ESCAPE" scan 30 >/dev/null 2>&1; eq "a scan without cards is a usage error" "$?" "2"

cat > "$TMP/fake/glab" <<GLAB
#!/bin/bash
[ -f "$TMP/asked" ] && { echo '{"username": "me"}'; exit 0; }
touch "$TMP/asked"; echo "glab: HTTP 429" >&2; exit 1
GLAB
eq "a rate limit is waited out" "$(python3 -I -B -c 'import sys
sys.path.insert(0, sys.argv[1])
import gitlab
gitlab.RETRY_PAUSES = (0, 0)
print(gitlab.glab("git.example.com", "user")["username"])' "$MODULES")" "me"
eq "a tracker id gives its creation time" "$(python3 -I -B -c 'import sys
sys.path.insert(0, sys.argv[1])
import cards
print(cards.created_at({"id": "ckzzzzzzz0000example"}).year)' "$MODULES")" "2022"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
