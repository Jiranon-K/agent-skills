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

REPO_DIR="$TMP/repo"
git init -q "$REPO_DIR"
cd "$REPO_DIR" || exit 1
git config user.name t; git config user.email t@t
echo one > code; git add code; git commit -qm one
printf '#!/bin/bash\necho ran >> "%s/runs"\necho suite green\n' "$TMP" > "$TMP/suite"
printf '#!/bin/bash\necho ran >> "%s/runs"\nexit 1\n' "$TMP" > "$TMP/red"
chmod +x "$TMP/suite" "$TMP/red"
runs() { wc -l < "$TMP/runs" | tr -d ' '; }

"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
SECOND=$("$HEAVY" --once "$TMP/suite" 2>&1)
eq "a pass on the same commit is not run again" "$(runs)" "1"
case "$SECOND" in *"already passed on tree"*"suite green"*) ok ;; *) fail "the reused pass shows its output: $SECOND" ;; esac
"$HEAVY" "$TMP/suite" >/dev/null 2>&1
eq "without --once it always runs" "$(runs)" "2"
"$HEAVY" --once "$TMP/suite" other >/dev/null 2>&1
eq "another command runs" "$(runs)" "3"
echo two > code
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1; "$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "uncommitted changes are never shared" "$(runs)" "5"
git commit -qam two
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "a new commit runs again" "$(runs)" "6"
touch untracked
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "an untracked file runs again" "$(runs)" "7"
rm untracked
eq "a failure keeps its exit code" "$(code "$HEAVY" --once "$TMP/red")" "1"
eq "a failure is never shared" "$(code "$HEAVY" --once "$TMP/red")" "1"
eq "both failing runs ran" "$(runs)" "9"
eq "--once without a command is a usage error" "$(code "$HEAVY" --once)" "2"
find "$LOOP_DIR/state/heavy-pass" -type f -exec touch -t 202001010000 {} +
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "an old pass runs again" "$(runs)" "10"

mkdir "$TMP/bin"
printf '#!/bin/sh\necho "CI=${CI:-unset}"\n' > "$TMP/bin/yarn"
chmod +x "$TMP/bin/yarn"
ci() { env -u CI PATH="$TMP/bin:$PATH" CLAUDE_CODE_REMOTE="$1" "$HEAVY" yarn "$2"; }
eq "yarn test in a cloud session runs with CI=true" "$(ci true test)" "CI=true"
eq "yarn test on a machine of one's own keeps CI" "$(ci "" test)" "CI=unset"
eq "another yarn command keeps CI" "$(ci true lint)" "CI=unset"

echo "loop-heavy: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
