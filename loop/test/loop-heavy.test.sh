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

echo "LOOP_RECORDS_web_app='^(features/[^/]+/progress/|docs/post-mortems/)'" > "$LOOP_DIR/config.sh"
export LOOP_HEAVY_REPO=web-app
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
before=$(runs)
mkdir -p features/one/progress docs/post-mortems
echo done > features/one/progress/run.md; echo why > docs/post-mortems/one.md
git add .; git commit -qm record
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "a commit of record files only keeps the pass" "$(runs)" "$before"
"$HEAVY" --once bash "$TMP/suite" >/dev/null 2>&1
eq "bash in front of the same script is the same command" "$(runs)" "$before"
echo plan > features/one/stories.md; git add .; git commit -qm stories
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "a file outside the pattern runs again" "$(runs)" "$((before + 1))"
echo three > code; echo more >> features/one/progress/run.md; git commit -qam both
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "code beside a record runs again" "$(runs)" "$((before + 2))"
echo late >> features/one/progress/run.md; git commit -qam late
LOOP_HEAVY_REPO=other "$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "a repo without the pattern counts every file" "$(runs)" "$((before + 3))"
echo dirty >> features/one/progress/run.md
"$HEAVY" --once "$TMP/suite" >/dev/null 2>&1
eq "an uncommitted record is never shared" "$(runs)" "$((before + 4))"
git checkout -q .

mkdir "$TMP/bin"
printf '#!/bin/sh\necho "CI=${CI:-unset}"\n' > "$TMP/bin/yarn"
chmod +x "$TMP/bin/yarn"
ci() { env -u CI PATH="$TMP/bin:$PATH" CLAUDE_CODE_REMOTE="$1" "$HEAVY" yarn "$2"; }
eq "yarn test in a cloud session runs with CI=true" "$(ci true test)" "CI=true"
eq "yarn test on a machine of one's own keeps CI" "$(ci "" test)" "CI=unset"
eq "another yarn command keeps CI" "$(ci true lint)" "CI=unset"

printf '#!/bin/bash\necho "${PYTEST_ADDOPTS:-none} ${PYTHONPATH:-none}"\n' > init.sh
chmod +x init.sh
printf '#!/bin/bash\necho "$*" >> "%s/pip"\nexit "${PIP_EXIT:-0}"\n' "$TMP" > "$TMP/bin/python3"
chmod +x "$TMP/bin/python3"
export PATH="$TMP/bin:$PATH"
unset PYTEST_ADDOPTS PYTHONPATH
eq "a repo with no workers set runs as before" "$("$HEAVY" ./init.sh)" "none none"
echo 'LOOP_PYTEST_WORKERS_my_repo=4' > "$LOOP_DIR/config.sh"
eq "the workers of another repo do not count" "$("$HEAVY" ./init.sh)" "none none"
echo 'LOOP_PYTEST_WORKERS_repo=4' > "$LOOP_DIR/config.sh"
eq "a failed install still runs the suite, in one process" "$(PIP_EXIT=1 "$HEAVY" ./init.sh 2>/dev/null)" "none none"
eq "init.sh gets the workers and the plugin folder" "$("$HEAVY" ./init.sh)" "-n 4 $LOOP_DIR/pytest-xdist"
"$HEAVY" ./init.sh >/dev/null
eq "the plugin is installed once" "$(wc -l < "$TMP/pip" | tr -d ' ')" "2"
eq "options that are already set stay" "$(PYTEST_ADDOPTS=-x "$HEAVY" ./init.sh)" "-x -n 4 $LOOP_DIR/pytest-xdist"
eq "a suite that shares one database stays in one process" "$("$HEAVY" sh -c 'echo "${PYTEST_ADDOPTS:-none}"' tests/db)" "none"
git add -A; git commit -qm init
git worktree add -q "$TMP/EX-1"
eq "a worktree counts as its repo" "$(cd "$TMP/EX-1" && "$HEAVY" ./init.sh)" "-n 4 $LOOP_DIR/pytest-xdist"

echo "loop-heavy: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
