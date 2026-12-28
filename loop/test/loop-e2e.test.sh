#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
cleanup() {
  for pid in $(lsof -nP -t -iTCP:"$LOOP_E2E_PORT" -sTCP:LISTEN 2>/dev/null); do kill "$pid" 2>/dev/null; done
  rm -rf "$TMP"
}
trap cleanup EXIT
export LOOP_DIR="$TMP/loop" LOOP_E2E_REPO=app LOOP_E2E_POLL=1 LOOP_E2E_BOOT=30 LOOP_E2E_SETTLE=0
export LOOP_E2E_PORT=$(python3 -I -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
E2E="$REPO/loop/bin/loop-e2e"
LOCK="$LOOP_DIR/state/e2e.lock"
STUB="$TMP/stub.py"
mkdir -p "$LOOP_DIR/state" "$TMP/a" "$TMP/b"
echo "site-a" > "$TMP/a/marker.txt"
echo "site-b" > "$TMP/b/marker.txt"

cat > "$STUB" <<'PY'
import http.server, socketserver, sys
socketserver.TCPServer.allow_reuse_address = True
with socketserver.TCPServer(("localhost", int(sys.argv[1])), http.server.SimpleHTTPRequestHandler) as server:
    print("Compiled successfully.", flush=True)
    server.serve_forever()
PY
export LOOP_E2E_SERVE="python3 -I $STUB $LOOP_E2E_PORT"
FETCH="curl -s http://localhost:$LOOP_E2E_PORT/marker.txt"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
code() { "$@" >/dev/null 2>&1; echo $?; }
port_busy() { lsof -nP -t -iTCP:"$LOOP_E2E_PORT" -sTCP:LISTEN >/dev/null 2>&1 && echo busy || echo free; }
lock_state() { [ -d "$LOCK" ] && echo held || echo free; }
wait_for_port() { local i=0; while [ "$(port_busy)" = free ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }

eq "the command sees the served folder" "$("$E2E" EX-1 --serve "$TMP/a" $FETCH)" "site-a"
eq "the server is stopped after the run" "$(port_busy)" "free"
eq "the lock is freed after the run" "$(lock_state)" "free"
eq "the command's exit code is kept" "$(code "$E2E" EX-1 --serve "$TMP/a" sh -c 'exit 4')" "4"
eq "a failed command still stops the server" "$(port_busy)" "free"
eq "each run adds a line to e2e.tsv" "$(wc -l < "$LOOP_DIR/state/e2e.tsv" | tr -d ' ')" "2"
eq "the line holds task, exit and command" "$(tail -1 "$LOOP_DIR/state/e2e.tsv" | cut -f2,5,6)" "$(printf 'EX-1\t4\tsh -c exit 4')"

"$E2E" EX-1 --serve "$TMP/a" sh -c "sleep 2; $FETCH" > "$TMP/out-a" 2>"$TMP/err-a" &
first=$!
sleep 0.5
"$E2E" EX-2 --serve "$TMP/b" sh -c "$FETCH" > "$TMP/out-b" 2>"$TMP/err-b" &
second=$!
wait "$first"; first_code=$?
wait "$second"; second_code=$?
eq "two runs at once both pass" "$first_code $second_code" "0 0"
eq "the first run serves its own folder" "$(cat "$TMP/out-a")" "site-a"
eq "the second run waits, then serves its own folder" "$(cat "$TMP/out-b")" "site-b"
eq "the second run said it waited" "$(grep -c 'waiting for the e2e port' "$TMP/err-b")" "1"

"$E2E" EX-1 --serve "$TMP/a" sleep 30 >/dev/null 2>&1 &
stopped=$!
wait_for_port
sleep 0.5
kill -TERM "$stopped"
wait "$stopped"; stopped_code=$?
eq "a stopped run exits 143" "$stopped_code" "143"
eq "a stopped run stops its server" "$(port_busy)" "free"
eq "a stopped run frees the lock" "$(lock_state)" "free"

set -m
(cd "$TMP/b" && exec python3 -I "$STUB" "$LOOP_E2E_PORT") >/dev/null 2>&1 &
orphan=$!
set +m
wait_for_port
mkdir -p "$LOCK"
echo 999999 > "$LOCK/owner"
echo "$orphan" > "$LOCK/server"
eq "a lock left by a killed run is taken over" "$("$E2E" EX-1 --serve "$TMP/a" $FETCH 2>/dev/null)" "site-a"
eq "the killed run's server is stopped" "$(kill -0 "$orphan" 2>/dev/null && echo alive || echo gone)" "gone"

(cd "$TMP/b" && exec python3 -I "$STUB" "$LOOP_E2E_PORT") >/dev/null 2>&1 &
foreign=$!
wait_for_port
eq "a server outside loop-e2e keeps the port busy" "$(LOOP_E2E_WAIT=2 code "$E2E" EX-1 --serve "$TMP/a" true)" "75"
eq "a server outside loop-e2e is never killed" "$(kill -0 "$foreign" 2>/dev/null && echo alive || echo gone)" "alive"
eq "a busy port frees the lock" "$(lock_state)" "free"
kill "$foreign"; wait "$foreign" 2>/dev/null

eq "the login runs before the command, against the served port" "$(LOOP_E2E_LOGIN_app="$FETCH > login.txt" "$E2E" EX-1 --serve "$TMP/a" cat "$TMP/a/login.txt")" "site-a"
eq "the login gets the repo's environment" "$(LOOP_E2E_ENV_app='SITE=local' LOOP_E2E_LOGIN_app='echo $SITE > env.txt' "$E2E" EX-1 --serve "$TMP/a" cat "$TMP/a/env.txt")" "local"
eq "a failed login stops the run" "$(LOOP_E2E_LOGIN_app='exit 1' code "$E2E" EX-1 --serve "$TMP/a" true)" "1"
eq "a failed login stops the server" "$(port_busy)" "free"
cat > "$TMP/slow.py" <<'PY'
import http.server
import sys
import time

started = time.time()


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if 1 < time.time() - started < 5:
            time.sleep(5 - (time.time() - started))
        super().do_GET()

    def log_message(self, *arguments):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Handler)
print("Compiled successfully.", flush=True)
server.serve_forever()
PY
eq "a server that hangs after its first compile is waited for" "$(LOOP_E2E_SETTLE=3 LOOP_E2E_SERVE="python3 -I $TMP/slow.py $LOOP_E2E_PORT" "$E2E" EX-1 --serve "$TMP/a" curl -s -m 1 "http://localhost:$LOOP_E2E_PORT/marker.txt")" "site-a"

eq "a server that fails to compile exits 70" "$(LOOP_E2E_SERVE='echo Failed to compile; sleep 30' code "$E2E" EX-1 --serve "$TMP/a" true)" "70"
eq "a failed compile frees the lock" "$(lock_state)" "free"
eq "a run with no task and command is a usage error" "$(code "$E2E" EX-1)" "2"

LOOP_E2E_LOGIN_app="touch $TMP/a/hold-login.txt" "$E2E" EX-3 --serve "$TMP/a" --hold > "$TMP/out-hold" 2>&1 &
holder=$!
wait_for_port
sleep 1
eq "a hold serves the folder" "$($FETCH)" "site-a"
eq "a hold prints the URL to walk" "$(grep -c "http://localhost:$LOOP_E2E_PORT serves" "$TMP/out-hold")" "1"
eq "a hold runs no login" "$([ -e "$TMP/a/hold-login.txt" ] && echo ran || echo skipped)" "skipped"
eq "a hold keeps the lock" "$(lock_state)" "held"
eq "release ends the hold" "$(code "$E2E" EX-3 --release)" "0"
wait "$holder"; hold_code=$?
eq "a released hold exits 0" "$hold_code" "0"
eq "a released hold stops the server" "$(port_busy)" "free"
eq "a released hold frees the lock" "$(lock_state)" "free"
eq "a hold ends by itself after its seconds" "$(code "$E2E" EX-3 --serve "$TMP/a" --hold 1)" "0"
eq "a timed-out hold stops the server" "$(port_busy)" "free"
eq "a hold with a bad time is a usage error" "$(code "$E2E" EX-3 --serve "$TMP/a" --hold soon)" "2"

mkdir -p "$TMP/bin" "$TMP/app/pw"
cat > "$TMP/bin/yarn" <<'YARN'
#!/bin/bash
while [ $# -gt 0 ]; do
  case "$1" in -c|--config) config="$2"; shift ;; --config=*) config="${1#--config=}" ;; esac
  shift
done
exec node --input-type=module -e '
  const { default: c } = await import(process.argv[1]);
  const p = c.projects[0];
  console.log([c.testDir, p.testDir, p.expect.timeout, p.use.actionTimeout, p.use.baseURL, c.retries, c.timeout].join(" "));
' "file://$config"
YARN
chmod +x "$TMP/bin/yarn"
cat > "$TMP/app/pw/pw.config.mjs" <<'CONFIG'
export default {
  testDir: "./tests", retries: 2, timeout: 120000, expect: { timeout: 15000 }, use: { actionTimeout: 20000 },
  projects: [{ name: "chromium", use: { baseURL: "http://app" } }],
};
CONFIG
base_run() { (cd "$TMP/app" && PATH="$TMP/bin:$PATH" "$E2E" EX-4 --base "$TMP/b" "$@"); }
quick="$TMP/app/pw/tests $TMP/app/pw/tests 5000 5000 http://app 0 30000"
eq "--base shortens the waits of the repo's Playwright config" "$(base_run yarn playwright test -c pw/pw.config.mjs a.spec.ts)" "$quick"
eq "--base reads --config= too" "$(base_run yarn playwright test --config=pw/pw.config.mjs)" "$quick"
eq "--base serves the folder and gives other commands the wait" "$(base_run sh -c "$FETCH; echo \$LOOP_WAIT_MS")" "$(printf 'site-b\n5000')"
eq "--base with a missing config stops" "$(code base_run yarn playwright test -c none.ts)" "1"
eq "a missing config leaves the port free" "$(lock_state)" "free"
eq "--serve leaves the waits alone" "$("$E2E" EX-4 --serve "$TMP/a" sh -c 'echo "${LOOP_WAIT_MS:-none}"')" "none"

echo "loop-e2e: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
