#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
HOOK="$(pwd)/loop/terminal/refuse-ask"

TMP=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP"' EXIT
OWN="$TMP/web/.claude/worktrees/EX-1"
mkdir -p "$OWN"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
ask() {
  python3 -I -c 'import json, sys; print(json.dumps({"tool_name": "Bash", "tool_input": {"command": sys.argv[1]}}))' "$2" \
    | CLAUDE_PROJECT_DIR="$1" "$HOOK"
}
silent() { local out; out=$(ask "$2" "$3"); [ -z "$out" ] && ok || fail "$1: got '$out'"; }
told() { case "$(ask "$OWN" "$2")" in *'"deny"'*"without the folder: $3\""*) ok ;; *) fail "$1" ;; esac; }

told "its own folder" "git -C $OWN diff --stat origin/develop...HEAD" "git diff --stat origin/develop...HEAD"
told "a quoted path" "git -C '$OWN' status" "git status"
told "a dot" "git -C . status --short" "git status --short"
told "inside a longer command" "ls; git -C $OWN log -1" "ls; git log -1"
silent "another repo is left to the deny rule" "$OWN" "git -C $TMP/web log -1"
silent "plain git passes" "$OWN" "git status"
silent "a session in a main checkout is left alone" "$TMP/web" "git -C $TMP/web log -1"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
