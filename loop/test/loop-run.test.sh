#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { grep -qF -- "$3" "$2" 2>/dev/null && ok || fail "$1: '$3' not in $2"; }
lacks() { grep -qF -- "$3" "$2" 2>/dev/null && fail "$1: '$3' found in $2" || ok; }

FAKE_HOME="$TMP/home"
BIN="$FAKE_HOME/.local/bin"
LOOP="$FAKE_HOME/loop"
mkdir -p "$BIN" "$LOOP/bin" "$LOOP/specs" "$FAKE_HOME/.claude/plugins/cache/market/pstack/1.0.0/skills"
for script in loop-run.sh loop-next loop-state loop-spec loop-clean loop-orca loop-why loop-epic; do ln -s "$REPO/loop/bin/$script" "$LOOP/bin/$script"; done
cp "$REPO/loop/config.example.sh" "$LOOP/config.sh"

git init -q --bare "$TMP/origin.git"
git init -q "$TMP/web-app"
git -C "$TMP/web-app" commit -q --allow-empty -m init
git -C "$TMP/web-app" branch -M staging
git -C "$TMP/web-app" remote add origin "$TMP/origin.git"
git -C "$TMP/web-app" push -q origin staging staging:master
git init -q "$TMP/api"
git -C "$TMP/api" commit -q --allow-empty -m init
git -C "$TMP/api" branch -M staging
git -C "$TMP/api" remote add origin "$TMP/origin.git"
printf '%s\n' "web-app $TMP/web-app staging repo:web-app" "api $TMP/api staging repo:api" > "$LOOP/repos"
printf -- '---\ntask: EX-2\nstatus: ready\n---\n' > "$LOOP/specs/EX-2.md"

fake() { printf '#!/bin/bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }
fake osascript 'printf "%s\n" "$*" >> "$HOME/notified"'
fake curl 'exit 0'
fake glab 'case "$1 $2" in
  "mr view") cat "$HOME/glab-view-$3" 2>/dev/null || exit 1 ;;
  "mr list") printf "%s\n" "$*" >> "$HOME/glab-list-calls"; cat "$HOME/glab-list-$(basename "$PWD")" 2>/dev/null || echo "[]" ;;
  "api --hostname") printf "%s\n" "$*" >> "$HOME/glab-api-calls"; cat "$HOME/glab-api" 2>/dev/null || exit 1 ;;
  *) exit 1 ;;
esac'
fake orca 'case "$1 $2" in
  "open "*) echo "{\"ok\": true}" ;;
  "terminal create")
    if [ "$6" = "$(cat "$HOME/unopenable")" ]; then
      echo "{\"ok\": false, \"error\": {\"code\": \"selector_not_found\", \"message\": \"no such worktree\"}}"; exit 1
    fi
    number=$(($(cat "$HOME/terminal-count" 2>/dev/null || echo 0) + 1))
    echo "$number" > "$HOME/terminal-count"
    printf "%s\t%s\t%s\n" "$6" "${4#path:}" "$number" >> "$HOME/terminals.tsv"
    eval "$8" > /dev/null
    echo "{\"ok\": true, \"result\": {\"terminal\": {\"handle\": \"term_$number\", \"paneKey\": \"tab$number:leaf$number\"}}}" ;;
  "terminal list")
    python3 -I -c "import json, sys
rows = [line.rstrip(chr(10)).split(chr(9)) for line in open(sys.argv[1])] if len(sys.argv) > 1 else []
print(json.dumps({\"ok\": True, \"result\": {\"terminals\": [{\"handle\": \"term_\" + r[2], \"tabId\": \"tab\" + r[2], \"leafId\": \"leaf\" + r[2], \"worktreePath\": r[1], \"agentIdentity\": \"claude\"} for r in rows]}}))" $(ls "$HOME/terminals.tsv" 2>/dev/null) ;;
  "terminal close")
    : > "$HOME/terminals.tmp"
    while IFS="$(printf "\t")" read -r title workspace number; do
      if [ "term_$number" = "$4" ]; then echo "$title" >> "$HOME/closed"; continue; fi
      printf "%s\t%s\t%s\n" "$title" "$workspace" "$number" >> "$HOME/terminals.tmp"
    done < "$HOME/terminals.tsv"
    mv "$HOME/terminals.tmp" "$HOME/terminals.tsv"
    echo "{\"ok\": true}" ;;
  "agent list")
    python3 -I -c "import json, sys
rows = [line.rstrip(chr(10)).split(chr(9)) for line in open(sys.argv[1])] if len(sys.argv) > 1 else []
print(json.dumps({\"ok\": True, \"result\": {\"agents\": [{\"kind\": \"terminal\", \"paneKey\": \"tab\" + r[2] + \":leaf\" + r[2], \"updatedAt\": n} for n, r in enumerate(rows)]}}))" $(ls "$HOME/terminals.tsv" 2>/dev/null) ;;
  "terminal rename") printf "%s\t%s\n" "$4" "$6" >> "$HOME/marks"; echo "{\"ok\": true}" ;;
esac'
fake claude 'case "$*" in
  *"/jk-loop:triage"*)
    printf "%s\n" "$*" > "$HOME/triage-prompt.txt"
    if [ -e "$HOME/triage-slow" ] || [ -e "$HOME/count-triages" ]; then
      printf "%s\n" "$*" | grep -E "^(Only task|Worker slots):" | tr "\n" " " >> "$HOME/triages"; echo >> "$HOME/triages"
    fi
    if [ -e "$HOME/triage-slow" ]; then
      touch "$HOME/triaging"; while [ -e "$HOME/triage-slow" ]; do sleep 0.1; done
    fi
    if [ -f "$HOME/triage-out" ]; then cat "$HOME/triage-out"; exit 0; fi
    printf "NOTIFY: picked\nPICK: EX-2 web-app medium\nDESIGN: EX-1 web-app low\nDESIGN: EX-5 web-app low\nDESIGN: OT-1 web-app,api high\nDESIGN: UT-1 api low\nCLOSED: EX-9\n### report\n" ;;
  "--session-id "*|"--resume "*)
    python3 -I -c "import json, sys; print(json.dumps({\"folder\": sys.argv[1], \"argv\": sys.argv[2:]}))" "$PWD" "$@" >> "$HOME/sessions.json"
    [ ! -e "$HOME/sessions-stay" ] || exec sleep 60 ;;
  *) echo "summary" ;;
esac'

run_loop() { HOME="$FAKE_HOME" LOOP_ORCA="$BIN/orca" bash "$LOOP/bin/loop-run.sh"; }
spec() { LOOP_DIR="$LOOP" "$LOOP/bin/loop-spec" "$@"; }
state() { LOOP_NO_NEXT=1 LOOP_DIR="$LOOP" LOOP_ORCA="$BIN/orca" HOME="$FAKE_HOME" "$LOOP/bin/loop-state" "$@"; }
session_field() {
  python3 -I -c 'import json,sys
for line in open(sys.argv[1]):
    session = json.loads(line)
    argv = session["argv"]
    if argv[argv.index("-n") + 1] == sys.argv[2]:
        print({"command": argv[-1], "mode": argv[argv.index("--permission-mode") + 1], "folder": session["folder"],
               "adddir": argv[argv.index("--add-dir") + 1],
               "dirs": " ".join(argv[argv.index("--add-dir") + 1:argv.index("--disallowedTools")]),
               "deny": " ".join(argv[argv.index("--disallowedTools") + 1:argv.index("--")]),
               "how": argv[0], "session": argv[1],
               "model": " ".join(argv[argv.index("--model") + 1:argv.index("--permission-mode")])}[sys.argv[3]])' \
    "$FAKE_HOME/sessions.json" "$1" "$2"
}

printf -- '---\ntask: EX-9\nstatus: ready\n---\n' > "$LOOP/specs/EX-9.md"
printf -- '---\ntask: EX-8\nstatus: ready\n---\n' > "$LOOP/specs/EX-8.md"
state set EX-8 merged repo=web-app

printf '%s' "design UT-1" > "$FAKE_HOME/unopenable"
RECORDS="$LOOP/state/orca-terminals.tsv"
run_loop
LOG=$(ls "$LOOP"/logs/*.md | grep -v launchd | head -n 1)

[ -e "$LOOP/specs/EX-8.md" ] && fail "a merged task's spec is archived at the start of a run" || ok
[ -e "$LOOP/specs/EX-9.md" ] && fail "a task triage reports closed is archived" || ok
[ -f "$LOOP/archive/$(date +%Y-%m)/EX-9/EX-9.md" ] && ok || fail "the closed task's spec is in the archive"
lacks "the report keeps no CLOSED line" "$LOOP/state/last-triage.md" "CLOSED:"
has "the cleanup is logged" "$LOG" "cleanup: archived 1"

has "triage is told the Designer slots of each space" "$FAKE_HOME/triage-prompt.txt" "Designer slots: 1 per space"
has "no space is full before the first design" "$FAKE_HOME/triage-prompt.txt" "Spaces with no free Designer slot: (none)"
has "triage runs on Sonnet medium" "$FAKE_HOME/triage-prompt.txt" "--model sonnet --effort medium"
has "triage is told the ready specs" "$FAKE_HOME/triage-prompt.txt" "EX-2"
has "triage tools use the configured MCP server" "$FAKE_HOME/triage-prompt.txt" "mcp__workspace__query_view"
has "triage can look up the running sprint" "$FAKE_HOME/triage-prompt.txt" "mcp__workspace__list_sprints"
eq "pstack link points at the plugin" "$(readlink "$LOOP/pstack")" "$FAKE_HOME/.claude/plugins/cache/market/pstack/1.0.0"

eq "worker is started for the ready spec" "$(state get EX-2 status)" "working"
eq "worker session runs jk-loop:work" "$(session_field "loop EX-2" command)" "/jk-loop:work EX-2 web-app medium"
eq "worker session asks for no permission" "$(session_field "loop EX-2" mode)" "bypassPermissions"
eq "worker session runs on Sonnet medium" "$(session_field "loop EX-2" model)" "sonnet --effort medium"
eq "worker session opens in a worktree named after its task" "$(session_field "loop EX-2" folder)" "$TMP/web-app/.claude/worktrees/EX-2"
case "$(session_field "loop EX-2" deny)" in *"loop-spec approve"*) ok ;; *) fail "worker may not approve a spec" ;; esac
case "$(session_field "loop EX-2" deny)" in *"Bash(git push:*)"*"Read(**/.env*)"*|*"Read(**/.env*)"*"Bash(git push:*)"*) ok ;; *) fail "worker may not push or read .env" ;; esac
eq "worker session starts under a new session id" "$(session_field "loop EX-2" how)" "--session-id"
eq "the Worker's session id is kept in its state" "$(state get EX-2 session)" "$(session_field "loop EX-2" session)"

case "$(session_field "loop EX-2" deny)" in *"Edit($LOOP/learned/**)"*"loop-learn approve"*"loop-learn revert"*|*"loop-learn approve"*"loop-learn revert"*"Edit(/$LOOP/learned/**)"*) ok ;; *) fail "worker may not approve a lesson" ;; esac
case "$(session_field "loop EX-2" deny)" in *"loop-verdict owner"*) ok ;; *) fail "worker may not speak for the owner" ;; esac
case "$(session_field "loop EX-2" deny)" in *"loop-merge"*) fail "worker may run loop-merge when the owner asks for a merge" ;; *) ok ;; esac
case "$(session_field "design EX-1" deny)" in *"loop-learn approve"*) ok ;; *) fail "designer may not approve a lesson" ;; esac
eq "designer claims the design" "$(spec status EX-1)" "designing"
eq "designer session runs jk-loop:design" "$(session_field "design EX-1" command)" "/jk-loop:design EX-1 web-app low"
eq "designer session asks for no permission" "$(session_field "design EX-1" mode)" "bypassPermissions"
eq "designer session may read the loop folder from the shell" "$(session_field "design EX-1" adddir)" "$LOOP"
eq "a risk:low designer session runs on Sonnet medium" "$(session_field "design EX-1" model)" "sonnet --effort medium"
eq "a risk:high designer session runs on Sonnet medium" "$(session_field "design OT-1" model)" "sonnet --effort medium"
eq "designer session opens in the main checkout" "$(session_field "design EX-1" folder)" "$TMP/web-app"
case "$(session_field "design EX-1" deny)" in *"loop-spec approve"*"git commit"*|*"git commit"*"loop-spec approve"*) ok ;; *) fail "designer may not approve or commit" ;; esac
case "$(session_field "design EX-1" deny)" in *"Edit(/$TMP/web-app/**)"*"Write(/$TMP/web-app/**)"*) ok ;; *) fail "designer may not edit the repo" ;; esac
has "the run is logged" "$LOG" "designer started EX-1 (web-app, risk:low) — Orca session 'design EX-1' (claude --resume "
lacks "the report keeps no DESIGN line" "$LOOP/state/last-triage.md" "DESIGN:"
has "a new Designer opens in a terminal of the Orca workspace" "$FAKE_HOME/terminals.tsv" "design EX-1"$'\t'"$FAKE_HOME/Home"$'\t'
has "a new Worker opens in a terminal of the Orca workspace" "$FAKE_HOME/terminals.tsv" "loop EX-2"$'\t'"$FAKE_HOME/Home"$'\t'
has "the Worker's terminal is recorded for its worktree" "$RECORDS" "$TMP/web-app/.claude/worktrees/EX-2"$'\t'"tab1:leaf1"$'\t'"loop EX-2"
lacks "a session that did not open gets no terminal" "$FAKE_HOME/terminals.tsv" "UT-1"

eq "a second task of the same space waits" "$(spec status EX-5)" "none"
has "the waiting task is logged" "$LOG" "designer skipped — EX-5: no free Designer slot in EX"
eq "another space gets its own Designer" "$(spec status OT-1)" "designing"
eq "a design over several repos opens in the first repo" "$(session_field "design OT-1" folder)" "$TMP/web-app"
eq "a design over several repos keeps every repo key" "$(session_field "design OT-1" command)" "/jk-loop:design OT-1 web-app,api high"
eq "the other repo is a working folder" "$(session_field "design OT-1" dirs)" "$LOOP $TMP/api"
case "$(session_field "design OT-1" deny)" in *"Edit(/$TMP/api/**)"*) ok ;; *) fail "designer may not edit the other repo" ;; esac
for slice_session in "design OT-1" "loop EX-2"; do case "$(session_field "$slice_session" deny)" in *"loop-spec slice"*) ok ;; *) fail "$slice_session may not hand out a slice" ;; esac; done
case "$(session_field "design OT-1" deny)" in *"loop-spec part"*) ok ;; *) fail "designer may not hand out a part" ;; esac

eq "a session that cannot open blocks its design" "$(spec status UT-1)" "blocked"
has "the reason is logged" "$LOG" "designer FAILED — UT-1: could not open a session: loop-orca: Orca could not open a terminal in $TMP/api: no such worktree"

run_loop
has "a second run names the full spaces" "$FAKE_HOME/triage-prompt.txt" "Spaces with no free Designer slot: EX OT"
has "a second run lists the design" "$FAKE_HOME/triage-prompt.txt" "- EX-1 designing repo=web-app risk=low"
has "a busy Designer is not doubled" "$LOG" "designer skipped — EX-1: no free Designer slot in EX"
eq "one designer session only" "$(grep -c '"design EX-1"' "$FAKE_HOME/sessions.json")" "1"

eq "a live Worker is not opened twice" "$(grep -c '"loop EX-2"' "$FAKE_HOME/sessions.json")" "1"

grep -v "loop EX-2" "$FAKE_HOME/terminals.tsv" > "$FAKE_HOME/terminals.tmp"; mv "$FAKE_HOME/terminals.tmp" "$FAKE_HOME/terminals.tsv"
run_loop
eq "a Worker whose session is gone is opened again" "$(grep -c '"loop EX-2"' "$FAKE_HOME/sessions.json")" "2"
has "the Worker is resumed under its session id" "$FAKE_HOME/sessions.json" "[\"--resume\", \"$(state get EX-2 session)\""
has "the resume is logged" "$LOG" "worker resumed EX-2"
eq "it is told to go on" "$(session_field "loop EX-2" command | tail -n 1)" "The session was closed before the task ended. Continue the task from where you stopped."
echo "the total is wrong" > "$LOOP/state/owner-test-EX-2.md"
grep -v "loop EX-2" "$FAKE_HOME/terminals.tsv" > "$FAKE_HOME/terminals.tmp"; mv "$FAKE_HOME/terminals.tmp" "$FAKE_HOME/terminals.tsv"
run_loop
case "$(session_field "loop EX-2" command | tail -n 1)" in *"did not pass. Read $LOOP/state/owner-test-EX-2.md"*) ok ;; *) fail "a Worker the owner sent back reads what failed" ;; esac

state set EX-2 mr-open
has "a task's status is shown in the title of its terminal" "$FAKE_HOME/marks" "$(printf 'term_%s\tloop EX-2 · รอ verify' "$(grep "loop EX-2" "$FAKE_HOME/terminals.tsv" | cut -f3)")"
run_loop
[ -d "$TMP/web-app/.claude/worktrees/EX-2" ] && ok || fail "a task's worktree stays after its MR opens"

for task in EX-20 EX-21 EX-22; do printf -- '---\ntask: %s\nstatus: ready\n---\n' "$task" > "$LOOP/specs/$task.md"; done
printf 'NOTIFY: none\nPICK: EX-20 web-app low after=EX-2\nPICK: EX-21 web-app low after=EX-22\nPICK: EX-22 web-app low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
ONLY_TASK=EX-20 LOOP_MAX_WORKERS=3 run_loop
has "the run names its only task to triage" "$FAKE_HOME/triage-prompt.txt" "Only task: EX-20"
has "a task waits for a blocker that is not merged" "$LOG" "worker skipped — EX-20: its blocker EX-2 is not merged"
errs_state() { state get "$2" >/dev/null 2>&1 && fail "$1" || ok; }
errs_state "a run for one task starts no other task" EX-22

LOOP_MAX_WORKERS=1 run_loop
has "a task waits for a blocker picked in the same run" "$LOG" "worker skipped — EX-21: its blocker EX-22 is not merged"
eq "the free slot goes to the task with no blocker" "$(state get EX-22 status)" "working"
eq "only the idle session of a task with an open MR is closed when sessions exceed the Worker limit" "$(sort -u "$FAKE_HOME/closed")" "loop EX-2"
lacks "a closed session leaves no record" "$RECORDS" "$TMP/web-app/.claude/worktrees/EX-2"$'\t'
has "a working session keeps its record" "$RECORDS" "$TMP/web-app/.claude/worktrees/EX-22"$'\t'

for task in EX-30 EX-31; do printf -- '---\ntask: %s\nstatus: ready\n---\n' "$task" > "$LOOP/specs/$task.md"; done
printf -- '---\ntask: UT-30\nstatus: ready\n---\n' > "$LOOP/specs/UT-30.md"
printf 'NOTIFY: none\nPICK: EX-30 web-app low\nPICK: EX-31 web-app low\nPICK: UT-30 api low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
eq "the first pick of a repo starts" "$(state get EX-30 status)" "working"
eq "a second pick of the same repo starts in the same run" "$(state get EX-31 status)" "working"
eq "a pick of another repo starts in the same run" "$(state get UT-30 status)" "working"

git init -q --bare "$TMP/vb-origin.git"
git init -q "$TMP/vb"
git -C "$TMP/vb" commit -q --allow-empty -m init
git -C "$TMP/vb" branch -M develop
git -C "$TMP/vb" remote add origin "$TMP/vb-origin.git"
git -C "$TMP/vb" push -q origin develop
git -C "$TMP/vb" push -q origin develop:refs/heads/epic/ex-40-thing
echo "vb $TMP/vb develop repo:vb" >> "$LOOP/repos"
echo "EX-40 epic/ex-40-thing" > "$LOOP/epics"
for task in EX-41 EX-42 EX-43 EX-44; do printf -- '---\ntask: %s\nstatus: ready\n---\n' "$task" > "$LOOP/specs/$task.md"; done
printf 'NOTIFY: none\nPICK: EX-44 vb low epic=EX-40\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
eq "a repo whose base has no .epic-branch starts an Epic card on its base" "$(state get EX-44 base)" "develop"
state set EX-44 merged
touch "$TMP/vb/.epic-branch"
git -C "$TMP/vb" add .epic-branch
git -C "$TMP/vb" commit -q -m "mark the repo for Epic branches"
git -C "$TMP/vb" push -q origin develop
git -C "$TMP/vb" push -q -f origin develop:refs/heads/epic/ex-40-thing
printf 'NOTIFY: none\nPICK: EX-41 vb low epic=EX-40\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
eq "a task under a mapped Epic starts on its Epic branch" "$(state get EX-41 base)" "epic/ex-40-thing"
eq "its worktree is cut from the Epic branch" "$(git -C "$TMP/vb/.claude/worktrees/EX-41" rev-parse HEAD)" "$(git -C "$TMP/vb-origin.git" rev-parse epic/ex-40-thing)"

settle() {
  for _ in $(seq 1 300); do
    [ -d "$LOOP/state/sync-running-vb" ] || [ -d "$LOOP/state/run.lock" ] || [ -e "$LOOP/state/run.again" ] || break
    sleep 0.1
  done
}
git -C "$TMP/vb" switch -q -c develop-next develop
echo develop > "$TMP/vb/develop-only.txt"
git -C "$TMP/vb" add develop-only.txt
git -C "$TMP/vb" commit -q -m "develop moves"
git -C "$TMP/vb" push -q origin develop-next:refs/heads/develop
cat > "$LOOP/bin/loop-sync-epic" <<SYNC
#!/bin/bash
printf '%s\n' "\$*" >> "$FAKE_HOME/sync-calls"
if [ -e "$FAKE_HOME/sync-merges" ]; then
  git -C "$TMP/vb" push -q -f origin develop-next:refs/heads/epic/ex-40-thing
  echo "merged https://git.example.com/team/vb/-/merge_requests/7"
else
  echo "refused: conflicts in: shared.txt; merge develop into epic/ex-40-thing by hand"
fi
SYNC
chmod +x "$LOOP/bin/loop-sync-epic"
printf -- '---\ntask: EX-45\nstatus: ready\n---\n' > "$LOOP/specs/EX-45.md"
printf 'NOTIFY: none\nPICK: EX-45 vb low epic=EX-40\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
has "a base that touches no file of the Epic needs no sync" "$LOG" "epic sync not needed — EX-45: epic/ex-40-thing is 1 commit(s) behind develop"
eq "a card whose Epic needs no sync starts at once" "$(state get EX-45 status)" "working"
[ -e "$FAKE_HOME/sync-calls" ] && fail "an Epic that shares no file with its base is not synced" || ok
state set EX-45 merged
rm -f "$LOOP/specs/EX-45.md"

git -C "$TMP/vb" switch -q -c epic-side origin/epic/ex-40-thing
echo epic > "$TMP/vb/shared.txt"
git -C "$TMP/vb" add shared.txt
git -C "$TMP/vb" commit -q -m "epic change"
git -C "$TMP/vb" push -q origin epic-side:refs/heads/epic/ex-40-thing
git -C "$TMP/vb" switch -q develop-next
echo develop > "$TMP/vb/shared.txt"
git -C "$TMP/vb" add shared.txt
git -C "$TMP/vb" commit -q -m "develop change"
git -C "$TMP/vb" push -q origin develop-next:refs/heads/develop
git -C "$TMP/vb" switch -q develop
printf 'NOTIFY: none\nPICK: EX-43 vb low epic=EX-40\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
has "a card whose Epic shares files with its base waits for the sync" "$LOG" "worker skipped — EX-43: epic/ex-40-thing is 2 commit(s) behind develop and shares files with them; loop-sync-epic --merge vb EX-40 runs in the background"
errs_state "a card whose Epic waits for a sync starts no Worker" EX-43
has "a free slot left by a running sync asks for another run" "$LOG" "a Worker slot is free because an Epic sync is running or has conflicts"
settle
eq "the runner syncs in the background once" "$(cat "$FAKE_HOME/sync-calls")" "--merge vb EX-40"
has "a sync that does not merge says why" "$LOG" "epic sync FAILED — epic/ex-40-thing did not merge: refused: conflicts in: shared.txt; merge develop into epic/ex-40-thing by hand"
eq "a sync that did not merge is remembered" "$(cat "$LOOP/state/sync-blocked")" "vb EX-40 epic/ex-40-thing"
has "a chained run does not retry a sync that did not merge" "$LOG" "worker skipped — EX-43: the last sync of epic/ex-40-thing did not merge"
eq "the chained run after a blocked sync does not chain again" "$(grep -c "a Worker slot is free because an Epic sync" "$LOG")" "1"
has "triage is told which Epic sync has not merged" "$FAKE_HOME/triage-prompt.txt" "vb EX-40 epic/ex-40-thing"
touch "$FAKE_HOME/sync-merges"
ONLY_TASK=EX-43 LOOP_MAX_WORKERS=9 run_loop
settle
has "a merged sync is logged" "$LOG" "epic sync — epic/ex-40-thing: merged https://git.example.com/team/vb/-/merge_requests/7"
eq "a merged sync is no longer remembered as blocked" "$(cat "$LOOP/state/sync-blocked")" ""
eq "a merged sync starts the next run, which starts the card" "$(state get EX-43 status)" "working"
eq "a card whose sync merged starts on the synced Epic branch" "$(git -C "$TMP/vb/.claude/worktrees/EX-43" rev-parse HEAD)" "$(git -C "$TMP/vb-origin.git" rev-parse develop)"
rm -f "$FAKE_HOME/sync-merges" "$LOOP/bin/loop-sync-epic"
state set EX-43 merged
rm -f "$LOOP/specs/EX-43.md"

cp "$BIN/glab" "$TMP/glab.before-epic"; cp "$LOOP/config.sh" "$TMP/config.before-epic"
printf '%s\n' 'LOOP_EPIC_REPOS="vb"' 'LOOP_GLAB_REPO_vb="git.example.com/team/vb"' >> "$LOOP/config.sh"
fake glab 'case "$*" in *repository/branches*) [ -e "$HOME/no-branch" ] || git -C "'"$TMP"'/vb-origin.git" branch "$(printf "%s" "$*" | sed -n "s/.*branch=\([^ ]*\) .*/\1/p")" develop ;; *) echo "[]" ;; esac'
for task in EX-46 EX-47 EX-48; do printf -- '---\ntask: %s\nstatus: ready\n---\n' "$task" > "$LOOP/specs/$task.md"; done
touch "$FAKE_HOME/no-branch"
printf 'NOTIFY: none\nPICK: EX-46 vb low epic=EX-90,EX-60 epic-name=ex-60-shop\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
errs_state "a card whose Epic branch cannot be made starts no Worker" EX-46
has "the log says why the Epic branch is missing" "$LOG" "worker skipped — EX-46: could not create epic/ex-60-shop in vb"
rm "$FAKE_HOME/no-branch"
LOOP_MAX_WORKERS=9 run_loop
eq "a card whose Epic has no branch gets one" "$(state get EX-46 base)" "epic/ex-60-shop"
state set EX-46 merged
printf 'NOTIFY: none\nPICK: EX-47 vb low after=EX-46 epic=EX-61 epic-name=ex-61-other\nPICK: EX-48 vb low after=EX-46 epic=EX-60 epic-name=ex-60-shop\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
errs_state "a card waits for a blocker that sits on another Epic branch" EX-47
eq "a card of the same Epic goes on from its blocker" "$(state get EX-48 base)" "epic/ex-60-shop"
state set EX-48 merged
rm -f "$LOOP/specs/EX-46.md" "$LOOP/specs/EX-47.md" "$LOOP/specs/EX-48.md"
cp "$TMP/glab.before-epic" "$BIN/glab"; cp "$TMP/config.before-epic" "$LOOP/config.sh"

printf 'NOTIFY: none\nPICK: EX-42 vb low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
eq "a task with no Epic starts on the repo's base" "$(state get EX-42 base)" "develop"
eq "its worktree is cut from the repo's base" "$(git -C "$TMP/vb/.claude/worktrees/EX-42" rev-parse HEAD)" "$(git -C "$TMP/vb-origin.git" rev-parse develop)"
case "$(session_field "loop EX-41" deny)" in *"loop-sync-epic"*) ok ;; *) fail "worker may not open the sync MR" ;; esac

git init -q --bare "$TMP/rota-origin.git"
git init -q "$TMP/rota"
git -C "$TMP/rota" commit -q --allow-empty -m init
git -C "$TMP/rota" branch -M develop
git -C "$TMP/rota" remote add origin "$TMP/rota-origin.git"
git -C "$TMP/rota" push -q origin develop
echo "rota $TMP/rota develop repo:rota" >> "$LOOP/repos"
printf '%s\n' 'LOOP_ROTA_REPOS="rota vb"' 'LOOP_ROTA_AUTHOR="owner.k"' 'LOOP_ROTA_WIP_CAP=3' 'LOOP_GLAB_REPO_rota="git.example.com/team/rota"' >> "$LOOP/config.sh"
state set EX-42 merged
none_round() { printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"; run_loop; }
state set EX-50 mr-open repo=rota branch=feat/ex-50 mr=https://git.example.com/team/rota/-/merge_requests/11
state set EX-51 mr-open repo=rota branch=feat/ex-51 base=epic/ex-60 mr=https://git.example.com/team/rota/-/merge_requests/12
state set EX-52 mr-open repo=web-app branch=feat/ex-52 mr=https://git.example.com/team/web-app/-/merge_requests/13
state set EX-53 mr-open repo=rota branch=feat/ex-53 mr=https://git.example.com/team/rota/-/merge_requests/14
for iid in 11 12 13; do printf '{"state": "merged"}' > "$FAKE_HOME/glab-view-$iid"; done
printf '{"state": "opened"}' > "$FAKE_HOME/glab-view-14"
none_round
eq "a rota MR into the base that was merged is recorded as merged" "$(state get EX-50 status)" "merged"
eq "a rota MR into an Epic branch is left alone" "$(state get EX-51 status)" "mr-open"
eq "an MR of a repo outside the rota list is left alone" "$(state get EX-52 status)" "mr-open"
eq "a rota MR that is still open is left alone" "$(state get EX-53 status)" "mr-open"
has "the merge is logged" "$LOG" "merged by the merge rota — EX-50 https://git.example.com/team/rota/-/merge_requests/11"
has "triage is told what the rota merged" "$FAKE_HOME/triage-prompt.txt" "Merged by the merge rota since the last round (move each from Done back to the space's After merge status):"
has "the merged card comes with its MR" "$FAKE_HOME/triage-prompt.txt" "- EX-50 https://git.example.com/team/rota/-/merge_requests/11"
lacks "a card the rota did not merge is not listed" "$FAKE_HOME/triage-prompt.txt" "- EX-53 https://"
has "triage may move a card" "$FAKE_HOME/triage-prompt.txt" "mcp__workspace__add_comment mcp__workspace__transition_task --disallowedTools"
lacks "triage is no longer denied the move" "$FAKE_HOME/triage-prompt.txt" "Agent mcp__workspace__transition_task"
has "triage stays denied the other status calls" "$FAKE_HOME/triage-prompt.txt" "Agent mcp__workspace__start_work"
none_round
lacks "a merge is told to triage once" "$FAKE_HOME/triage-prompt.txt" "- EX-50 https://"
state set EX-53 merged

ROTA_MAIN=$(state repo rota | cut -d' ' -f1)
git -C "$ROTA_MAIN" push -q origin HEAD:refs/heads/epic/ex-60
state set EX-51 merged
state set EX-64 merged repo=rota branch=feat/ex-64 base=epic/ex-60
echo '[]' > "$FAKE_HOME/glab-api"
none_round
lacks "a card whose Epic has not landed is not listed as landed" "$FAKE_HOME/triage-prompt.txt" "- EX-51 epic/ex-60"
printf '[{"iid": 9, "sha": "%s"}]' "$(git -C "$ROTA_MAIN" rev-parse HEAD)" > "$FAKE_HOME/glab-api"
rm -f "$FAKE_HOME/glab-api-calls"
none_round
has "triage is told which cards' Epic has landed" "$FAKE_HOME/triage-prompt.txt" "- EX-51 epic/ex-60"
has "every card of a landed Epic is listed" "$FAKE_HOME/triage-prompt.txt" "- EX-64 epic/ex-60"
eq "one Epic branch is asked about once per run" "$(wc -l < "$FAKE_HOME/glab-api-calls" | tr -d ' ')" "1"
rm -f "$FAKE_HOME/glab-api"

printf '%s' '[{"iid": 1}, {"iid": 2}]' > "$FAKE_HOME/glab-list-rota"
state set EX-61 working repo=rota
for task in EX-54 EX-55 EX-56 EX-58 EX-59; do printf -- '---\ntask: %s\nstatus: ready\n---\n' "$task" > "$LOOP/specs/$task.md"; done
printf 'NOTIFY: none\nPICK: EX-54 rota low\nPICK: EX-55 rota low urgent=yes\nPICK: EX-58 vb low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
has "triage is told the merge-rota WIP" "$FAKE_HOME/triage-prompt.txt" "Merge-rota WIP: 3 of 3"
has "the open MRs of the owner into the base are listed with glab" "$FAKE_HOME/glab-list-calls" "mr list --author owner.k --target-branch develop --per-page 100 -F json -R git.example.com/team/rota"
grep -qx "mr list --author owner.k --target-branch develop --per-page 100 -F json" "$FAKE_HOME/glab-list-calls" && ok || fail "a rota repo with no glab project is listed from its checkout"
errs_state "a rota Worker at the cap waits" EX-54
has "the skipped Worker is logged" "$LOG" "worker skipped — EX-54: 3 open MRs into develop reach the cap of 3"
eq "an urgent pick starts at the cap" "$(state get EX-55 status)" "working"
errs_state "a Worker started this round counts toward the cap" EX-58
has "a started Worker is counted" "$LOG" "worker skipped — EX-58: 4 open MRs into develop reach the cap of 3"

rm -f "$FAKE_HOME/glab-list-rota"
state set EX-61 merged
printf '%s\n' 'LOOP_ROTA_WIP_CAP=2' 'LOOP_REMOTE_CONTROL=0' >> "$LOOP/config.sh"
git -C "$TMP/vb" push -q -f origin develop-next:refs/heads/epic/ex-40-thing
printf 'NOTIFY: none\nPICK: EX-56 rota low\nPICK: EX-58 vb low\nPICK: EX-59 vb low epic=EX-40\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
has "a Worker's own card counts as WIP" "$FAKE_HOME/triage-prompt.txt" "Merge-rota WIP: 1 of 2"
eq "a rota Worker under the cap starts" "$(state get EX-56 status)" "working"
errs_state "a second rota repo waits once the first Worker filled the cap" EX-58
has "the skip names the cap" "$LOG" "worker skipped — EX-58: 2 open MRs into develop reach the cap of 2"
eq "an Epic-branch card is not capped" "$(state get EX-59 base)" "epic/ex-40-thing"
printf '%s\n' 'LOOP_ROTA_WIP_CAP=""' 'LOOP_REMOTE_CONTROL=1' >> "$LOOP/config.sh"
printf '[{"iid": 1}, {"iid": 2}, {"iid": 3}]' > "$FAKE_HOME/glab-list-rota"
printf 'NOTIFY: none\nPICK: EX-54 rota low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
LOOP_MAX_WORKERS=9 run_loop
has "LOOP_REMOTE_CONTROL shows a session in the Claude app" "$FAKE_HOME/sessions.json" '"--remote-control", "loop EX-54"'
lacks "and no session does without it" "$FAKE_HOME/sessions.json" '"--remote-control", "loop EX-56"'
has "triage is told there is no cap" "$FAKE_HOME/triage-prompt.txt" "Merge-rota WIP: no cap"
eq "with no cap a rota Worker starts at any number of open MRs" "$(state get EX-54 status)" "working"
rm -f "$FAKE_HOME/glab-list-rota"
printf '%s\n' 'LOOP_ROTA_WIP_CAP=2' 'LOOP_REMOTE_CONTROL=0' >> "$LOOP/config.sh"
rm -f "$LOOP/specs/EX-54.md" "$LOOP/specs/EX-58.md"

chained() { LOOP_CHAINED=1 run_loop; }
triaged() { rm -f "$FAKE_HOME/triage-prompt.txt"; "$@"; [ -f "$FAKE_HOME/triage-prompt.txt" ] && echo yes || echo no; }
quiet_round() { printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"; run_loop; }

quiet_round
for task in EX-20 EX-21 EX-31; do state set "$task" working repo=web-app; done
rm -rf "$LOOP/designs"/*
quiet_round
eq "a chained run triages also when the last round left nothing, since a card may be new" "$(triaged chained)" "yes"

printf '| Space | Product | Pick from | Working | MR open | After merge |\n|---|---|---|---|---|---|\n| EX | app | Ready | In Progress | In Review | Done |\n' > "$LOOP/workspace.md"
{ printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n'; printf 'CARD: EX-%s|Ready|in|human|web-app|||\n' 80 81 82 83; printf 'CARD: EX-%s|Ready|in|human|web-app|needs:human||\n' 84 85; } > "$FAKE_HOME/triage-out"
run_loop
has "every card with an open question is named in its own notification" "$FAKE_HOME/notified" "มีคำถามค้างในการ์ด: EX-84, EX-85"
has "the other waits keep their notification" "$FAKE_HOME/notified" "EX-80 route เป็น human ,EX-81"
has "an open question is logged" "$LOG" "EX-84 มีคำถามค้างในการ์ด"

printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\nCARD: EX-70|Ready|in|human|web-app|||\nCARD: EX-71|Ready|in|agent|web-app|||\n### report\n' > "$FAKE_HOME/triage-out"
run_loop
eq "the cards of a round are saved" "$(cut -d'|' -f1 "$LOOP/state/cards" | tr '\n' ' ')" "EX-70 EX-71 "
lacks "the report keeps no CARD line" "$LOOP/state/last-triage.md" "CARD:"
has "a card that waits for the owner is logged" "$LOG" "EX-70 route เป็น human"
eq "the same reason is told once" "$(run_loop; grep -c 'EX-70 route เป็น human' "$LOG")" "1"
printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\nCARD: EX-70|Ready|in|agent|web-app|||\n' > "$FAKE_HOME/triage-out"
ONLY_TASK=EX-70 run_loop
eq "a run for one task keeps the other cards" "$(cut -d'|' -f1,4 "$LOOP/state/cards" | sort | tr '\n' ' ')" "EX-70|agent EX-71|agent "

printf -- '---\ntask: EX-72\nstatus: ready\n---\n' > "$LOOP/specs/EX-72.md"
for task in $(state list working | cut -d' ' -f1); do state set "$task" merged; done
cp "$BIN/glab" "$TMP/glab.ok"; fake glab 'exit 1'
printf 'NOTIFY: none\nPICK: EX-72 rota low\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
run_loop
eq "no Worker starts while the open MRs of its repo are unknown" "$(state get EX-72 status)" ""
has "the log says why" "$LOG" "worker skipped — EX-72: the open MRs of rota are unknown"
cp "$TMP/glab.ok" "$BIN/glab"

STALE=$(state path rota EX-72)
git -C "$ROTA_MAIN" worktree add -q --no-track -b stale "$STALE" origin/develop
git -C "$ROTA_MAIN" worktree lock "$STALE"
rm -rf "$STALE"
run_loop
grep "worker FAILED — EX-72: could not create worktree" "$LOG" | grep -q "locked\|unlock" && ok || fail "the log gives git's reason for a failed worktree"
git -C "$ROTA_MAIN" worktree unlock "$STALE"; git -C "$ROTA_MAIN" worktree prune
rm -f "$LOOP/specs/EX-72.md"

next() { HOME="$FAKE_HOME" LOOP_ORCA="$BIN/orca" LOOP_DIR="$LOOP" bash "$LOOP/bin/loop-next" >/dev/null; }
wait_for() { local n=0; until eval "$1"; do sleep 0.1; n=$((n + 1)); [ "$n" -lt 150 ] || return 1; done; }
quiet_round
skips() { grep -c "previous run still active" "$LOG"; }
started_during_a_run() {
  rm -f "$FAKE_HOME/triages" "$FAKE_HOME/triaging"; touch "$FAKE_HOME/triage-slow"
  local run before; before=$(skips)
  run_loop & run=$!
  wait_for '[ -e "$FAKE_HOME/triaging" ]'
  "$@"
  wait_for '[ "$(skips)" -gt '"$before"' ]'
  rm -f "$FAKE_HOME/triage-slow"
  touch "$FAKE_HOME/count-triages"
  wait "$run"
  wait_for '[ ! -d "$LOOP/state/run.lock" ] && [ ! -e "$LOOP/state/run.again" ]'
  sleep 1
  wait_for '[ ! -d "$LOOP/state/run.lock" ]'
  rm -f "$FAKE_HOME/count-triages"
}
export LOOP_MAX_WORKERS=99
ONLY_TASK=EX-1 TRIAGE_ONLY=1 started_during_a_run next
has "a run asked for during a run follows it" "$FAKE_HOME/triages" "Only task: (all)"
eq "it follows once" "$(grep -c "Only task: (all)" "$FAKE_HOME/triages")" "1"
lacks "it starts Workers again after a triage-only run" <(grep "Only task: (all)" "$FAKE_HOME/triages") "Worker slots: 0"
started_during_a_run run_loop
eq "a run the owner starts during a run does not follow it" "$(wc -l < "$FAKE_HOME/triages" | tr -d ' ')" "1"
touch "$LOOP/state/run.again"
rm -f "$FAKE_HOME/triages"; touch "$FAKE_HOME/count-triages"
ONLY_TASK=EX-1 run_loop
wait_for '[ "$(grep -c "Only task: (all)" "$FAKE_HOME/triages")" = 1 ]' && ok || fail "a run for one task keeps the request for a full run"
wait_for '[ ! -d "$LOOP/state/run.lock" ]'; rm -f "$FAKE_HOME/count-triages"
touch "$LOOP/state/run.again"
quiet_round
[ -e "$LOOP/state/run.again" ] && fail "a run takes over a request left by a killed run" || ok
unset LOOP_MAX_WORKERS

printf '%s\n' 'RELEASE_REPO=""' 'OTHER_RELEASE_NOTE=""' >> "$LOOP/config.sh"
rm -f "$FAKE_HOME/triage-prompt.txt"
run_loop
has "a machine with no release repo" "$FAKE_HOME/triage-prompt.txt" "- no release cadence"
lacks "no merge-back without a release repo" "$FAKE_HOME/triage-prompt.txt" "merge-back pending (master"

printf 'true\n' > "$TMP/probe.sh"
orca() { HOME="$FAKE_HOME" LOOP_ORCA="$BIN/orca" "$LOOP/bin/loop-orca" "$@"; }
printf '#!/bin/bash\ncase "$1" in status) echo "{\\"result\\": {\\"runtime\\": {\\"reachable\\": $(cat "%s/reachable")}}}" ;; *) echo "{\\"ok\\": false}" ;; esac\n' "$TMP" > "$TMP/headless"; chmod +x "$TMP/headless"
echo true > "$TMP/reachable"; HOME="$FAKE_HOME" LOOP_ORCA="$TMP/headless" "$LOOP/bin/loop-orca" up 2>/dev/null && ok || fail "an Orca server with no window counts as up"
echo false > "$TMP/reachable"; HOME="$FAKE_HOME" LOOP_ORCA="$TMP/headless" "$LOOP/bin/loop-orca" up 2>/dev/null && fail "an Orca that does not answer is not up" || ok
LOOP_ORCA_WORKSPACE="$TMP/elsewhere" orca launch "probe" "$TMP/outside" "$TMP/probe.sh"
has "LOOP_ORCA_WORKSPACE names the Orca workspace" "$FAKE_HOME/terminals.tsv" "probe"$'\t'"$TMP/elsewhere"$'\t'
orca alive "$TMP/outside" > /dev/null && ok || fail "a launched folder is alive"
orca alive "$TMP/outside-other" > /dev/null && fail "a folder with no terminal is not alive" || ok
rm -f "$FAKE_HOME/closed"
orca close "$TMP/outside"
orca alive "$TMP/outside" > /dev/null && fail "a closed folder is not alive" || ok
lacks "closing one folder closes no other terminal" "$FAKE_HOME/closed" "EX-22"

check_package() {
  LOOP_DESIGN_CHECK=agent spec start "$1" "$2" high
  mkdir -p "$LOOP/designs/$1/parts"
  printf -- 'task: %s\nstatus: proposed\n## Acceptance criteria\n' "$1" | tee "$LOOP/designs/$1/spec.md" "$LOOP/designs/$1/design.md" "$LOOP/designs/$1/parts/web-app.md" > "$LOOP/designs/$1/parts/api.md"
  LOOP_DESIGN_CHECK=agent spec done "$1"
}
printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
check_package EX-70 web-app
check_package OT-70 web-app,api
check_package EX-71 web-app
TRIAGE_ONLY=1 run_loop
lacks "a triage-only run checks no design" "$FAKE_HOME/sessions.json" "design-check"
ONLY_TASK=EX-70 run_loop
eq "a finished design gets its own session" "$(session_field "check EX-70" command)" "/jk-loop:design-check EX-70 web-app high"
lacks "a run for one task checks only that design" "$FAKE_HOME/sessions.json" "design-check EX-71"
printf '%s' "check EX-71" > "$FAKE_HOME/unopenable"
run_loop
: > "$FAKE_HOME/unopenable"
eq "one session per design" "$(grep -c "design-check EX-70" "$FAKE_HOME/sessions.json")" "1"
eq "the check runs on Sonnet high" "$(session_field "check EX-70" model)" "sonnet --effort high"
eq "the check reads every repo" "$(session_field "check OT-70" dirs)" "$LOOP $TMP/api"
has "the check may decide only its own task" "$LOOP/state/launch-check-EX-70.sh" "LOOP_CHECK_TASK=EX-70 "
lacks "a Designer has no task to decide" "$LOOP/state/launch-design-EX-1.sh" "LOOP_CHECK_TASK=EX"
CHECK_DENY=$(session_field "check OT-70" deny)
for allowed in "loop-spec approve" "loop-spec part" "loop-spec feedback"; do case "$CHECK_DENY" in *"$allowed"*) fail "the check may run $allowed" ;; *) ok ;; esac; done
for denied in "git commit" "loop-learn approve" "Edit(/$TMP/api/**)" "Write(/$TMP/web-app/**)" "Edit(/$LOOP/designs/*/spec.md)" "Read(**/.env*)" "transition_task"; do case "$CHECK_DENY" in *"$denied"*) ok ;; *) fail "the check is denied $denied" ;; esac; done
eq "a check that cannot open hands the design to the owner" "$(spec status EX-71)" "proposed"
has "and says so" "$LOG" "design check FAILED — EX-71"

printf '%s\n' 'LOOP_TERMINAL="pty"' >> "$LOOP/config.sh"
export LOOP_TERMINAL_ADAPTERS="$REPO/loop/test/contract"
state set EX-2 working
printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$FAKE_HOME/triage-out"
mv "$BIN/orca" "$BIN/orca.away"
touch "$FAKE_HOME/sessions-stay"; touch "$FAKE_HOME/.zshrc"
run_loop
eq "a Worker opens again in the terminal config.sh names" "$(grep -c '"loop EX-2"' "$FAKE_HOME/sessions.json")" "4"
has "the log names the terminal" "$LOG" "worker resumed EX-2 — pty session 'loop EX-2'"
touch "$LOOP/state/terminals/pty/no-gui"
run_loop
has "a run with no screen fails and says why" "$LOG" "run FAILED — pty cannot open a tab: no display"
kill -9 "$(cat "$LOOP/state/terminals/pty/server")"
mv "$BIN/orca.away" "$BIN/orca"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
