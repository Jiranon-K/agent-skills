#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$PWD"
TMP=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t LOOP_NO_NEXT=1
unset LOOP_DIR LOOP_TERMINAL LOOP_ORCA LOOP_CHECK_TASK CLAUDE_CONFIG_DIR CLAUDE_CODE_SESSION_ID
LOOP="$HOME/loop"
BIN="$HOME/.local/bin"
export PATH="$BIN:$PATH"
PASS=0 FAIL=0
ok() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq() { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has() { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
lacks() { case "$2" in *"$3"*) fail "$1: '$3' in '$2'" ;; *) ok ;; esac; }

mkdir -p "$BIN" "$LOOP/bin" "$LOOP/specs" "$HOME/.claude/hooks" "$TMP/apps"
for script in "$REPO"/loop/bin/*; do ln -s "$script" "$LOOP/bin/$(basename "$script")"; done
ln -s "$REPO/loop/terminal/app-guard" "$HOME/.claude/hooks/loop-app-guard"
printf '#!/bin/bash\n' > "$HOME/.claude/hooks/wt-setup"
chmod +x "$HOME/.claude/hooks/wt-setup"
echo '{"hooks": "loop-app-guard"}' > "$HOME/.claude/settings.json"
{ cat "$REPO/loop/config.example.sh"; echo 'LOOP_TERMINAL=claude-app'; echo 'LOOP_MAX_DESIGNERS=2'; } > "$LOOP/config.sh"
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }
fake orca 'echo "$*" >> "$HOME/orca-calls"; exit 1'
fake orca-ide 'echo "$*" >> "$HOME/orca-calls"; exit 1'
fake osascript 'printf "%s\n" "$*" >> "$HOME/notified"'
fake glab 'echo "[]"'
fake curl 'exit 0'
fake claude 'case "$*" in
  "agents --json") cat "$HOME/agents" ;;
  *"/jk-loop:triage"*) cat "$HOME/triage" ;;
  *) echo summary ;;
esac'
echo '[]' > "$HOME/agents"

git init -q --bare "$TMP/origin.git"
git init -q "$TMP/web"
git -C "$TMP/web" commit -q --allow-empty -m init
git -C "$TMP/web" branch -M staging
git -C "$TMP/web" remote add origin "$TMP/origin.git"
git -C "$TMP/web" push -q origin staging staging:master
echo "web $TMP/web staging repo:web" > "$LOOP/repos"
printf -- '---\ntask: EX-2\nstatus: ready\n---\n' > "$LOOP/specs/EX-2.md"

app() { "$LOOP/bin/loop-app" "$@"; }
orca() { "$LOOP/bin/loop-orca" "$@"; }
state() { "$LOOP/bin/loop-state" "$@"; }
app_worktree() { git -C "$TMP/web" worktree add -q -b "feat/$1" "$TMP/apps/$1" staging && echo "$TMP/apps/$1"; }
guard() { python3 -I -c 'import json, sys
folder, session, command = sys.argv[1:]
print(json.dumps({"transcript_path": "/p/" + folder.replace("/", "-") + "/s.jsonl", "cwd": folder, "session_id": session, "tool_name": "Bash", "tool_input": {"command": command}}))' "$1" "$2" "$3" | "$HOME/.claude/hooks/loop-app-guard"; }
seat() { guard "$1" "$2" "~/loop/bin/loop-app seat $3" >/dev/null; (cd "$1" && CLAUDE_CODE_SESSION_ID="$2" app seat "$3" 2>&1); }
live() { python3 -I -c 'import json, sys
print(json.dumps([{"pid": 7, "kind": "interactive", "sessionId": one.split("=")[0], "status": one.split("=")[1]} for one in sys.argv[1:]]))' "$@" > "$HOME/agents"; }
round() { bash "$LOOP/bin/loop-run.sh"; }
log() { cat "$LOOP"/logs/*.md; }

printf 'PICK: EX-2 web low\nDESIGN: EX-3 web medium\nNOTIFY: ok\n' > "$HOME/triage"
round
requests=$(app waiting)
has "the round asks for a Worker" "$requests" '"branch_name": "loop-work-ex-2"'
has "and for a Designer" "$requests" '"branch_name": "loop-design-ex-3"'
has "a request opens in the main checkout" "$requests" "\"cwd\": \"$TMP/web\""
eq "every session asks for bypass mode" "$(grep -c '"permission_mode": "bypassPermissions"' <<< "$requests")" 2
has "the Worker gets its skill" "$requests" 'skill `jk-loop:work` and the arguments `EX-2 web low`'
eq "the task is working" "$(state get EX-2 status)" working
eq "no worktree is made before the app makes one" "$(git -C "$TMP/web" worktree list | wc -l | tr -d ' ')" 1
has "the log says it waits" "$(log)" "waits for /jk-loop:start to open it"
has "a request counts as waiting" "$(orca agent 'loop EX-2')" "waiting 0"
round
eq "a second round asks for nothing twice" "$(app waiting | grep -c '"how"')" 2

W=$(app_worktree loop-work-ex-2-abc)
has "a session with no guard gets no seat" "$(cd "$W" && CLAUDE_CODE_SESSION_ID=s-1 app seat loop-work-ex-2 2>&1)" "the guard hook did not see this session"
app opened loop-work-ex-2 local_1
eq "an opened request waits no longer" "$(app waiting | grep -c '"how"')" 1
has "a wrong worktree gets no seat" "$(seat "$(app_worktree loop-work-ex-9-abc)" s-9 loop-work-ex-2)" "is not the worktree the app made"
has "the Worker sits down" "$(seat "$W" s-1 loop-work-ex-2)" "seated: loop EX-2 in $W"
eq "on its own branch" "$(git -C "$W" branch --show-current)" loop/ex-2
eq "loop-state knows the worktree" "$(state path web EX-2)" "$W"
eq "and the session" "$(state get EX-2 session)" s-1
has "the same session may sit again" "$(seat "$W" s-1 loop-work-ex-2)" "seated:"
has "a second session may not" "$(seat "$W" s-2 loop-work-ex-2)" "another session already sits"
has "the guard holds the runner's list" "$(guard "$W" s-1 'git push')" '"deny"'

live s-1=busy
has "a busy Worker works" "$(orca agent 'loop EX-2')" "working"
orca alive "$W" >/dev/null && ok || fail "a busy Worker is alive"
orca close "$W" 2>/dev/null && fail "a busy Worker is not closed" || ok
orca mark "$W" "note" && has "a note shows in the list" "$(orca sessions)" "loop EX-2 · note"
live s-1=idle
has "an idle Worker is done" "$(orca agent 'loop EX-2')" "done"
round
eq "a live Worker is not asked for again" "$(app waiting | grep -c '"message"')" 0
live
eq "a Worker with no process is gone" "$(python3 -I - "$LOOP/state/app/loop-work-ex-2.json" <<'PY'
import json, sys
record = json.load(open(sys.argv[1])); record["opened"] -= 3600; json.dump(record, open(sys.argv[1], "w"))
PY
orca agent 'loop EX-2')" none
round
has "the round asks to wake it" "$(app waiting)" '"to": "local_1"'
app opened loop-work-ex-2 local_1
live s-1=idle
orca close "$W" && ok || fail "an idle Worker closes"
orca alive "$W" >/dev/null && fail "a closed Worker is not alive" || ok

D=$(app_worktree loop-design-ex-3-abc)
app opened loop-design-ex-3 local_2
has "the Designer sits down" "$(seat "$D" s-3 loop-design-ex-3)" "seated:"
eq "on no branch" "$(git -C "$D" branch --show-current)" ""
eq "a Designer is no design check" "$(CLAUDE_CODE_SESSION_ID=s-3 app check-task)" ""

git -C "$TMP/web" worktree add -q -b loop/ex-4 "$TMP/web/.claude/worktrees/EX-4" staging
state set EX-4 working repo=web branch=loop/ex-4 base=staging session=old
round
has "a Worker from another terminal is asked for anew" "$(app waiting)" '"branch_name": "loop-work-ex-4"'
N=$(app_worktree loop-work-ex-4-abc)
app opened loop-work-ex-4 local_4
touch "$TMP/web/.claude/worktrees/EX-4/unsaved"
has "unsaved work keeps its worktree" "$(seat "$N" s-4 loop-work-ex-4)" "uncommitted changes"
rm "$TMP/web/.claude/worktrees/EX-4/unsaved"
has "a clean one hands its branch over" "$(seat "$N" s-4 loop-work-ex-4)" "seated:"
eq "the branch moved" "$(git -C "$N" branch --show-current)" loop/ex-4

mkdir "$LOOP/state/run.lock"
has "waiting stops while a round runs" "$(LOOP_APP_WAIT=0 app waiting --wait 2>&1)" "still running"
rmdir "$LOOP/state/run.lock"
echo '{}' > "$HOME/.claude/settings.json"
orca up 2>/dev/null && fail "no hook, no round" || ok
[ -e "$HOME/orca-calls" ] && fail "Orca was called: $(cat "$HOME/orca-calls")" || ok

echo "loop-app: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
