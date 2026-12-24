#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop"
WHY="$REPO/loop/bin/loop-why"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$LOOP_DIR/state/tickets" "$LOOP_DIR/specs" "$LOOP_DIR/designs" "$LOOP_DIR/logs"
ln -s "$REPO/loop/bin/loop-spec" "$LOOP_DIR/bin/loop-spec"
echo "web-app /x staging repo:web-app" > "$LOOP_DIR/repos"
cat > "$LOOP_DIR/workspace.md" <<'MD'
| Space | Product | Pick from | Working | MR open | After merge |
|---|---|---|---|---|---|
| EX | app | Ready | In Progress | In Review | Done |
| VX | voice | Todo | In Progress | In Review | On Dev |

## AI-SDLC spaces

### VX

- Ready label: `ready-for-agent`. Only a person adds it.
- Parked label: `agent-parked`. The Loop adds it.

## Labels
MD
printf 'at=2026-01-02 10:00\nwip=0\nwip_cap=3\nmerge_back=0\nrelease_repo=web-app\nmax_workers=2\nmax_designers=1\nwip_unknown=\n' > "$LOOP_DIR/state/round"

card()   { printf '%s\n' "$1" > "$LOOP_DIR/state/cards"; }
ticket() { printf 'status=%s\nrepo=web-app\n' "$2" > "$LOOP_DIR/state/tickets/$1"; }
ready()  { printf 'status: ready\n' > "$LOOP_DIR/specs/$1.md"; }
design() { mkdir -p "$LOOP_DIR/designs/$1"; printf 'repo=web-app\nrisk=low\n' > "$LOOP_DIR/designs/$1/meta"; printf 'status: proposed\n' > "$LOOP_DIR/designs/$1/spec.md"; echo d > "$LOOP_DIR/designs/$1/design.md"; }
why()    { "$WHY" "$@" 2>&1; }

"$WHY" >/dev/null 2>&1 && fail "no cards yet is an error" || ok
"$WHY" --changed >/dev/null 2>&1 && ok || fail "no cards yet is quiet for the runner"

card 'EX-1|Ready|6.50|agent|web-app|||'
has "another sprint" "$(why)" "EX-1 ไม่อยู่ใน sprint ที่รันอยู่ | คุณ"
card 'EX-1|Triage|in|||||'
has "Triage status" "$(why)" "ยังอยู่สถานะ Triage | คุณ"
card 'EX-1|In Progress|in|agent|web-app|||'
has "another agent" "$(why)" "มีคนหรือ agent อื่นทำอยู่"
card 'EX-1|Ready|in|agent|web-app|||EX-2,EX-3'
has "open sub-tasks" "$(why)" "มี sub-task ที่ยังเปิด | Loop | ดูที่ EX-2,EX-3"
card 'EX-1|Ready|in|human|web-app|needs:human||'
has "an open question" "$(why)" "มีคำถามค้างในการ์ด | คนที่ถูกถาม"
card 'VX-1|Todo|in|agent|web-app|agent-parked||'
has "a parked card" "$(why)" "มีคำถามค้างในการ์ด"
card 'VX-1|Todo|in|agent|web-app|risk:low||'
has "the ready label is missing" "$(why)" "ขาด label ready-for-agent | คุณ | ใส่ ready-for-agent"
card 'EX-1|Ready|in||web-app|||'
has "no route yet" "$(why)" "triage ยังไม่จัด route | Loop"
card 'EX-1|Ready|in|agent|web-app|part-of:EX-9||'
has "a part waits for its parent" "$(why)" "รอ part จาก EX-9 | คุณ"
card 'EX-1|Ready|in|agent|other|||'
has "an unknown repo" "$(why)" "repo ไม่อยู่ในรายการของ Loop"
card 'ZZ-1|Ready|in|agent|web-app|||'
has "an unknown space says unknown" "$(why)" "| ไม่รู้ |"

design EX-1
card 'EX-1|Ready|in|agent|web-app|||'
has "a design waits for review" "$(why)" "design รอรีวิว | คุณ | /jk-loop:design-review EX-1"
touch "$LOOP_DIR/designs/EX-1/.to-check"
has "a design in checking waits for the Loop" "$(why)" "session รีวิว design กำลังตรวจ | Loop"
rm "$LOOP_DIR/designs/EX-1/.to-check"
ready EX-1
has "nothing holds it" "$(why)" "พร้อมแล้ว รอช่องว่างหรือรอบถัดไป | Loop"

card "$(printf 'EX-1|Ready|in|agent|web-app||EX-2|\nEX-2|In Review|in|agent|web-app|||')"
ticket EX-2 mr-open
has "a blocker names who can act on it" "$(why EX-1)" "รอ EX-2 (รอ verify MR) | คุณ | /jk-loop:merge-approved EX-2"
echo rota=yes >> "$LOOP_DIR/state/tickets/EX-2"
has "the merge rota acts" "$(why EX-1)" "รอ EX-2 (รอเวร merge) | เวร merge"
ticket EX-2 merged
has "a merged blocker holds nothing" "$(why EX-1)" "พร้อมแล้ว"
card "$(printf 'EX-1|Ready|in|agent|web-app||EX-5|\nEX-5|Ready|in|agent|web-app||EX-1|')"
ready EX-5
has "blockers in a circle" "$(why EX-1)" "blocker วนกัน"
card 'EX-1|Ready|in|agent|web-app||EX-8|'
has "a blocker nobody read says unknown" "$(why)" "รอ EX-8 | ไม่รู้"
card 'EX-1|Ready|in|agent|web-app||?|'
has "blockers that were not read say unknown" "$(why)" "ไม่รู้ว่าติด blocker ไหม | ไม่รู้"

card 'EX-1|Ready|in|agent|web-app|||'
printf '## 09:00 worker FAILED — EX-1: old\n## 10:01 worker skipped — EX-1: no free Worker slot\n' > "$LOOP_DIR/logs/2026-01-02.md"
has "the last round's reason is shown" "$(why)" "no free Worker slot"
printf '## 09:00 worker FAILED — EX-1: old\n' > "$LOOP_DIR/logs/2026-01-02.md"
has "an older round's reason is not" "$(why)" "พร้อมแล้ว"
touch "$LOOP_DIR/state/paused"
has "a paused Loop" "$(why)" "Loop หยุดพักอยู่ | คุณ"
rm "$LOOP_DIR/state/paused"

for pair in "working:Worker กำลังทำ" "blocked:Worker ติดคำถาม" "ui-review:รอดู UX/UI" "ready-to-ship:รอ push" "merged:merge แล้ว"; do
  ticket EX-1 "${pair%%:*}"
  has "ticket ${pair%%:*}" "$(why)" "${pair#*:}"
done

ticket EX-1 ui-review
rm -f "$LOOP_DIR/state/why-seen"
has "a new reason is told" "$(why --changed)" "EX-1 รอดู UX/UI"
eq "the same reason is not told again" "$(why --changed)" ""
ticket EX-1 mr-open
has "a changed reason is told" "$(why --changed)" "EX-1 รอ verify MR"
ticket EX-1 working
eq "a card that waits for the Loop is not told" "$(why --changed)" ""
ticket EX-1 mr-open
has "a wait that came back is told again" "$(why --changed)" "EX-1 รอ verify MR"
card 'EX-1|Ready|in|human|web-app|needs:human||'
rm "$LOOP_DIR/state/tickets/EX-1"
has "a card with an open question is told" "$(why --changed)" "EX-1 มีคำถามค้างในการ์ด | คนที่ถูกถาม"
eq "the same question is not told again" "$(why --changed)" ""
card 'EX-1|Ready|in|agent|web-app|||'
why --changed >/dev/null
card 'EX-1|Ready|in|human|web-app|needs:human||'
has "a question asked again after an answer is told again" "$(why --changed)" "EX-1 มีคำถามค้างในการ์ด"
card 'EX-9|Ready|6.51|human|web-app|needs:human||'
eq "a question on a card of another sprint is not told" "$(why --changed)" ""
card 'EX-9|Ready|6.51|agent|web-app|||'
eq "a card of another sprint is never told" "$(why --changed)" ""
"$WHY" --bad >/dev/null 2>&1; eq "an unknown flag is a usage error" "$?" "2"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
