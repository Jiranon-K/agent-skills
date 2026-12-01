#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
BROWSER="$(pwd)/loop/bin/loop-browser"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" CALLS="$TMP/calls"
mkdir -p "$LOOP_DIR/state/auth" "$TMP/bin"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { grep -qF -- "$3" "$2" 2>/dev/null && ok || fail "$1: '$3' not in $2"; }
lacks() { grep -qF -- "$3" "$2" 2>/dev/null && fail "$1: '$3' is in $2" || ok; }

cat > "$LOOP_DIR/test-sites" <<'SITES'
app-local localhost:4200 full
app-staging staging.example.com test-data
app-prod app.example.com owner-login
app-none localhost:4500 full
SITES
for site in app-local app-staging; do
  echo '{"browser":{"launchOptions":{"channel":"chrome"},"contextOptions":{"storageState":"x"}}}' > "$LOOP_DIR/state/auth/$site.cli.json"
done
cat > "$TMP/bin/fake-cli" <<'CLI'
#!/bin/bash
printf '%s\n' "$*" >> "$CALLS"
CLI
chmod +x "$TMP/bin/fake-cli"
echo "LOOP_BROWSER_CLI='$TMP/bin/fake-cli'" > "$LOOP_DIR/config.sh"
echo 'LOOP_BROWSER="/Applications/Example.app"' >> "$LOOP_DIR/config.sh"
OUT="$LOOP_DIR/state/e2e-EX-1"
launch() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["browser"]["launchOptions"])' "$OUT/cli.json"; }

"$BROWSER" EX-1 open app-local /home >/dev/null 2>&1; eq "open exits 0" "$?" 0
has "open goes to the site" "$CALLS" "-s=loop-EX-1 open http://localhost:4200/home"
lacks "open is headless by default" "$CALLS" "--headed"
eq "the config is headless" "$(launch)" "{'channel': 'chrome', 'headless': True}"
"$BROWSER" EX-1 open app-local --window >/dev/null 2>&1
has "--window opens a window" "$CALLS" "--headed"
eq "a window uses LOOP_BROWSER" "$(launch)" "{'headless': False, 'executablePath': '/Applications/Example.app'}"
"$BROWSER" EX-1 open app-staging >/dev/null 2>&1
has "a remote host is https" "$CALLS" "open https://staging.example.com"

: > "$CALLS"
"$BROWSER" EX-1 open app-none >/dev/null 2>&1; eq "a site without a session is refused" "$?" 1
"$BROWSER" EX-1 open app-prod >/dev/null 2>&1; eq "production is refused" "$?" 1
for url in https://app.example.com/x https://elsewhere.example.com localhost:4200 file:///etc/hosts https://localhost:4200@elsewhere.example.com; do
  "$BROWSER" EX-1 goto "$url" >/dev/null 2>&1; eq "goto $url is refused" "$?" 1
done
for command in cookie-list localstorage-list sessionstorage-get state-save request-headers response-body install-browser; do
  "$BROWSER" EX-1 "$command" x >/dev/null 2>&1; eq "$command is refused" "$?" 1
done
"$BROWSER" EX-1 eval '() => document.cookie' >/dev/null 2>&1; eq "eval of a cookie is refused" "$?" 1
"$BROWSER" EX-1 eval '() => sessionStorage.length' >/dev/null 2>&1; eq "eval of storage is refused" "$?" 1
"$BROWSER" '../x' snapshot >/dev/null 2>&1; eq "a path as a task is refused" "$?" 1
eq "nothing refused reached the CLI" "$(cat "$CALLS")" ""

"$BROWSER" EX-1 goto 'http://localhost:4200/a?b=1' >/dev/null 2>&1; eq "goto a test host" "$?" 0
"$BROWSER" EX-1 click e2 >/dev/null 2>&1; has "other commands pass through" "$CALLS" "-s=loop-EX-1 click e2"

"$BROWSER" EX-1 trace-zip >/dev/null 2>&1; eq "no trace to zip" "$?" 1
mkdir -p "$OUT/traces/resources"
touch "$OUT/traces/trace-1.trace" "$OUT/traces/trace-1.network" "$OUT/traces/resources/a.txt"
"$BROWSER" EX-1 trace-zip >/dev/null 2>&1; eq "trace-zip exits 0" "$?" 0
eq "trace.zip holds the trace" "$(unzip -Z1 "$OUT/trace.zip" | sort | tr '\n' ' ')" "resources/a.txt trace.network trace.trace "

echo "loop-browser: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
