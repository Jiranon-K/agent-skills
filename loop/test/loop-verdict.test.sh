#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off
export LOOP_DIR="$TMP/loop"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$TMP/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
export HOME="$TMP/home"
REAL="$REPO/loop/bin/loop-verdict"
as() { "$REPO/loop/test/witness.sh" "$REAL" "$@"; }
verified() { case "${2:-}" in PASS|PASS+NOTES|FAIL) OWNER_WORK=$([ "$2" = PASS+NOTES ] && echo "- Walk it on dev.") RESULT=$([ "$2" = FAIL ] && echo FAIL) write_notes; as loop-verifier "$@" ;; *) "$REAL" "$@" ;; esac; }
VERDICT=verified
STATE="$LOOP_DIR/bin/loop-state"
ORIGIN="$TMP/origin.git"
MAIN="$TMP/web-app"
WORKTREE="$MAIN/.claude/worktrees/EX-1"
URL="https://gitlab.com/team/web-app/-/merge_requests/7"
export CALLS="$TMP/glab-calls"

cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
echo "$*" >> "$CALLS"
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"

git init -q --bare "$ORIGIN"
git init -q "$MAIN"
git -C "$MAIN" remote add origin "$ORIGIN"
echo one > "$MAIN/a.txt"
git -C "$MAIN" add a.txt
git -C "$MAIN" commit -q -m init
git -C "$MAIN" branch -M staging
git -C "$MAIN" push -q origin staging
git -C "$MAIN" worktree add -q -b feat/ex-1 "$WORKTREE" staging
echo two > "$WORKTREE/b.txt"
git -C "$WORKTREE" add b.txt
git -C "$WORKTREE" commit -q -m "wip one"

echo "web-app $MAIN staging repo:web-app" > "$LOOP_DIR/repos"
write_notes() {
  local head
  head=$(git -C "$WORKTREE" rev-parse HEAD 2>/dev/null) || head=$(git -C "$MAIN" rev-parse feat/ex-1)
  printf '%s\n' "Judged commit: $head" '' \
    '| Criterion | How I checked it (exit code) | On base | On HEAD | Result |' '|---|---|---|---|---|' "${ROW-| it adds | test.sh (0) | red: exit 1 | green: exit 0 | ${RESULT:-PASS} |}" '' > "$TMP/notes"
  [ -z "${OWNER_WORK:-}" ] || printf '## Owner must do\n\n%s\n' "$OWNER_WORK" >> "$TMP/notes"
}
write_notes
"$STATE" set EX-1 working repo=web-app branch=feat/ex-1

calls() { [ -f "$CALLS" ] && cat "$CALLS"; }
push() { git -C "$WORKTREE" push -q origin feat/ex-1; }

eq "an unpushed task with no verdict has none" "$("$VERDICT" EX-1 check 2>/dev/null)" "none"
echo dirty > "$WORKTREE/c.txt"
"$VERDICT" EX-1 PASS "$TMP/notes" >/dev/null 2>&1 && fail "uncommitted changes are refused" || ok
rm "$WORKTREE/c.txt"

OUT=$("$VERDICT" EX-1 FAIL "$TMP/notes" 2>"$TMP/err")
eq "a verdict is recorded on an unpushed worktree" "${OUT%% *}" "FAIL"
has "it says how to post it later" "$(cat "$TMP/err")" "loop-verdict EX-1 post"
eq "nothing is posted without an MR" "$(calls)" ""
eq "nothing was pushed" "$(git -C "$ORIGIN" branch --list feat/ex-1)" ""
"$VERDICT" EX-1 check >/dev/null 2>&1 && fail "check needs the pushed branch" || ok

echo three >> "$WORKTREE/b.txt"
git -C "$WORKTREE" commit -q -am "fix"
"$VERDICT" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
"$VERDICT" EX-1 post "$TMP/notes" >/dev/null 2>&1 && fail "post needs the pushed branch" || ok
push
eq "the push of the judged commits keeps the verdict" "$("$VERDICT" EX-1 check)" "current PASS"

"$VERDICT" EX-1 post "$TMP/notes" >/dev/null 2>&1 && fail "post needs an MR" || ok
"$STATE" set EX-1 mr-open "mr=$URL"
has "post puts the recorded verdict on the MR" "$("$VERDICT" EX-1 post "$TMP/notes")" "posted PASS"
has "the note names the verdict" "$(calls)" "mr note create 7 -R gitlab.com/team/web-app --resolvable=false -m **Loop verdict: PASS**"

echo four >> "$WORKTREE/b.txt"
git -C "$WORKTREE" commit -q -am "follow-up"
rm -f "$CALLS"
"$VERDICT" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
has "with an MR the verdict is posted when recorded" "$(calls)" "**Loop verdict: PASS**"
eq "an unpushed follow-up leaves the pushed patch stale" "$("$VERDICT" EX-1 check)" "stale PASS"
"$VERDICT" EX-1 post "$TMP/notes" >/dev/null 2>&1 && fail "post refuses a pushed patch the verdict does not cover" || ok
push
eq "pushing the follow-up makes it current" "$("$VERDICT" EX-1 check)" "current PASS"

printf 'def pay(ok):\n    if ok:\n        log()\n        charge()\n' > "$WORKTREE/pay.py"
git -C "$WORKTREE" add pay.py
git -C "$WORKTREE" commit -q -m "pay"
"$VERDICT" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
push
eq "the judged commit is current" "$("$VERDICT" EX-1 check)" "current PASS"
printf 'def pay(ok):\n    if ok:\n        log()\n    charge()\n' > "$WORKTREE/pay.py"
git -C "$WORKTREE" commit -q -am "dedent"
push
eq "a change of indentation alone makes the verdict stale" "$("$VERDICT" EX-1 check)" "stale PASS"
"$VERDICT" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
git -C "$WORKTREE" switch -q -c base-moved staging
echo base >> "$WORKTREE/a.txt"
git -C "$WORKTREE" commit -q -am "base moved"
git -C "$WORKTREE" push -q origin base-moved:staging
git -C "$WORKTREE" switch -q feat/ex-1
git -C "$WORKTREE" rebase -q base-moved
git -C "$WORKTREE" push -q --force origin feat/ex-1
eq "a rebase that keeps the patch keeps the verdict" "$("$VERDICT" EX-1 check)" "current PASS"
git -C "$MAIN" pull -q --ff-only origin staging

git -C "$MAIN" worktree remove --force "$WORKTREE"
echo five >> "$MAIN/a.txt"
git -C "$MAIN" commit -q -am "base moves"
git -C "$MAIN" push -q origin staging
OUT=$("$VERDICT" EX-1 PASS+NOTES "$TMP/notes" 2>/dev/null)
eq "without a worktree the pushed branch is judged" "${OUT%% *}" "PASS+NOTES"
eq "and it is current" "$("$VERDICT" EX-1 check)" "current PASS+NOTES"

judge_again() {
  rm -rf "$HOME/.claude"
  git -C "$MAIN" switch -q feat/ex-1
  echo "$1" >> "$MAIN/b.txt"
  git -C "$MAIN" commit -q -am "$1"
  git -C "$MAIN" push -q origin feat/ex-1
  git -C "$MAIN" switch -q staging
}
check() { "$REAL" EX-1 check; }
judge_again six
write_notes
"$STATE" set EX-1 mr-open session=worker
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "a verdict no verifier recorded is unproven" "$(check)" "unproven PASS"
as general-purpose EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "a verdict of another agent is unproven" "$(check)" "unproven PASS"
as worker EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "a verdict of the Worker's own session is unproven" "$(check)" "unproven PASS"
RESULT=FAIL write_notes; as loop-verifier EX-1 FAIL "$TMP/notes" >/dev/null 2>&1
eq "the verifier's FAIL is current" "$(check)" "current FAIL"
"$STATE" set EX-1 mr-open verdict=PASS
PATCH=$("$STATE" get EX-1 verdict_patch)
WITNESS_COMMAND="grep 'loop-verdict EX-1 PASS ' notes" "$REPO/loop/test/witness.sh" echo loop-verifier "PASS $PATCH" >/dev/null
eq "a verifier that only read the line did not record it" "$(check)" "unproven PASS"
printf '%s\n' '[1]' '{"type": "user", "message": "text"}' 'not json' >> "$(ls "$HOME"/.claude/projects/p/s/subagents/*.jsonl | head -n 1)"
eq "an odd transcript line breaks nothing" "$(check)" "unproven PASS"
WITNESS_COMMAND="LOOP_DIR=/x ~/loop/bin/loop-verdict 'EX-1' PASS notes" "$REPO/loop/test/witness.sh" echo loop-verifier "PASS $PATCH" >/dev/null
eq "a quoted key and a leading assignment still record" "$(check)" "current PASS"
RESULT=FAIL write_notes; as loop-verifier EX-1 FAIL "$TMP/notes" >/dev/null 2>&1
"$STATE" set EX-1 mr-open verdict=PASS
eq "a FAIL changed in loop-state is unproven" "$(check)" "unproven PASS"
write_notes; as loop-verifier EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "a later verifier's PASS is current" "$(check)" "current PASS"
RESULT=FAIL write_notes; as loop-verifier EX-1 FAIL "$TMP/notes" >/dev/null 2>&1
"$STATE" set EX-1 mr-open verdict=PASS
eq "only the latest verifier counts" "$(check)" "unproven PASS"
"$REAL" EX-1 post "$TMP/notes" >/dev/null 2>&1 && fail "an unproven verdict is not posted" || ok
as worker owner EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "the owner's word from the Worker's session is unproven" "$(check)" "unproven PASS"
as owner owner EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "the owner's word from another session overrides a verifier" "$(check)" "current PASS"
"$REAL" owner EX-1 FAIL "$TMP/notes" >/dev/null 2>&1 && fail "the owner records only PASS" || ok
judge_again seven
eq "the owner's word covers one patch" "$(check)" "stale PASS"

refuses() {
  "$REAL" EX-1 "$2" "$TMP/notes" >/dev/null 2>"$TMP/err" && fail "$1" || has "$1" "$(cat "$TMP/err")" "$3"
}
OWNER_WORK="- Merge the MR." write_notes
refuses "a merge alone is not work for the owner" PASS+NOTES "use PASS"
OWNER_WORK="- Review and merge the MR." write_notes
refuses "a review and merge alone is not work for the owner" PASS+NOTES "use PASS"
write_notes
refuses "PASS+NOTES names the owner's work" PASS+NOTES "use PASS"
OWNER_WORK="- Walk it on dev." write_notes
refuses "PASS leaves the owner nothing" PASS "use PASS+NOTES"
OWNER_WORK=$'- Merge the MR.\n- Set the key.' write_notes
"$REAL" EX-1 PASS+NOTES "$TMP/notes" >/dev/null 2>&1 && ok || fail "a merge beside real work is PASS+NOTES"
OWNER_WORK="- Merge the MR after the gateway is deployed." write_notes
"$REAL" EX-1 PASS+NOTES "$TMP/notes" >/dev/null 2>&1 && ok || fail "a merge with a condition is work for the owner"
OWNER_WORK="- Merge the MR." write_notes
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1 && ok || fail "a merge alone goes with PASS"
ROW="| it adds | test.sh | red | green | PASS |" write_notes
refuses "a PASS row carries an exit code" PASS "exit code"
ROW="| it adds | test.sh (0) | | green: exit 0 | PASS |" write_notes
refuses "a PASS row says what the base did" PASS "On base"
ROW="| it adds | test.sh (0) | n/a: new endpoint | green: exit 0 | PASS |" write_notes
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1 && ok || fail "a base with nothing to run says why"
ROW="" write_notes
refuses "a verdict needs a row" PASS "no row"
for row in "| x | t (0) | n/a: new | green | FAIL |" "| x | t (0) | n/a: new | green | pass |" "| x | t (0) | n/a: new | green | **PASS** |"; do
  ROW="$row" write_notes
  refuses "PASS refuses the row $row" PASS "result"
done
ROW="| x | t (0) | n/a: new | green | OWNER |" write_notes
refuses "an owner row needs PASS+NOTES" PASS "result"
ROW="| x | t (1) | n/a: new | green | PASS |" write_notes
refuses "a PASS row ends in exit code 0" PASS "exit code"
ROW="| x | t (1) | n/a: new | red: exit 1 | FAIL |" write_notes
"$REAL" EX-1 FAIL "$TMP/notes" >/dev/null 2>&1 && ok || fail "FAIL takes a FAIL row"
write_notes
refuses "FAIL names a failed row" FAIL "needs a row"
for work in "- Review the MR and merge it." "- Merge" "- Approve and merge the MR." "- [ ] Merge the MR" "- Merge the MR into staging." "- None." "1. Merge the MR."; do
  OWNER_WORK="$work" write_notes
  refuses "'$work' is no work for the owner" PASS+NOTES "use PASS"
done
OWNER_WORK="1. Set the key." write_notes
refuses "a numbered list is the owner's work too" PASS "use PASS+NOTES"
write_notes
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
write_notes; as loop-verifier EX-1 PASS "$TMP/notes" >/dev/null 2>&1
"$REAL" EX-1 post "$TMP/notes" >/dev/null 2>&1 && ok || fail "the judged notes are posted"
echo "all good" >> "$TMP/notes"
refused_post=$("$REAL" EX-1 post "$TMP/notes" 2>&1) && fail "rewritten notes are not posted" || has "rewritten notes are refused" "$refused_post" "not the notes"
write_notes
sed -i.bak "s/^Judged commit: .*/Judged commit: 0000000000000000000000000000000000000000/" "$TMP/notes"
refuses "notes for another commit" PASS "Judged commit"

CLOUD="$TMP/m-home"
git init -q --bare "$TMP/m-home.git"
git init -q "$CLOUD"
git -C "$CLOUD" remote add origin "$TMP/m-home.git"
export LOOP_HOME="$CLOUD"
[ -d "$WORKTREE" ] || git -C "$MAIN" worktree add -q "$WORKTREE" feat/ex-1
echo cloud >> "$WORKTREE/b.txt"
git -C "$WORKTREE" commit -q -am "a patch no transcript has judged"
"$STATE" set EX-1 working repo=web-app branch=feat/ex-1
save() {
  git -C "$CLOUD" add -A
  git -C "$CLOUD" commit -q -m "$1" -m "Claude-Session: https://claude.ai/code/$2"
  git -C "$CLOUD" push -q origin HEAD:refs/heads/records
}
write_notes
push
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
eq "without a transcript or a record it is unproven" "$(check)" "unproven PASS"
(unset CLAUDE_CODE_REMOTE; "$REAL" EX-1 attest PASS "$TMP/notes" >/dev/null 2>&1) && fail "attest is refused outside the cloud" || ok
export CLAUDE_CODE_REMOTE=true
FILE=$("$REAL" EX-1 attest PASS "$TMP/notes")
has "attest writes under the card's verify folder" "$FILE" "docs/loop/cloud/EX-1/verify/"
git -C "$CLOUD" add -A
git -C "$CLOUD" commit -q -m "by hand"
git -C "$CLOUD" push -q origin HEAD:refs/heads/records
eq "a record of no cloud session is unproven" "$(check)" "unproven PASS"
git -C "$CLOUD" commit -q --amend -m "verdict" -m "Claude-Session: https://claude.ai/code/session_card"
git -C "$CLOUD" push -q --force origin HEAD:refs/heads/records
eq "a record of a cloud session proves the verdict" "$(check)" "current PASS"
echo work > "$CLOUD/docs/loop/cloud/EX-1/branch.md"
save "card record" session_card
eq "the session that worked the card may commit it" "$(check)" "current PASS"
"$REAL" EX-1 FAIL "$TMP/notes" >/dev/null 2>&1
"$REAL" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
printf 'FAIL %s\n' "$(basename "$FILE" .md)" > "$FILE"
sleep 1
save "verdict again" session_card
eq "the latest record wins" "$(check)" "unproven PASS"
forget() { "$STATE" set EX-1 mr-open verdict= verdict_patch= verdict_notes=; }
judged() { printf '%s %s\n\n%s\n' "$1" "$(basename "$FILE" .md)" "$2" > "$FILE"; sleep 1; save "$2" session_card; }
forget
eq "with no verdict here the cloud's FAIL counts" "$(check)" "current FAIL"
judged PASS+NOTES "judged again"
eq "with no verdict here the cloud's PASS+NOTES counts" "$(check)" "current PASS+NOTES"
"$STATE" set EX-1 mr-open verdict=PASS verdict_patch=0000000000000000000000000000000000000000
eq "a stale verdict here gives way to the cloud's on the pushed patch" "$(check)" "current PASS+NOTES"
"$STATE" set EX-1 mr-open verdict=FAIL "verdict_patch=$(basename "$FILE" .md)"
eq "a FAIL recorded here on the pushed patch stays" "$(check)" "current FAIL"
forget
RESULT=FAIL write_notes; as loop-verifier EX-1 FAIL "$TMP/notes" >/dev/null 2>&1
forget
eq "a verifier that failed the patch here outranks the cloud" "$(check)" "none"
rm -rf "$HOME/.claude"
echo later >> "$WORKTREE/b.txt"
git -C "$WORKTREE" commit -q -am "a change after the cloud judged"
push
eq "the cloud's verdict does not cover a later patch" "$(check)" "none"
"$STATE" set EX-1 mr-open verdict=PASS "verdict_patch=$(basename "$FILE" .md)"
eq "a verdict on an older patch stays stale" "$(check)" "stale PASS"
write_notes
FILE=$("$REAL" EX-1 attest PASS "$TMP/notes")
git -C "$CLOUD" add -A
git -C "$CLOUD" commit -q -m "by hand"
git -C "$CLOUD" push -q origin HEAD:refs/heads/records
forget
eq "a record of no cloud session gives no verdict" "$(check)" "none"
echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
