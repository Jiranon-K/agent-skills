#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
NEXT="$(pwd)/loop/bin/loop-next"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop"
mkdir -p "$LOOP_DIR/bin" "$LOOP_DIR/state"
printf '#!/bin/bash\npwd -P > "%s/run-cwd"\n' "$TMP" > "$LOOP_DIR/bin/loop-run.sh"
chmod +x "$LOOP_DIR/bin/loop-run.sh"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
wait_for() { local i; for i in 1 2 3 4 5 6 7 8 9 10; do [ -e "$1" ] && return 0; sleep 0.3; done; return 1; }

mkdir -p "$TMP/gone"
(cd "$TMP/gone" && rmdir "$TMP/gone" && "$NEXT" >/dev/null 2>&1)
wait_for "$TMP/run-cwd"
eq "the run starts in LOOP_DIR when the caller's folder is gone" "$(cat "$TMP/run-cwd" 2>/dev/null)" "$(cd "$LOOP_DIR" && pwd -P)"
grep -q getcwd "$LOOP_DIR/logs/runner.log" 2>/dev/null && fail "runner.log has a getcwd error" || ok

rm -f "$TMP/run-cwd"
touch "$LOOP_DIR/state/paused"
eq "paused starts nothing" "$("$NEXT")" "loop-next: the Loop is paused (/jk-loop:start resume)"
sleep 0.5
[ -e "$TMP/run-cwd" ] && fail "a paused Loop started a run" || ok

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
