#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" WT_ROOT="$TMP/none" LOOP_ORCA=off LOOP_NO_NEXT=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
SYNC="$REPO/loop/bin/loop-sync-base"
mkdir -p "$LOOP_DIR/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
last() { "$SYNC" "$@" 2>/dev/null | tail -n 1; }

git init -q --bare -b develop "$TMP/origin.git"
git clone -q "$TMP/origin.git" "$TMP/main" 2>/dev/null
MAIN="$TMP/main"
git -C "$MAIN" checkout -q -B develop
echo one > "$MAIN/shared.txt"
git -C "$MAIN" add . && git -C "$MAIN" commit -q -m init && git -C "$MAIN" push -q origin develop
printf 'rota %s develop\nplain %s develop\n' "$MAIN" "$MAIN" > "$LOOP_DIR/repos"
echo 'LOOP_ROTA_REPOS="rota"' > "$LOOP_DIR/config.sh"

start() {
  "$LOOP_DIR/bin/loop-state" set "$1" working repo="$2"
  git -C "$MAIN" worktree add -q -b "$3" "$MAIN/.claude/worktrees/$1" develop
}
on_develop() {
  echo "$2" > "$MAIN/$1"
  git -C "$MAIN" add . -- ':!.claude' && git -C "$MAIN" commit -q -m "change $1" && git -C "$MAIN" push -q origin develop
}

start EX-1 rota feat/ex-1
WORK="$MAIN/.claude/worktrees/EX-1"
eq "a branch that holds the base is up to date" "$(last EX-1)" "up to date"
echo mine > "$WORK/mine.txt"
eq "uncommitted work is refused" "$(last EX-1)" "refused: $WORK has uncommitted changes"
git -C "$WORK" add . && git -C "$WORK" commit -q -m mine
on_develop other.txt theirs
has "a clean merge is committed" "$(last EX-1)" "merged "
[ -f "$WORK/other.txt" ] && [ -f "$WORK/mine.txt" ] && ok || fail "a clean merge keeps both sides"
eq "nothing is pushed" "$(git -C "$MAIN" ls-remote --heads origin feat/ex-1)" ""

echo card > "$WORK/shared.txt"
git -C "$WORK" commit -q -am card
on_develop shared.txt team
eq "a conflict names its files" "$(last EX-1)" "conflicts in: shared.txt"
has "an open merge is not started twice" "$(last EX-1)" "refused: a merge is already open"
eq "abort gives the branch back" "$(last --abort EX-1)" "aborted"
eq "abort keeps the card's text" "$(cat "$WORK/shared.txt")" "card"
has "abort without a merge is refused" "$(last --abort EX-1)" "refused: no merge is open"
"$SYNC" EX-1 >/dev/null 2>&1; eq "a conflict exits 1" "$?" "1"
echo both > "$WORK/shared.txt"
git -C "$WORK" add shared.txt && git -C "$WORK" commit -q --no-edit
eq "a resolved conflict is up to date" "$(last EX-1)" "up to date"

start EX-2 plain feat/ex-2
has "a repo outside the rota is refused" "$(last EX-2)" "refused: plain is not in LOOP_ROTA_REPOS"
start EX-3 rota epic/ex-3
has "an epic branch is refused" "$(last EX-3)" "refused: 'epic/ex-3' is not a task branch"
has "an unknown task is refused" "$(last EX-9)" "refused: EX-9 has no loop-state"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
