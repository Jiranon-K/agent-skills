#!/bin/bash
set -u
cd "$(dirname "$0")/.."

[ $# -gt 0 ] && SUITES=("${@/#/loop/test/}") && SUITES=("${SUITES[@]/%/.test.sh}")
[ $# -gt 0 ] || SUITES=($(ls -S loop/test/*.test.sh scripts/*.test.sh))
JOBS="${TEST_JOBS:-$(getconf _NPROCESSORS_ONLN)}"
export TEST_LOGS=$(mktemp -d)
trap 'rm -rf "$TEST_LOGS"' EXIT

run_suite() {
  local log="$TEST_LOGS/$(basename "$1").log" start=$SECONDS
  if bash "$1" > "$log" 2>&1 < /dev/null; then echo "ok      $1 $((SECONDS - start))s"; return; fi
  echo "FAILED  $1 $((SECONDS - start))s"
  grep -a 'FAIL' "$log" || tail -n 20 "$log"
  touch "$TEST_LOGS/failed"
}
export -f run_suite

printf '%s\n' "${SUITES[@]}" | xargs -P "$JOBS" -I {} bash -c 'run_suite "$1"' _ {}
[ ! -e "$TEST_LOGS/failed" ]
