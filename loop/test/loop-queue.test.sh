#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" AGENT="$TMP/agent" CALLS="$TMP/calls"
export LOOP_ORCA_BIN="$LOOP_DIR/bin/loop-orca" LOOP_NEXT_BIN="$LOOP_DIR/bin/loop-next"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }

mkdir -p "$LOOP_DIR/bin" "$LOOP_DIR/state/tickets" "$TMP/web/.claude/worktrees/EX-1"
echo "web $TMP/web develop" > "$LOOP_DIR/repos"
for script in loop-state loop-queue; do ln -s "$REPO/loop/bin/$script" "$LOOP_DIR/bin/$script"; done
printf '#!/bin/bash\necho "orca $*" >> "$CALLS"\n[ "$1" != agent ] || cat "$AGENT"\n' > "$LOOP_DIR/bin/loop-orca"
printf '#!/bin/bash\necho next >> "$CALLS"\n' > "$LOOP_DIR/bin/loop-next"
printf '#!/bin/bash\n[ "$1" = EX-3 ] && { echo "BLOCKED a conflict"; exit; }\necho "a line"; echo READY\n' > "$LOOP_DIR/bin/loop-watch"
chmod +x "$LOOP_DIR/bin/"*
QUEUE="$LOOP_DIR/bin/loop-queue"
ticket() { printf '%s\n' "${@:3}" > "$LOOP_DIR/state/tickets/$1"; touch -t "$2" "$LOOP_DIR/state/tickets/$1"; }
field() { "$LOOP_DIR/bin/loop-state" get "$1" "$2"; }
refused() { local out; out=$("$QUEUE" back "$2" "$3" 2>&1) && fail "$1: expected a refusal"; case "$out" in *"$4"*) ok ;; *) fail "$1: got '$out'" ;; esac; }

eq "nothing waits" "$("$QUEUE" list)" ""
open="status=mr-open" web="repo=web"
ticket EX-1 202601021000 "$open" "$web" "mr=https://x/1" ui=yes session=s1 verdict=PASS verdict_patch=abc verdict_notes=def
ticket EX-2 202601011000 "$open" "$web" "mr=https://x/2" host=book
ticket EX-3 202601031000 "$open" "$web" "mr=https://x/3"
ticket EX-4 202601011000 "$open" "$web" "mr=https://x/4" rota=yes
ticket EX-5 202601011000 status=working "$web"
eq "the longest wait comes first, with the gate, without rota or running tasks" "$("$QUEUE" list)" \
"EX-2 repo=web ui=no host=book mr=https://x/2 gate=READY
EX-1 repo=web ui=yes host=here mr=https://x/1 gate=READY
EX-3 repo=web ui=no host=here mr=https://x/3 gate=BLOCKED a conflict"

echo "the total is wrong" > "$TMP/failed.md"
: > "$TMP/empty.md"
echo "working 1" > "$AGENT"
refused "a busy Worker" EX-1 "$TMP/failed.md" "is busy"
refused "an empty text" EX-1 "$TMP/empty.md" "is empty"
refused "a missing file" EX-1 "$TMP/none.md" "cannot read"
refused "a task with no session" EX-3 "$TMP/failed.md" "no Worker session"
refused "a task that is not open" EX-5 "$TMP/failed.md" "not mr-open"
refused "an unknown task" EX-9 "$TMP/failed.md" "no loop-state"
refused "a key that is a command" 'EX-1;id' "$TMP/failed.md" "bad task key"
refused "a helper nobody configured" EX-2 "$TMP/failed.md" "no helper 'book'"
eq "a refusal changes nothing" "$(field EX-1 status) $(field EX-1 verdict) $(ls "$LOOP_DIR/state")" "mr-open PASS tickets"

echo "done 9" > "$AGENT"; : > "$CALLS"
eq "an idle Worker takes it back" "$("$QUEUE" back EX-1 "$TMP/failed.md")" "EX-1 is back with its Worker"
eq "the old verdict is gone, the session and MR stay" "$(field EX-1 status)/$(field EX-1 verdict)$(field EX-1 verdict_patch)/$(field EX-1 session)/$(field EX-1 mr)" "working//s1/https://x/1"
eq "the owner's words are kept" "$(cat "$LOOP_DIR/state/owner-test-EX-1.md")" "the total is wrong"
eq "the idle session closes, then a run starts" "$(grep -E 'close|next' "$CALLS")" "orca close $TMP/web/.claude/worktrees/EX-1
next"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
