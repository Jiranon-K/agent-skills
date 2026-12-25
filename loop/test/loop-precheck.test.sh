#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off LOOP_DIR="$TMP/loop" HOME="$TMP/home"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()    { PASS=$((PASS + 1)); }
fail()  { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()    { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()   { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
lacks() { case "$2" in *"$3"*) fail "$1: '$3' in '$2'" ;; *) ok ;; esac; }

mkdir -p "$LOOP_DIR/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
MAIN="$TMP/api"
git init -q --bare "$TMP/origin.git"
git init -q -b develop "$MAIN"
git -C "$MAIN" remote add origin "$TMP/origin.git"
mkdir -p "$MAIN/docs" "$MAIN/src"
seq 299 > "$MAIN/src/short.py"
seq 400 > "$MAIN/src/long.py"
echo rules > "$MAIN/docs/rules.md"
git -C "$MAIN" add . && git -C "$MAIN" commit -q -m init && git -C "$MAIN" push -q origin develop
echo "api $MAIN develop repo:api" > "$LOOP_DIR/repos"
WT="$MAIN/.claude/worktrees/EX-1"
git -C "$MAIN" worktree add -q -b feat/ex-1 "$WT" origin/develop
"$LOOP_DIR/bin/loop-state" set EX-1 working repo=api branch=feat/ex-1
check() { "$REPO/loop/bin/loop-precheck" EX-1 2>&1; }
commit() { git -C "$WT" add . && git -C "$WT" commit -q -m "$1"; }

seq 300 > "$WT/src/fits.py"
printf 'See docs/rules.md, [rules](../docs/rules.md) and https://example.com/docs/gone.md or docs/<name>.md.\n' > "$WT/docs/guide.md"
echo more >> "$WT/src/long.py"
commit clean
OUT=$(check); eq "a clean branch passes" "$?" 0
eq "and says so in one line" "$OUT" "loop-precheck: ready for the verify"

seq 2 >> "$WT/src/short.py"
commit grown
OUT=$(check); eq "a file that grew over the limit does not fail" "$?" 0
has "it is a note" "$OUT" "note  src/short.py grew to 301 lines"

seq 301 > "$WT/src/new.ts"
seq 900 > "$WT/src/data.json"
echo 'raise Error("see docs/runbook.md")' > "$WT/src/error.py"
printf '<<<<<<< HEAD\n' > "$WT/src/merge.go"
commit broken
echo draft > "$WT/draft"
has "a new long file is a note when the spec names no length" "$(check)" "note  src/new.ts is new"
mkdir -p "$LOOP_DIR/specs" && echo "- no new file over 300 lines" > "$LOOP_DIR/specs/EX-1.md"
OUT=$(check); eq "a broken branch fails" "$?" 1
has "a new long file fails when the spec names a length" "$OUT" "fail  src/new.ts is new and has 301 lines, the limit is 300"
lacks "data is not code" "$OUT" "data.json"
has "a named file that is not there" "$OUT" "fail  src/error.py names docs/runbook.md"
has "a conflict marker" "$OUT" "fail  src/merge.go holds a conflict marker"
has "uncommitted work" "$OUT" "fail  work that is not committed"
rm "$LOOP_DIR/specs/EX-1.md"
echo 'LOOP_MAX_FILE_LINES=500' > "$LOOP_DIR/config.sh"
lacks "config.sh sets the limit" "$(check)" "src/new.ts"
"$REPO/loop/bin/loop-precheck" EX-9 >/dev/null 2>&1; eq "an unknown task is not a pass" "$?" 2

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
