#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" LOOP_ORCA="$TMP/orca" AGENTS="$TMP/agents"
unset LOOP_STALL_MINUTES LOOP_REVIEW_MINUTES LOOP_VERIFY_MINUTES

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
code() { "$@" >/dev/null 2>&1; echo $?; }

mkdir -p "$LOOP_DIR/bin" "$LOOP_DIR/state/tickets" "$LOOP_DIR/designs" "$LOOP_DIR/specs"
for script in loop-state loop-spec loop-orca loop-stalled; do ln -s "$REPO/loop/bin/$script" "$LOOP_DIR/bin/$script"; done
STALLED="$LOOP_DIR/bin/loop-stalled"
cat > "$LOOP_ORCA" <<'ORCA'
#!/bin/bash
[ -f "$AGENTS" ] || exit 1
cat "$AGENTS"
ORCA
chmod +x "$LOOP_ORCA"

agent() {
  printf '/w\ttab:leaf\t%s\n' "$1" > "$LOOP_DIR/state/orca-terminals.tsv"
  python3 -I -c 'import json, sys, time
at = int((time.time() - 60 * int(sys.argv[2])) * 1000)
print(json.dumps({"ok": True, "result": {"agents": [{"paneKey": "tab:leaf", "state": sys.argv[1], "updatedAt": at}]}}))' "$2" "$3" > "$AGENTS"
}
no_agent() { echo '{"ok": true, "result": {"agents": []}}' > "$AGENTS"; }
ticket() { printf 'status=%s\nrepo=api\n' "$2" > "$LOOP_DIR/state/tickets/$1"; }
reset() {
  rm -rf "$LOOP_DIR/state" "$LOOP_DIR/designs" "$LOOP_DIR/specs"
  mkdir -p "$LOOP_DIR/state/tickets" "$LOOP_DIR/designs" "$LOOP_DIR/specs"
  no_agent
}
design() { mkdir -p "$LOOP_DIR/designs/$1"; printf 'repo=api\nrisk=low\n' > "$LOOP_DIR/designs/$1/meta"; }
kinds() { "$STALLED" | cut -d' ' -f1,2; }

reset
eq "nothing to say with no tasks" "$("$STALLED")" ""
eq "nothing new to check" "$(code "$STALLED" --check)" "1"

ticket EX-1 working
eq "a working task with no session" "$(kinds)" "EX-1 session-stopped"
agent "loop EX-1" working 300
eq "a session at work is left alone" "$(kinds)" ""
agent "loop EX-1" done 5
eq "a session that just stopped is left alone" "$(kinds)" ""
agent "loop EX-1" done 45
eq "a session that stopped long ago" "$(kinds)" "EX-1 session-stopped"
agent "loop EX-1" waiting 45
eq "a session that waits for an answer" "$(kinds)" "EX-1 session-waits"
agent "loop EX-11" working 1
eq "another task's session does not count" "$(kinds)" "EX-1 session-stopped"

reset; design EX-2; mkdir "$LOOP_DIR/designs/EX-2/.designing"
eq "a claimed design with no session" "$(kinds)" "EX-2 session-stopped"
touch -t 202601010000 "$LOOP_DIR/designs/EX-2/.designing"
eq "a claimed design whose claim went stale" "$(kinds)" "EX-2 session-stopped"
agent "design EX-2" working 1
eq "a Designer at work is left alone" "$(kinds)" ""

reset; design EX-3; printf 'status: proposed\n' > "$LOOP_DIR/designs/EX-3/spec.md"
eq "a fresh design is left alone" "$(kinds)" ""
touch -t 202601010000 "$LOOP_DIR/designs/EX-3/spec.md"
eq "a design that waits for review" "$(kinds)" "EX-3 design-waits"

touch "$LOOP_DIR/designs/EX-3/.to-check"
eq "a design in checking does not wait for the owner" "$(kinds)" ""
mkdir "$LOOP_DIR/designs/EX-3/.checking"
eq "a claimed check with no session" "$(kinds)" "EX-3 session-stopped"
agent "check EX-3" working 1
eq "a check at work is left alone" "$(kinds)" ""

reset; design EX-4; echo why > "$LOOP_DIR/designs/EX-4/blocked.md"; ticket EX-5 blocked
eq "blocked designs and blocked tasks" "$(kinds | sort)" "$(printf 'EX-4 blocked\nEX-5 blocked')"

reset; ticket EX-6 mr-open; ticket EX-7 merged
eq "a fresh MR is left alone" "$(kinds)" ""
touch -t 202601010000 "$LOOP_DIR/state/tickets/EX-6" "$LOOP_DIR/state/tickets/EX-7"
eq "an MR that waits for verify, never a merged one" "$(kinds)" "EX-6 mr-waits"

eq "--check sees the new line" "$(code "$STALLED" --check)" "0"
eq "--check marks nothing" "$(code "$STALLED" --check)" "0"
eq "--report prints the new line" "$("$STALLED" --report | cut -d' ' -f1,2)" "EX-6 mr-waits"
eq "--report is silent the second time" "$("$STALLED" --report)" ""
eq "--check is silent after a report" "$(code "$STALLED" --check)" "1"
sed -i.bak 's/^[0-9-]*/2026-01-01/' "$LOOP_DIR/state/stalled-seen"
eq "it reminds again on another day" "$(code "$STALLED" --check)" "0"

at() { LOOP_NOW="$1" LOOP_REVIEW_WINDOWS="11:30 16:30" "$STALLED" "${@:2}"; }
asked() { at "$1" --check >/dev/null 2>&1; echo $?; }
names() { at "$1" --report | cut -d' ' -f1,2 | tr '\n' ' '; }
fresh_queue() { reset; design EX-30; printf 'status: proposed\n' > "$LOOP_DIR/designs/EX-30/spec.md"; ticket EX-31 mr-open; ticket EX-32 working; agent "loop EX-32" working 1; }
fresh_queue
eq "before a window the queue is silent" "$(asked 11:29)" "1"
eq "at a window the queue speaks" "$(asked 11:30)" "0"
eq "a window lists everything that waits, however fresh" "$(names 11:45)" "EX-31 mr-waits EX-30 design-waits "
eq "one window speaks once" "$(asked 11:50)" "1"
eq "a window lists again what an earlier one listed" "$(names 16:31)" "EX-31 mr-waits EX-30 design-waits "
fresh_queue
eq "a window nobody opened closes after an hour" "$(asked 12:31)" "1"
fresh_queue; ticket EX-33 blocked
eq "a block waits while other work goes on" "$(asked 10:00)" "1"
eq "and is in the window's list" "$(names 11:30)" "EX-31 mr-waits EX-33 blocked EX-30 design-waits "
no_agent
eq "nothing at work and a task that stopped is told at once, without what a window told" "$(names 14:00)" "EX-32 session-stopped "
eq "and only once a day" "$(asked 14:30)" "1"
reset; design EX-34; printf 'status: proposed\n' > "$LOOP_DIR/designs/EX-34/spec.md"; touch -t 202601010000 "$LOOP_DIR/designs/EX-34/spec.md"
eq "a design that waits is never urgent" "$(asked 14:00)" "1"
reset; ticket EX-35 blocked
eq "the last task blocked is urgent" "$(asked 14:00)" "0"
reset; ticket EX-36 blocked; design EX-37; mkdir "$LOOP_DIR/designs/EX-37/.designing"; agent "design EX-37" working 1
eq "a Designer at work is work" "$(asked 14:00)" "1"
fresh_queue; touch -t 202601010000 "$LOOP_DIR/state/tickets/EX-31"
eq "with no windows set nothing changes" "$(code "$STALLED" --check)" "0"
eq "the plain list ignores windows" "$(at 10:00 | cut -d' ' -f1,2)" "EX-31 mr-waits"
reset; ticket EX-38 working; agent "loop EX-38" waiting 10
eq "a window lists a session that has just begun to wait" "$(names 11:30)" "EX-38 session-waits "
reset; ticket EX-39 mr-open
eq "windows may be parted by a comma" "$(LOOP_NOW=16:30 LOOP_REVIEW_WINDOWS="11:30,16:30" code "$STALLED" --check)" "0"
eq "a window that is no time is an error, not silence" "$(LOOP_NOW=11:30 LOOP_REVIEW_WINDOWS="11.30" code "$STALLED" --check)" "2"
fresh_queue; touch -t 202601010000 "$LOOP_DIR/state/tickets/EX-31"
echo 'LOOP_REVIEW_WINDOWS="08:00"' > "$LOOP_DIR/config.sh"
eq "the windows come from the config" "$(LOOP_NOW=10:00 code "$STALLED" --check)" "1"
rm "$LOOP_DIR/config.sh"

days_ago() { python3 -I -c 'import os, sys, time
when = time.time() - 86400 * float(sys.argv[2])
open(sys.argv[1], "a").close(); os.utime(sys.argv[1], (when, when))' "$1" "$2"; }
proposal() { mkdir -p "$LOOP_DIR/state/learn/proposals"; printf '{"id": "%s", "status": "%s", "created": %s}' "$1" "$2" "$(($(date +%s) - 86400 * $3))" > "$LOOP_DIR/state/learn/proposals/$1.json"; }
reset; rm -rf "$LOOP_DIR/reflect"
eq "a machine that never learned says nothing" "$(kinds)" ""
mkdir -p "$LOOP_DIR/reflect"; echo "no choices yet" > "$LOOP_DIR/reflect/2026-W01.md"; days_ago "$LOOP_DIR/reflect/2026-W01.md" 1
eq "a fresh weekly report is left alone" "$(kinds)" ""
days_ago "$LOOP_DIR/reflect/2026-W01.md" 9
eq "no weekly run since the last report" "$(kinds)" "learn learn-overdue"
mkdir -p "$LOOP_DIR/state/learn"; days_ago "$LOOP_DIR/state/learn/last-run" 2
eq "a weekly run in time is left alone" "$(kinds)" ""
days_ago "$LOOP_DIR/state/learn/last-run" 9
eq "a weekly run that did not come" "$(kinds)" "learn learn-overdue"
days_ago "$LOOP_DIR/state/learn/last-run" 2; echo "claude gave no answer" > "$LOOP_DIR/state/learn/last-error"
eq "a weekly run that failed" "$(kinds)" "learn learn-failed"
rm "$LOOP_DIR/state/learn/last-error"
proposal aaaaaaaa pending 1; eq "a fresh proposal is left alone" "$(kinds)" ""
echo "{" > "$LOOP_DIR/state/learn/proposals/eeeeeeee.json"; ticket EX-9 blocked
eq "a broken proposal hides no other line" "$(kinds | sort | tr '\n' " ")" "EX-9 blocked learn learn-broken "
rm "$LOOP_DIR/state/learn/proposals/eeeeeeee.json" "$LOOP_DIR/state/tickets/EX-9"
proposal bbbbbbbb pending 5; proposal cccccccc approved 50
eq "a proposal that waits too long, never a decided one" "$("$STALLED")" "learn learn-waits 2 proposals wait, the oldest for 5 days"
printf '## Owner choices\n_(pending)_\n' > "$LOOP_DIR/reflect/2026-W01.md"; days_ago "$LOOP_DIR/reflect/2026-W01.md" 9; rm -r "$LOOP_DIR/state/learn/proposals"
eq "a report whose choices still wait" "$("$STALLED")" "learn report-waits 2026-W01 has waited 9 days for choices"
rm -rf "$LOOP_DIR/reflect"

reset; ticket EX-8 working; rm -f "$AGENTS"
eq "no answer from Orca is an error, not silence" "$(code "$STALLED")" "2"
eq "--check fails on it too" "$(code "$STALLED" --check)" "2"
eq "an unknown flag is refused" "$(code "$STALLED" --what)" "2"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
