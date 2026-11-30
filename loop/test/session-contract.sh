#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
CONTRACT="$REPO/loop/test/contract"
BACKEND="${1:-pty}"

PASS=0 FAIL=0 SKIP=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL [$BACKEND]: $1"; [ -z "${CONTRACT_STOP_AT_FIRST:-}" ] || exit 1; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
skip() { SKIP=$((SKIP + 1)); echo "NOT PROVEN [$BACKEND]: $1"; }
yes_()  { local label="$1"; shift; "$@" >/dev/null 2>&1 && ok || fail "$label"; }
no()   { local label="$1"; shift; "$@" >/dev/null 2>&1 && fail "$label" || ok; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/lc.XXXXXX")
export LOOP_DIR="$TMP/l" CLAUDE_CONFIG_DIR="$TMP/bin/config" LOOP_TERMINAL="$BACKEND" LOOP_TERMINAL_WAIT=20
export PATH="$TMP/bin:$PATH" CLAUDECODE=1 CLAUDE_CODE_PROBE=1 ORCA_PROBE=1 STRAY_PROBE=1
[ "$BACKEND" = orca ] || export LOOP_ORCA="$TMP/no-orca"
mkdir -p "$LOOP_DIR/state" "$TMP/bin" "$CLAUDE_CONFIG_DIR"
cp "$CONTRACT/claude" "$TMP/bin/claude"
if [ "$BACKEND" = pty ]; then
  export LOOP_TERMINAL_ADAPTERS="$CONTRACT" HOME="$TMP/home" SHELL="$(command -v zsh || command -v bash)"
  mkdir -p "$HOME"
  for rc in .zshrc .bash_profile; do echo 'export RC_PROBE=1' > "$HOME/$rc"; done
fi
. "$CONTRACT/drivers.sh"
refuse_to_run && { echo "[$BACKEND] refused: it would disturb a terminal that is already open"; exit 2; }
DOOR="$REPO/loop/bin/loop-orca"
SPACE="$TMP/งาน ทดสอบ 1"

finish() {
  local pid
  for pid in $(ls "$CLAUDE_CONFIG_DIR/started" 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
  quit_terminal >/dev/null 2>&1
  kill $(cat "$TMP/decoy.pid" 2>/dev/null) ${stranger:-} 2>/dev/null
  rm -rf "$TMP"
}
trap finish EXIT

launch() {
  local name="$1" folder="$2" how="${3:---session-id}" session="${4:-$(python3 -I -c 'import uuid; print(uuid.uuid4())')}" script="$TMP/launch $(printf %s "$1" | cksum | cut -d" " -f1).sh"
  mkdir -p "$folder"
  printf '#!/bin/bash\ncd %q || exit 1\nexec %q %s %s -n %q\n' "$folder" "$TMP/bin/claude" "$how" "$session" "$name" > "$script"
  "$DOOR" launch "$name" "$folder" "$script"
}
started() { python3 -I -c 'import glob, json, sys
rows = [json.load(open(p)) for p in glob.glob(sys.argv[1] + "/started/*")]
rows = sorted((r for r in rows if r["name"] == sys.argv[2]), key=lambda r: r["startedAt"])
print(rows[-1][sys.argv[3]] if rows else "")' "$CLAUDE_CONFIG_DIR" "$1" "$2"; }
pid_of() { started "$1" pid; }
running() { case "$(ps -o stat= -p "$1" 2>/dev/null)" in ""|Z*) return 1 ;; esac; }
within() { local seconds="$1" tick; shift; for tick in $(seq 1 $((seconds * 10))); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done; return 1; }
stopped() { ! running "$1"; }
alive() { "$DOOR" alive "$1" > /dev/null 2>&1; }
dead() { ! alive "$1"; }
state_is() { case "$("$DOOR" agent "$1" 2>/dev/null)" in "$2"*) return 0 ;; esac; return 1; }
want() { printf '%s' "$2" > "$CLAUDE_CONFIG_DIR/wanted-$(pid_of "$1")"; }
copies() { python3 -I -c 'import glob, json, os, sys
def alive(pid):
    try: os.kill(pid, 0)
    except OSError: return False
    return True
print(sum(r["name"] == sys.argv[2] and alive(r["pid"]) for r in (json.load(open(p)) for p in glob.glob(sys.argv[1] + "/started/*"))))' "$CLAUDE_CONFIG_DIR" "$1"; }

A="loop ทดสอบ-1" B="loop ทดสอบ-2" C="design ทดสอบ-3"
yes_ "up answers" "$DOOR" up
no "a folder never launched is not alive" "$DOOR" alive "$SPACE/a"
eq "a name never launched has no agent" "$("$DOOR" agent "$A" 2>/dev/null)" "none"

launch "$A" "$SPACE/a" & launch "$B" "$SPACE/b" & launch "$C" "$SPACE/c" & wait
for name in "$A" "$B" "$C"; do within 20 test -n "$(pid_of "$name")"; done
for name in "$A" "$B" "$C"; do yes_ "$name runs" running "$(pid_of "$name")"; done
eq "a folder with Thai and spaces is the session's folder" "$(started "$A" cwd)" "$(cd "$SPACE/a" && pwd -P)"
eq "no variable of the caller's session leaks in" "$(started "$A" leaked)" "[]"
[ "$BACKEND" != pty ] || eq "the owner's shell settings reach the session" "$(started "$A" rc)" "1"
for folder in a b c; do yes_ "$folder is alive" within 10 alive "$SPACE/$folder"; done
eq "alive prints one number" "$("$DOOR" alive "$SPACE/a" | grep -cE '^[0-9]{13}$')" "1"
no "another folder with the same start of its name is not alive" "$DOOR" alive "$SPACE/a2"

yes_ "a busy session is working" within 10 state_is "$A" "working 0"
want "$A" waiting; yes_ "a session that asks is waiting" within 10 state_is "$A" "waiting 0"
want "$A" idle; yes_ "a finished turn is done" within 10 state_is "$A" "done 0"
before=$("$DOOR" alive "$SPACE/a"); sleep 1; want "$A" busy; within 10 state_is "$A" working
[ "$("$DOOR" alive "$SPACE/a")" -gt "$before" ] && ok || fail "a change moves the update time forward"
yes_ "board sees the session and its state" within 10 bash -c '"$1" sessions | python3 -I -c "import json, sys; a = json.load(sys.stdin)[\"result\"][\"agents\"]; sys.exit(0 if any(x[\"title\"].startswith(sys.argv[1]) and x[\"state\"] == \"working\" for x in a) else 1)" "$2"' _ "$DOOR" "$A"

yes_ "mark answers" "$DOOR" mark "$SPACE/a" "รอ verify"
if titles_work; then
  yes_ "a mark shows on the tab" within 10 shows "$A · รอ verify" "$(pid_of "$A")"
  no "a mark leaves the other tab alone" shows "$B · รอ verify" "$(pid_of "$B")"
else
  skip "a mark shows on the tab"
fi

decoy; DECOY_PID=$(cat "$TMP/decoy.pid" 2>/dev/null)
p=$(pid_of "$C"); "$DOOR" close "$SPACE/c"
yes_ "close stops the session" within 10 stopped "$p"
yes_ "close lets the session clean up first" test -f "$CLAUDE_CONFIG_DIR/left-$p"
no "a closed folder is not alive" "$DOOR" alive "$SPACE/c"
[ "$BACKEND" = orca ] || eq "a closed folder leaves no record" "$(recorded "$SPACE/c")" "0"
eq "close leaves no dead tab" "$(dead_tabs)" "0"
eq "a closed session has no agent" "$("$DOOR" agent "$C")" "none"
yes_ "close leaves the other sessions" running "$(pid_of "$A")"
yes_ "close leaves the other sessions (2)" running "$(pid_of "$B")"
"$DOOR" close "$SPACE/never"; yes_ "closing an unknown folder stops nothing" running "$(pid_of "$A")"
if [ -n "$DECOY_PID" ]; then yes_ "a tab the Loop did not open stays" running "$DECOY_PID"; else skip "a tab the Loop did not open stays"; fi

p=$(pid_of "$B"); session=$(started "$B" sessionId); kill -9 "$p"
yes_ "a session killed with -9 is not alive" within 10 dead "$SPACE/b"
yes_ "a session killed with -9 has no agent" within 10 state_is "$B" none
yes_ "it opens again" launch "$B" "$SPACE/b" --resume "$session"
yes_ "the session comes back" within 20 alive "$SPACE/b"
eq "it comes back under its session id" "$(started "$B" sessionId) $(started "$B" how)" "$session --resume"
eq "it runs once" "$(copies "$B")" "1"
eq "the killed session left no dead tab" "$(dead_tabs)" "0"
if [ "$BACKEND" = orca ]; then skip "a session that runs is not opened twice"; else
  no "a session that runs is not opened twice" launch "$B" "$SPACE/b" --resume "$session"
  eq "it still runs once" "$(copies "$B")" "1"
fi

if can_close_tab; then
  p=$(pid_of "$B"); close_tab "$p"
  yes_ "closing the tab by hand stops the session" within 10 stopped "$p"
  yes_ "a tab closed by hand is not alive" within 10 dead "$SPACE/b"
  yes_ "the other tab stays" running "$(pid_of "$A")"
else
  skip "closing the tab by hand stops the session"
fi

if can_kill_terminal; then
  launch "$B" "$SPACE/b"; within 20 alive "$SPACE/b"
  pa=$(pid_of "$A") pb=$(pid_of "$B"); kill_terminal
  yes_ "kill -9 of the terminal stops its sessions" within 10 stopped "$pa"
  yes_ "kill -9 of the terminal stops its sessions (2)" within 10 stopped "$pb"
  yes_ "none of them is alive" within 10 dead "$SPACE/a"
  yes_ "a session opens again after the terminal died" launch "$A" "$SPACE/a" --resume "$(started "$A" sessionId)"
  yes_ "it is alive" within 20 alive "$SPACE/a"
else
  skip "kill -9 of the terminal"
fi

if [ "$BACKEND" != orca ]; then
  yes_ "a session opened here is alive after a switch to Orca" env LOOP_TERMINAL=orca "$DOOR" alive "$SPACE/a"
  p=$(pid_of "$A"); LOOP_TERMINAL=orca "$DOOR" close "$SPACE/a"
  yes_ "and closes after the switch" within 10 stopped "$p"
  no "and is gone for the first terminal too" "$DOOR" alive "$SPACE/a"

  touch "$CLAUDE_CONFIG_DIR/unregistered"; launch "$C" "$SPACE/c"
  yes_ "a session claude does not list yet is alive" within 10 alive "$SPACE/c"
  yes_ "a session stuck before its first screen counts as waiting" within 10 env LOOP_START_GRACE=0 bash -c '[ "$("$1" agent "$2" | cut -d" " -f1)" = waiting ]' _ "$DOOR" "$C"
  rm "$CLAUDE_CONFIG_DIR/unregistered"; "$DOOR" close "$SPACE/c"

  launch "$C" "$SPACE/c"; within 20 alive "$SPACE/c"
  touch "$CLAUDE_CONFIG_DIR/agents-broken"
  no "no answer from claude is an error, not silence" "$DOOR" agent "$C"
  no "nor an empty board" "$DOOR" sessions
  yes_ "a process that runs is alive without that answer" alive "$SPACE/c"
  rm "$CLAUDE_CONFIG_DIR/agents-broken"
  p=$(pid_of "$C"); kill -9 "$p"; within 10 stopped "$p"
  sleep 2; sleep 300 > /dev/null 2>&1 & stranger=$!; reuse_pid "$stranger"
  no "a reused process id is not a live session" "$DOOR" alive "$SPACE/c"
  "$DOOR" close "$SPACE/c"; yes_ "close does not kill a reused process id" running "$stranger"
  kill "$stranger" 2>/dev/null
fi

if [ "$BACKEND" != orca ]; then
  printf '#!/bin/bash\nexit 3\n' > "$TMP/quitter.sh"; mkdir -p "$SPACE/q"
  no "a session that stops at once is no launch" "$DOOR" launch quitter "$SPACE/q" "$TMP/quitter.sh"
  eq "and leaves no record" "$(recorded "$SPACE/q")" "0"
  no "a folder that holds a line break is refused" launch "breaker" "$SPACE/x
y"
  ln -s 999999 "$TABS/.launch-$(printf %s "lone" | cksum | cut -d' ' -f1)"
  yes_ "a lock whose owner died does not hold" launch "lone" "$SPACE/lone"; "$DOOR" close "$SPACE/lone"
fi

if [ "$BACKEND" = pty ]; then
  touch "$TABS/pty/fail-after-open"
  no "an adapter that breaks after its tab opened fails the launch" launch "half" "$SPACE/half"
  sleep 1; eq "and nothing runs unseen" "$(copies half)" "0"
  rm "$TABS/pty/fail-after-open"; launch "half" "$SPACE/half"
  eq "a retry runs once" "$(copies half)" "1"; "$DOOR" close "$SPACE/half"
  touch "$TABS/pty/slow"; launch "slow" "$SPACE/slow" 2>/dev/null & opening=$!; sleep 1.5; "$DOOR" close "$SPACE/slow"; wait "$opening"; rm "$TABS/pty/slow"
  sleep 1; eq "a close during the launch is not lost" "$(copies slow)" "0"

  launch "left" "$SPACE/left"; kill -9 "$(pid_of left)"; sleep 1
  printf '%s\ttab:leaf\tloop in-orca\n' "$SPACE/in-orca" > "$LOOP_DIR/state/orca-terminals.tsv"
  export LOOP_ORCA="$CONTRACT/one-agent-orca"
  eq "a dead record changes nothing for Orca" "$(LOOP_TERMINAL=orca "$DOOR" sessions)" "$("$LOOP_ORCA" agent list)"
  launch "left" "$SPACE/left"
  eq "with both, each session is listed once" "$(LOOP_TERMINAL=orca "$DOOR" sessions | grep -o '"title"' | grep -c .)" "2"
  touch "$CLAUDE_CONFIG_DIR/agents-broken"
  case "$(LOOP_TERMINAL=orca "$DOOR" agent "loop in-orca")" in "working "*) ok ;; *) fail "Orca answers for its own session when claude does not" ;; esac
  yes_ "a session of Orca is not called dead when claude gives no answer" "$DOOR" alive "$SPACE/in-orca"
  rm "$CLAUDE_CONFIG_DIR/agents-broken"; export LOOP_ORCA="$TMP/no-orca"
  yes_ "an old record of Orca does not fail a close for ever" "$DOOR" close "$SPACE/in-orca"
  "$DOOR" close "$SPACE/left"
fi

if can_hide_gui; then
  hide_gui; message=$(launch "$B" "$SPACE/b" 2>&1) && fail "a launch without a screen fails" || ok
  [ -n "$message" ] && ok || fail "it says why"
  no "nothing runs unseen" "$DOOR" alive "$SPACE/b"
  no "up fails without a screen" "$DOOR" up
  show_gui
else
  skip "no screen"
fi

echo "[$BACKEND] pass $PASS fail $FAIL not-proven $SKIP"
[ "$FAIL" -eq 0 ]
