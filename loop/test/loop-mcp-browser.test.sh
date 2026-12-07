#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
MCP="$(pwd)/loop/bin/loop-mcp-browser"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" PATH="$TMP/bin:$PATH" CALLS="$TMP/calls"
AUTH="$LOOP_DIR/state/auth"
mkdir -p "$AUTH" "$TMP/bin"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { grep -qF -- "$3" "$2" 2>/dev/null && ok || fail "$1: '$3' not in $2"; }
lacks() { grep -qF -- "$3" "$2" 2>/dev/null && fail "$1: '$3' is in $2" || ok; }
code() { "$@" >/dev/null 2>&1; echo $?; }
mode() { python3 -I -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777))' "$1"; }
field() { python3 -I -c 'import json,sys; print(sorted(item[sys.argv[2]] for item in json.load(open(sys.argv[1]))[sys.argv[3]]))' "$AUTH/mcp.json" "$2" "$1"; }

echo '{"cookies":[{"name":"a"}],"origins":[{"origin":"http://localhost:4200"}]}' > "$AUTH/app-local.json"
echo '{"cookies":[{"name":"b"}],"origins":[{"origin":"https://staging.example.com"}]}' > "$AUTH/app-staging.json"
echo '{"cookies":[{"name":"old"}],"origins":[]}' > "$AUTH/app-local.json.stale"
echo '{"browser":{}}' > "$AUTH/app-local.cli.json"
echo 'if (location.origin === "x") {}' > "$AUTH/app-local.init.js"
printf '#!/bin/bash\nprintf "%%s\\n" "$@" > "$CALLS"\n' > "$TMP/bin/npx"
chmod +x "$TMP/bin/npx"

eq "merge exits 0" "$(code "$MCP" merge)" "0"
eq "merge keeps the cookies of every site" "$(field cookies name)" "['a', 'b']"
eq "merge keeps the storage of every site" "$(field origins origin)" "['http://localhost:4200', 'https://staging.example.com']"
eq "the merged state is private" "$(mode "$AUTH/mcp.json")" "0o600"
"$MCP" merge
eq "a second merge does not read itself" "$(field cookies name)" "['a', 'b']"

"$MCP" serve >/dev/null 2>&1
has "serve runs the pinned Playwright MCP" "$CALLS" "@playwright/mcp@"
has "serve is headless" "$CALLS" "--headless"
has "serve is isolated" "$CALLS" "--isolated"
has "serve signs in with the merged state" "$CALLS" "$AUTH/mcp.json"
has "serve adds each site's init script" "$CALLS" "$AUTH/app-local.init.js"
has "serve writes output under state" "$CALLS" "$LOOP_DIR/state/mcp-browser"
"$MCP" serve --window >/dev/null 2>&1
lacks "the window server is not headless" "$CALLS" "--headless"
eq "an unknown serve mode is a usage error" "$(code "$MCP" serve --other)" "2"
eq "no command is a usage error" "$(code "$MCP")" "2"

echo "loop-mcp-browser: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
