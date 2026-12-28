#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
LOGIN="$(pwd)/loop/bin/loop-login"

TMP=$(mktemp -d)
trap "rm -rf \"$TMP\"" EXIT
export LOOP_DIR="$TMP/loop" STORE="$TMP/store" CLIPBOARD="$TMP/clipboard" LOOP_LOGIN_CLEAR_SECONDS=1
mkdir -p "$LOOP_DIR" "$STORE" "$TMP/bin"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected [$3], got [$2]"; }
lacks() { case "$2" in *"$3"*) fail "$1: output holds [$3]" ;; *) ok ;; esac; }

cat > "$LOOP_DIR/test-sites" <<"SITES"
# site host access
app-dev app-dev.example.com full
app-staging staging.example.com test-data
app-stg app-stg.example.com test-data
app-local localhost:3000 full
app-prod app.example.com owner-login
app-mislabelled developer.example.com full
app-contest contest.example.com test-data
app-typo qa.example.com everything
app-tld example.dev full
app-shared localhost:4200 test-data app-staging bot 000 TEST BOT
app-borrows-prod localhost:4300 test-data app-prod
app-borrows-none localhost:4400 test-data nosuch
SITES
cat > "$TMP/bin/security" <<"SECURITY"
#!/bin/bash
name() { printf "%s" "$1" | tr -c "A-Za-z0-9.-" "_"; }
if [ "$1" = "-i" ]; then
  while read -r _ _ _ service _ account _ hex; do
    service=${service//\"/} account=${account//\"/}
    python3 -I -c "import sys; sys.stdout.buffer.write(bytes.fromhex(sys.argv[1]))" "$hex" > "$STORE/$(name "$service $account")"
  done
  exit 0
fi
cat "$STORE/$(name "$3 $5")" 2>/dev/null || exit 44
SECURITY
cat > "$TMP/bin/osascript" <<"OSASCRIPT"
#!/bin/bash
case "$*" in
  *"display dialog"*hidden) [ -n "${CANCEL:-}" ] && exit 1; printf "%s\n" "${ANSWER_PASSWORD-}" ;;
  *"display dialog"*shown) printf "%s\n" "${ANSWER_USERNAME-}" ;;
  *changeCount\)*) : > "$CLIPBOARD" ;;
  *) cat > "$CLIPBOARD"; echo 7 ;;
esac
OSASCRIPT
chmod +x "$TMP/bin/security" "$TMP/bin/osascript"
export PATH="$TMP/bin:$PATH" ANSWER_USERNAME="tester" ANSWER_PASSWORD='@p a"ss$1'

OUT=$(CANCEL=1 "$LOGIN" add app-dev 2>&1); eq "a cancelled window exits 1" "$?" 1
eq "a cancelled window stores nothing" "$(ls "$STORE")" ""
OUT=$(ANSWER_PASSWORD="" "$LOGIN" add app-dev 2>&1); eq "an empty password is refused" "$?" 1
eq "an empty password stores nothing" "$(ls "$STORE")" ""
OUT=$("$LOGIN" add app-dev 2>&1); eq "add exits 0" "$?" 0
lacks "add hides the password" "$OUT" "p a"
OUT=$("$LOGIN" copy app-dev username 2>&1); eq "copy username exits 0" "$?" 0
eq "username on the clipboard" "$(cat "$CLIPBOARD")" "tester"
OUT=$("$LOGIN" copy app-dev.example.com password 2>&1); eq "copy by host exits 0" "$?" 0
eq "password on the clipboard" "$(cat "$CLIPBOARD")" '@p a"ss$1'
lacks "copy hides the password" "$OUT" "p a"
sleep 2
eq "clipboard cleared" "$(cat "$CLIPBOARD")" ""

ANSWER_PASSWORD="other" "$LOGIN" add app-staging >/dev/null 2>&1; eq "add staging" "$?" 0
"$LOGIN" copy app-staging password >/dev/null 2>&1; eq "staging has its own account" "$(cat "$CLIPBOARD")" "other"
"$LOGIN" copy app-dev password >/dev/null 2>&1; eq "dev keeps its own account" "$(cat "$CLIPBOARD")" '@p a"ss$1'

"$LOGIN" copy app-shared password >/dev/null 2>&1; eq "a shared site uses the other account" "$(cat "$CLIPBOARD")" "other"
ANSWER_PASSWORD="newer" "$LOGIN" add app-shared >/dev/null 2>&1; eq "add on a shared site" "$?" 0
"$LOGIN" copy app-staging password >/dev/null 2>&1; eq "it stores the shared account" "$(cat "$CLIPBOARD")" "newer"

: > "$CLIPBOARD"
for site in app-prod app-mislabelled app-contest app-typo app-tld nosuch app-borrows-prod app-borrows-none; do
  "$LOGIN" add "$site" >/dev/null 2>&1; eq "refuses to store $site" "$?" 1
  "$LOGIN" copy "$site" password >/dev/null 2>&1; eq "refuses to copy $site" "$?" 1
done
eq "a refused copy leaves the clipboard" "$(cat "$CLIPBOARD")" ""
"$LOGIN" add app-local >/dev/null 2>&1; eq "stores a local site" "$?" 0
"$LOGIN" copy app-stg password >/dev/null 2>&1; eq "a site without an account fails" "$?" 1
"$LOGIN" copy app-dev secret >/dev/null 2>&1; eq "an unknown field is usage" "$?" 2

mkdir -p "$TMP/pw/node_modules/playwright"
echo "{}" > "$TMP/pw/package.json"
cat > "$TMP/pw/node_modules/playwright/index.js" <<"PLAYWRIGHT"
const fs = require("fs");
const url = { value: "" };
const field = (name) => ({
  first: () => field(name),
  isVisible: async () => url.value.endsWith("/login"),
  waitFor: async (options) => { if (options && options.state === "hidden" && process.env.REFUSE) throw new Error("timeout"); },
  fill: async (value) => fs.appendFileSync(process.env.TYPED, value + "\n"),
  press: async () => { if (process.env.REFUSE) answer(503, "POST", "https://api.example.com/login?token=secret"); },
  click: async () => { throw new Error("no prompt"); },
});
const mainFrame = { url: () => url.value };
const listeners = [];
const visit = (target) => { url.value = target; listeners.forEach((listener) => listener(mainFrame)); };
const responseListeners = [];
const answer = (status, method = "GET", target = "https://api.example.com/bots?page=1") => responseListeners.forEach((listener) => listener({
  status: () => status,
  url: () => target,
  request: () => ({ method: () => method, resourceType: () => "xhr", url: () => target }),
}));
const page = {
  on: (event, listener) => {
    if (event === "framenavigated") listeners.push(listener);
    if (event === "response") responseListeners.push(listener);
  },
  mainFrame: () => mainFrame,
  goto: async (target) => {
    visit(target);
    const state = process.env.SAVED_SESSION;
    if (!savedState || !target.endsWith("/home")) return { status: () => 200 };
    if (state === "bounces") { visit(target.replace("/home", "/login")); visit(target); }
    if (state === "ended" || state === "refreshed") answer(401);
    if (state === "refreshed") answer(200);
    return { status: () => (state === "limited" ? 429 : 200) };
  },
  url: () => url.value,
  waitForLoadState: async () => {},
  locator: (selector) => field(selector),
  getByText: () => field("later"),
  evaluate: async () => ({ auth: "session-storage-token" }),
};
const context = {
  newPage: async () => page,
  addInitScript: async () => {},
  storageState: async () => ({ cookies: [{ name: "t", value: "cookie-token" }], origins: [] }),
  close: async () => {},
};
let savedState = false;
const newContext = async (options) => { savedState = Boolean(options && options.storageState); return context; };
exports.chromium = { launch: async () => ({ newContext, close: async () => {} }) };
PLAYWRIGHT
export TYPED="$TMP/typed"
AUTH="$LOOP_DIR/state/auth"
"$LOGIN" session app-dev >/dev/null 2>&1; eq "session without its config fails" "$?" 1
cat > "$LOOP_DIR/config.sh" <<CONFIG
LOOP_PLAYWRIGHT="$TMP/pw"
LOOP_LOGIN_app_dev="/login /home $TMP/copied.json"
LOOP_LOGIN_app_shared="/login /home"
LOOP_LOGIN_app_stg="/login /home"
CONFIG
OUT=$(REFUSE=1 "$LOGIN" session app-dev 2>&1); eq "a refused login exits 1" "$?" 1
eq "a refused login says so" "$OUT" "loop-login: the site did not accept the account (/login 503)"
eq "a refused login saves nothing" "$(ls "$AUTH")" ""
OUT=$("$LOGIN" session app-dev 2>&1); eq "session exits 0" "$?" 0
eq "session says it logged in" "$OUT" "app-dev: logged in, session saved"
eq "session typed the stored password" "$(tail -1 "$TYPED")" '@p a"ss$1'
lacks "session hides the password" "$OUT" "p a"
mode() { python3 -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777))' "$1"; }
eq "the session folder is private" "$(mode "$AUTH")" 0o700
for file in app-dev.json app-dev.init.js; do eq "$file is private" "$(mode "$AUTH/$file")" 0o600; done
eq "the copy is private" "$(mode "$TMP/copied.json")" 0o600
eq "sessionStorage is saved" "$(grep -c session-storage-token "$AUTH/app-dev.init.js")" 1
eq "a login rebuilds the MCP storage state" "$(cmp -s <(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["cookies"])' "$AUTH/app-dev.json") <(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["cookies"])' "$AUTH/mcp.json") && echo same || echo differs)" "same"
eq "the MCP storage state is private" "$(mode "$AUTH/mcp.json")" 0o600
eq "no file holds the password" "$(grep -rlF '@p a' "$AUTH" | wc -l | tr -d ' ')" 0
: > "$TYPED"
eq "a working session is reused" "$("$LOGIN" session app-dev 2>&1)" "app-dev: session reused, no login"
eq "a reused session types nothing" "$(cat "$TYPED")" ""
eq "a session that bounces off the login page is replaced" "$(SAVED_SESSION=bounces "$LOGIN" session app-dev 2>&1)" "app-dev: logged in, session saved"
eq "a session check the site refuses is not a working session" "$(SAVED_SESSION=limited "$LOGIN" session app-dev 2>&1)" "app-dev: logged in, session saved"
eq "a session the API no longer accepts is replaced" "$(SAVED_SESSION=ended "$LOGIN" session app-dev 2>&1)" "app-dev: logged in, session saved"
eq "a session that refreshes its token is reused" "$(SAVED_SESSION=refreshed "$LOGIN" session app-dev 2>&1)" "app-dev: session reused, no login"
"$LOGIN" session app-shared >/dev/null 2>&1; eq "a shared site logs in with the other account" "$(tail -1 "$TYPED")" "newer"
"$LOGIN" session app-stg >/dev/null 2>&1; eq "a site without an account is refused" "$?" 1
for site in app-prod app-mislabelled app-borrows-prod nosuch; do "$LOGIN" session "$site" >/dev/null 2>&1; eq "refuses a session on $site" "$?" 1; done
eq "no lock is left" "$(ls -d "$AUTH"/*.lock 2>/dev/null)" ""

OUT=$("$LOGIN" list); eq "list exits 0" "$?" 0
lacks "list hides the password" "$OUT" "p a"
eq "list shows a stored account" "$(grep -c "^app-dev .*account stored" <<< "$OUT")" 1
eq "list shows a missing account" "$(grep -c "^app-stg .*no account" <<< "$OUT")" 1
eq "list shows a shared account and its target" "$(grep -c "^app-shared .*account stored (app-staging) *bot 000 TEST BOT" <<< "$OUT")" 1
eq "list shows production" "$(grep -c "^app-prod .*owner logs in" <<< "$OUT")" 1

mkdir -p "$TMP/linux"
for tool in bash awk tr cat mkdir chmod mv rm grep node python3 dirname readlink printf env ls date sleep base64; do
  found=$(command -v "$tool") && [ -x "$found" ] && ln -sf "$found" "$TMP/linux/$tool"
done
cat > "$TMP/linux/systemd-creds" <<"CREDS"
#!/bin/bash
[ "$2 $3" = "--user --name=loop-login" ] || exit 1
case "$1" in encrypt) { echo sealed; base64; } > "$5" ;; decrypt) awk "NR > 1" "$4" | base64 -d ;; esac
CREDS
chmod +x "$TMP/linux/systemd-creds"
typed_add() {
  python3 -I -c 'import os, pty, sys, time
answers = [part.encode() + b"\n" for part in sys.argv[2:4]]
pid, terminal = pty.fork()
if pid == 0:
    os.execve(sys.argv[1], [sys.argv[1], "add", sys.argv[4]], dict(os.environ, PATH=sys.argv[5]))
seen, sent = b"", 0
while True:
    try:
        chunk = os.read(terminal, 1024)
    except OSError:
        break
    if not chunk:
        break
    seen += chunk
    if sent < 2 and seen.rstrip().endswith((b"email:", b"password:")[sent]):
        time.sleep(0.2)
        os.write(terminal, answers[sent])
        sent += 1
sys.stdout.write(seen.decode(errors="replace"))
sys.exit(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]) if hasattr(os, "waitstatus_to_exitcode") else os.waitpid(pid, 0)[1] >> 8)' "$LOGIN" "$1" "$2" "$3" "$TMP/linux"
}
on_linux() { PATH="$TMP/linux" "$LOGIN" "$@"; }
on_linux add app-dev < /dev/null >/dev/null 2>&1; eq "Linux: add needs a terminal" "$?" 1
OUT=$(typed_add tester 'l!nux "p$1' app-dev); eq "Linux: add exits 0 ($OUT)" "$?" 0
lacks "Linux: add hides the password" "$OUT" 'l!nux'
SEALED="$LOOP_DIR/state/accounts"
eq "Linux: the folder is private" "$(mode "$SEALED")" 0o700
eq "Linux: the file is private" "$(mode "$SEALED/app-dev.example.com.password.cred")" 0o600
eq "Linux: no file holds the password" "$(grep -rlF 'l!nux' "$SEALED" | wc -l | tr -d ' ')" 0
rm -f "$AUTH"/app-dev.*; : > "$TYPED"
OUT=$(on_linux session app-dev 2>&1); eq "Linux: session exits 0 ($OUT)" "$?" 0
eq "Linux: session typed the stored password" "$(tail -1 "$TYPED")" 'l!nux "p$1'
eq "Linux: list shows the account" "$(on_linux list | grep -c "^app-dev .*account stored")" 1
eq "Linux: list shows a missing account" "$(on_linux list | grep -c "^app-stg .*no account")" 1
on_linux copy app-dev password >/dev/null 2>&1; eq "Linux: copy is refused" "$?" 1

echo "loop-login: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
