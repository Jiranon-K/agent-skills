#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off LOOP_DIR="$TMP/loop"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }

mkdir -p "$LOOP_DIR/bin"
for script in loop-state loop-orca loop-env-example; do ln -s "$REPO/loop/bin/$script" "$LOOP_DIR/bin/$script"; done
STATE="$LOOP_DIR/bin/loop-state"
MAIN="$TMP/app" WT="$TMP/app/.claude/worktrees/EX-1"
echo "app $MAIN main repo:app" > "$LOOP_DIR/repos"
git init -q "$MAIN"
mkdir "$MAIN/backend" "$TMP/outside"
printf 'ALPHA=demo' > "$MAIN/.env.example"
printf '# b\n' > "$MAIN/backend/.env.example"
printf 'SECRET=1\n' > "$TMP/outside/.env.example"
ln -s "$TMP/outside" "$MAIN/linked"
echo readme > "$MAIN/README.md"
git -C "$MAIN" add -A && git -C "$MAIN" commit -qm init
git -C "$MAIN" worktree add -q -b ex-1 "$WT"
printf 'SECRET=real\n' > "$WT/.env"
add() { "$LOOP_DIR/bin/loop-env-example" "$@" 2>/dev/null; }
errs() { add "${@:2}" >/dev/null && fail "$1: expected an error" || ok; }

errs "a task the Loop does not know" EX-1 .env.example BETA
"$STATE" set EX-1 working repo=app
eq "a missing key is added" "$(add EX-1 .env.example BETA)" "added BETA"
eq "the file keeps its lines and gains the key with no value" "$(cat "$WT/.env.example")" "$(printf 'ALPHA=demo\nBETA=')"
eq "a key that is there is kept" "$(add EX-1 .env.example ALPHA)" "kept ALPHA"
eq "the file is staged" "$(git -C "$WT" diff --cached --name-only)" ".env.example"
eq "a nested template works" "$(add EX-1 backend/.env.example GAMMA)" "added GAMMA"
errs "a value is refused" EX-1 .env.example "DELTA=secret"
errs "a lower-case name is refused" EX-1 .env.example delta
errs "a real .env is refused" EX-1 .env DELTA
errs "another file is refused" EX-1 README.md DELTA
errs "an absolute path is refused" EX-1 "$WT/.env.example" DELTA
errs "a path that climbs out is refused" EX-1 ../../../.env.example DELTA
errs "a path through a link is refused" EX-1 linked/.env.example DELTA
errs "a bad key stops the whole call" EX-1 .env.example DELTA "X Y"
eq "nothing refused was written" "$(cat "$WT/.env.example" "$WT/.env" "$TMP/outside/.env.example")" "$(printf 'ALPHA=demo\nBETA=\nSECRET=real\nSECRET=1')"
"$STATE" set EX-1 merged
errs "a merged task is refused" EX-1 .env.example DELTA

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
