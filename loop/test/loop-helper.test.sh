#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { grep -qF -- "$3" "$2" 2>/dev/null && ok || fail "$1: '$3' not in $2"; }
lacks() { grep -qF -- "$3" "$2" 2>/dev/null && fail "$1: '$3' found in $2" || ok; }

git init -q --bare "$TMP/claims.git"
git init -q --bare "$TMP/web-app.git"

make_machine() {
  local home="$TMP/$1" script
  mkdir -p "$home/loop/bin" "$home/loop/specs" "$home/loop/designs" "$home/.local/bin" "$home/.claude/hooks" "$home/.claude/projects"
  for script in loop-run.sh loop-next loop-epic loop-state loop-spec loop-clean loop-why loop-claim loop-remote loop-push loop-queue; do ln -s "$REPO/loop/bin/$script" "$home/loop/bin/$script"; done
  git clone -q "$TMP/web-app.git" "$home/web-app" 2>/dev/null
  echo "web-app $home/web-app develop repo:web-app" > "$home/loop/repos"
  cp "$REPO/loop/config.example.sh" "$home/loop/config.sh"
  printf '%s\n' "LOOP_HOST=$1" "LOOP_CLAIM_REMOTE='$TMP/claims.git'" 'RELEASE_REPO=""' 'LOOP_ROTA_REPOS=""' 'LOOP_CLAIM_TTL="${LOOP_CLAIM_TTL:-7200}"' >> "$home/loop/config.sh"
  cat > "$home/loop/bin/loop-orca" <<'ORCA'
#!/bin/bash
tabs="$HOME/tabs"
case "$1" in
  terminal) echo tmux ;;
  agent) echo "done 5" ;;
  launch) echo "$3" >> "$tabs" ;;
  alive) grep -qxF -- "$2" "$tabs" 2>/dev/null ;;
  close) grep -vxF -- "$2" "$tabs" > "$tabs.new"; mv "$tabs.new" "$tabs" ;;
esac
ORCA
  cat > "$home/.local/bin/claude" <<'CLAUDE'
#!/bin/bash
case "$*" in *jk-loop:triage*) printf '%s\n' "$*" > "$HOME/triage-prompt"; cat "$HOME/triage-out" ;; *) echo summary ;; esac
CLAUDE
  printf '#!/bin/bash\nexit 0\n' > "$home/.local/bin/osascript"
  cp "$home/.local/bin/osascript" "$home/.local/bin/notify-send"
  printf '#!/bin/bash\n[ -f "$HOME/glab-view" ] && [ "$1 $2" = "mr view" ] && { cat "$HOME/glab-view"; exit 0; }\nexit 1\n' > "$home/.local/bin/glab"
  chmod +x "$home/loop/bin/loop-orca" "$home/.local/bin/"*
}

git init -q "$TMP/seed"
git -C "$TMP/seed" commit -q --allow-empty -m init
git -C "$TMP/seed" branch -M develop
git -C "$TMP/seed" push -q "$TMP/web-app.git" develop
git --git-dir="$TMP/web-app.git" symbolic-ref HEAD refs/heads/develop
make_machine main
make_machine book
cat > "$TMP/ssh" <<SSH
#!/bin/bash
[ -e "$TMP/offline" ] && exit 255
while [ "\$1" = -o ]; do shift 2; done
shift
unset LOOP_DIR
HOME="$TMP/book" exec bash -c "\${*//bash -lc/bash -c}"
SSH
chmod +x "$TMP/ssh"
printf '%s\n' 'LOOP_MAX_WORKERS=1' 'LOOP_HELPERS="book=me@book"' 'LOOP_HELPER_REPOS="web-app"' "LOOP_SSH='$TMP/ssh'" >> "$TMP/main/loop/config.sh"
printf '%s\n' 'LOOP_ROLE=helper' 'LOOP_MAX_WORKERS=1' >> "$TMP/book/loop/config.sh"

on() { local host="$1"; shift; ( export HOME="$TMP/$host" LOOP_NO_NEXT=1 LOOP_DIR="$TMP/$host/loop"; "$@" ); }
round() { on "$1" "$TMP/$1/loop/bin/loop-run.sh"; }
state() { local host="$1"; shift; on "$host" "$TMP/$host/loop/bin/loop-state" "$@"; }
claims() { on main "$TMP/main/loop/bin/loop-claim" list | cut -d' ' -f1-3; }
approve() { printf 'task: %s\nstatus: ready\n' "$1" > "$TMP/main/loop/specs/$1.md"; }
picks() { { echo "NOTIFY: none"; printf 'PICK: %s web-app low\n' "$@"; echo "DESIGN: none"; echo "CLOSED: none"; } > "$TMP/main/triage-out"; }
MAIN_LOG="$TMP/main/loop/logs/$(date +%F).md" BOOK_LOG="$TMP/book/loop/logs/$(date +%F).md"
mkdir -p "$TMP/main/loop/logs" "$TMP/book/loop/logs" "$TMP/main/loop/state" "$TMP/book/loop/state"

round book
eq "a helper with no offer starts nothing" "$(state book list)" ""
[ -e "$TMP/book/triage-prompt" ] && fail "a helper never triages" || ok

approve EX-1; approve EX-2; approve EX-3
picks EX-1 EX-2 EX-3
round main
has "triage hears of the helper's slot" "$TMP/main/triage-prompt" "Worker slots: 2"
eq "the main machine fills its own slot first" "$(state main get EX-1 status)" "working"
eq "the next card is offered" "$(claims)" "EX-2 offered main"
has "a card beyond every slot waits" "$MAIN_LOG" "worker skipped — EX-3: no free Worker slot"

printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$TMP/main/triage-out"
round main
has "triage is told of an offered card" "$TMP/main/triage-prompt" "- EX-2 status=offered host=main"
has "an open offer uses the helper's slot" "$TMP/main/triage-prompt" "Worker slots: 0"

round book
eq "the helper works the offered card" "$(state book get EX-2 status)" "working"
eq "its claim is on record" "$(claims)" "EX-2 taken book"
[ -f "$TMP/book/loop/specs/EX-2.md" ] && ok || fail "the approved spec is on the helper"
eq "the helper opened one session" "$(wc -l < "$TMP/book/tabs" | tr -d ' ')" "1"

round main
eq "the main machine shows the helper's ticket" "$(state main get EX-2 host) $(state main get EX-2 status)" "book working"
has "a helper's ticket takes no slot of the main machine" "$MAIN_LOG" "WORKERS: 1 working"

BOOK_WT="$TMP/book/web-app/.claude/worktrees/EX-2"
git -C "$BOOK_WT" commit -q --allow-empty -m "feat: work"
( cd "$BOOK_WT" && on book "$TMP/book/loop/bin/loop-push" ) > /dev/null 2>&1; eq "the holder may push" "$?" 0

SESSION="$TMP/book/.claude/projects/-book-web-app--claude-worktrees-EX-2/s1/subagents"
mkdir -p "$SESSION" "$TMP/book/loop/state/e2e-EX-2"
echo '{"agentType":"loop-verifier"}' > "$SESSION/agent-1.meta.json"; echo '{"verdict":1}' > "$SESSION/agent-1.jsonl"
echo '{"agentType":"backend-dev"}' > "$SESSION/agent-2.meta.json"; echo '{"other":1}' > "$SESSION/agent-2.jsonl"
echo png > "$TMP/book/loop/state/e2e-EX-2/one.png"
state book set EX-2 mr-open mr=https://gitlab.example.com/t/web-app/-/merge_requests/7 verdict=PASS verdict_patch=abc
on main "$TMP/main/loop/bin/loop-remote" pull; eq "the pull works" "$?" 0
eq "the MR arrives" "$(state main get EX-2 status) $(state main get EX-2 verdict)" "mr-open PASS"
HERE="$TMP/main/.claude/projects/-book-web-app--claude-worktrees-EX-2/s1/subagents"
[ -f "$HERE/agent-1.jsonl" ] && [ -f "$HERE/agent-1.meta.json" ] && ok || fail "the verifier transcript arrives"
[ -e "$HERE/agent-2.jsonl" ] && fail "other transcripts stay on the helper" || ok
[ -f "$TMP/main/loop/state/e2e-EX-2/one.png" ] && ok || fail "the screenshots arrive"
state main set EX-2 mr-open rota=yes
on main "$TMP/main/loop/bin/loop-remote" pull
eq "an unchanged ticket keeps what the main machine wrote" "$(state main get EX-2 rota)" "yes"
echo "the button does nothing; it isn't \"saved\"" > "$TMP/failed.md"
touch "$TMP/offline"
on main "$TMP/main/loop/bin/loop-queue" back EX-2 "$TMP/failed.md" >/dev/null 2>&1; eq "a helper that does not answer takes nothing back" "$? $(state main get EX-2 status)" "1 mr-open"
rm "$TMP/offline"
touch "$TMP/book/loop/state/paused"
on main "$TMP/main/loop/bin/loop-queue" back EX-2 "$TMP/failed.md" >/dev/null 2>&1; eq "a failed test goes back to the helper" "$? $(state book get EX-2 status)" "0 working"
eq "the owner's words arrive unchanged" "$(cat "$TMP/book/loop/state/owner-test-EX-2.md")" "$(cat "$TMP/failed.md")"
eq "the main machine sees it at work again, no longer with the rota" "$(state main get EX-2 host) $(state main get EX-2 status)$(state main get EX-2 rota)" "book working"
round book
has "the helper opens the Worker with the owner's words" "$TMP/book/loop/state/launch-loop-EX-2.sh" "owner-test-EX-2.md"
rm "$TMP/book/loop/state/paused"
state main set EX-2 merged
state book set EX-2 mr-open mr=https://gitlab.example.com/t/web-app/-/merge_requests/8
on main "$TMP/main/loop/bin/loop-remote" pull
eq "a merged ticket stays merged" "$(state main get EX-2 status)" "merged"
state book set EX-2 merged
round book
eq "a merged card frees its claim" "$(claims)" ""

approve EX-4; picks EX-4
round main; round book
eq "a second card goes to the helper" "$(state book get EX-4 status)" "working"
round main
git -C "$TMP/book/web-app/.claude/worktrees/EX-4" commit -q --allow-empty -m "feat: unpushed"
LOOP_CLAIM_TTL=1 on book "$TMP/book/loop/bin/loop-claim" renew EX-4; sleep 2
touch "$TMP/offline"
printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$TMP/main/triage-out"
round main
eq "a lapsed card waits for a free slot" "$(state main get EX-4 host)" "book"
state main set EX-1 mr-open
round main
eq "a dead helper's card comes back" "$(state main get EX-4 status)$(state main get EX-4 host)" "working"
( cd "$TMP/book/web-app/.claude/worktrees/EX-4" && on book "$TMP/book/loop/bin/loop-push" ) > /dev/null 2>&1; eq "the old holder cannot push" "$?" 1
round book
eq "the old holder stops when it wakes" "$(state book get EX-4 status)" "blocked"
lacks "its session is closed" "$TMP/book/tabs" "EX-4"
eq "its commit is kept" "$(git -C "$TMP/book/web-app/.claude/worktrees/EX-4" log -1 --format=%s)" "feat: unpushed"
rm "$TMP/offline"
on main "$TMP/main/loop/bin/loop-remote" pull 2>/dev/null
eq "the card now worked here keeps its own ticket" "$(state main get EX-4 status)" "working"

state main set EX-4 mr-open
approve EX-5; approve EX-6; picks EX-5 EX-6
round main; round book; round main
LOOP_CLAIM_TTL=1 on book "$TMP/book/loop/bin/loop-claim" renew EX-6; sleep 2
( cd "$TMP/book/web-app/.claude/worktrees/EX-6" && git commit -q --allow-empty -m "feat: pushed" && git push -q origin HEAD )
state main set EX-5 mr-open
printf 'NOTIFY: none\nPICK: none\nDESIGN: none\nCLOSED: none\n' > "$TMP/main/triage-out"
round main
eq "a card whose branch is on origin is not started again" "$(state main get EX-6 host)" "book"
has "and the log says why" "$MAIN_LOG" "EX-6 stays with book"

on book "$TMP/book/loop/bin/loop-claim" free EX-6
state main set EX-6 mr-open 2>/dev/null
approve EX-20; approve EX-21; approve EX-22; picks EX-20 EX-21
round main
eq "a helper that answers is offered the next card" "$(claims)" "EX-21 offered main"
touch "$TMP/offline"
state main set EX-20 mr-open
picks EX-22
round main
eq "an offer nobody took comes back at once when no helper answers" "$(state main get EX-21 status) $(claims)" "working "
has "a card is not offered to a helper that does not answer" "$MAIN_LOG" "worker skipped — EX-22: no free Worker slot"
has "the log says no helper answers" "$MAIN_LOG" "helpers: none answers, so every card is worked here"
rm "$TMP/offline"
state main set EX-21 mr-open
mv "$TMP/claims.git" "$TMP/away.git"
approve EX-7; picks EX-7
round main
eq "the main machine works on with the claim store away" "$(state main get EX-7 status)" "working"
round book
eq "a helper keeps its card with the claim store away" "$(state book get EX-6 status)" "working"
has "and says the claim was not renewed" "$BOOK_LOG" "claim of EX-6 not renewed"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
