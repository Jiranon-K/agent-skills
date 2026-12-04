#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop"
HEAVY="$REPO/loop/bin/loop-heavy"
LOG="$LOOP_DIR/state/heavy.tsv"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
code() { "$@" >/dev/null 2>&1; echo $?; }

eq "the command's output passes through" "$("$HEAVY" echo hello)" "hello"
eq "the command's exit code is kept" "$(code "$HEAVY" sh -c 'exit 3')" "3"
eq "the lock is released after the run" "$([ -d "$LOOP_DIR/state/heavy.lock" ] && echo held || echo free)" "free"
eq "each run adds one line to heavy.tsv" "$(wc -l < "$LOG" | tr -d ' ')" "2"
eq "the line holds waited, ran, exit and command" "$(tail -1 "$LOG" | cut -f3,5,6)" "$(printf '0\t3\tsh -c exit 3')"
eq "no command is a usage error" "$(code "$HEAVY")" "2"

echo "loop-heavy: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
