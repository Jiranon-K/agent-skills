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
    printf "%s" "$hex" | xxd -r -p > "$STORE/$(name "$service $account")"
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

OUT=$("$LOGIN" list); eq "list exits 0" "$?" 0
lacks "list hides the password" "$OUT" "p a"
eq "list shows a stored account" "$(grep -c "^app-dev .*account stored" <<< "$OUT")" 1
eq "list shows a missing account" "$(grep -c "^app-stg .*no account" <<< "$OUT")" 1
eq "list shows a shared account and its target" "$(grep -c "^app-shared .*account stored (app-staging) *bot 000 TEST BOT" <<< "$OUT")" 1
eq "list shows production" "$(grep -c "^app-prod .*owner logs in" <<< "$OUT")" 1

echo "loop-login: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
