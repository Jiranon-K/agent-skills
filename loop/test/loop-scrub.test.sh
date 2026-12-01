#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
SCRUB="$(pwd)/loop/bin/loop-scrub"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop"
mkdir -p "$LOOP_DIR/state/auth" "$TMP/bin" "$TMP/out"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }

echo 'app-local localhost:4200 full' > "$LOOP_DIR/test-sites"
cat > "$TMP/bin/security" <<'SECURITY'
#!/bin/bash
[ "$3" = "loop-login:localhost:4200" ] && printf '%s\n' 'Fk9"p@ss w&rd$7Zq' || exit 44
SECURITY
chmod +x "$TMP/bin/security"
export PATH="$TMP/bin:$PATH"
echo '{"cookies":[{"name":"t","value":"cookie-value-123456"}],"origins":[{"origin":"http://localhost:4200","localStorage":[{"name":"p","value":"local-value-123456"}]}]}' > "$LOOP_DIR/state/auth/app-local.json"
cat > "$LOOP_DIR/state/auth/app-local.init.js" <<'INIT'
if (location.origin === "http://localhost:4200") {
  for (const [key, value] of Object.entries({"auth":"{\"accessToken\":\"session-value-123456\"}"})) {
    if (sessionStorage.getItem(key) === null) sessionStorage.setItem(key, value);
  }
}
INIT

python3 -I - "$TMP/out" <<'PY'
import base64, json, pathlib, sys, urllib.parse, zipfile
out = pathlib.Path(sys.argv[1])
password = 'Fk9"p@ss w&rd$7Zq'
jwt = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTYifQ.c2lnbmF0dXJlMTIz"
lines = [
    json.dumps({"params": {"value": password}}),
    json.dumps({"body": json.dumps({"password": password})}),
    "q=" + urllib.parse.quote(password, safe=""),
    base64.b64encode(password.encode()).decode(),
    "cookie-value-123456 local-value-123456 session-value-123456",
    '{"name":"Authorization","value":"Bearer opaque-refreshed-token"}',
    '{"name":"Cookie","value":"a=rotated-cookie-987"}',
    '{"access_token":"rotated-token-987"}',
    jwt,
]
with zipfile.ZipFile(out / "trace.zip", "w") as archive:
    archive.writestr("trace.trace", "\n".join(lines))
    archive.writestr("resources/shot.jpeg", b"\xff\xd8\0\0binary")
(out / "run.log").write_text("\n".join(lines))
(out / "clean.log").write_text("nothing here")
PY
BEFORE=$(cksum < "$TMP/out/clean.log")
OUT=$("$SCRUB" "$TMP/out" 2>&1); eq "scrub exits 0" "$?" 0
eq "a file without a secret is not rewritten" "$(cksum < "$TMP/out/clean.log")" "$BEFORE"
for secret in 'Fk9' 'cookie-value' 'local-value' 'session-value' 'opaque-refreshed' 'rotated-cookie' 'rotated-token' 'eyJhbGci'; do
  eq "$secret is gone from the log" "$(grep -c -- "$secret" "$TMP/out/run.log")" 0
  eq "$secret is gone from the zip" "$(unzip -p "$TMP/out/trace.zip" trace.trace | grep -c -- "$secret")" 0
  case "$OUT" in *"$secret"*) fail "scrub printed $secret" ;; *) ok ;; esac
done
eq "the zip still opens" "$(unzip -tqq "$TMP/out/trace.zip" >/dev/null 2>&1; echo $?)" 0
eq "the JSON lines still parse" "$(unzip -p "$TMP/out/trace.zip" trace.trace | head -1 | python3 -c 'import json,sys; print(json.loads(sys.stdin.readline())["params"]["value"])')" "REDACTED"
eq "a second run changes nothing" "$("$SCRUB" "$TMP/out" | grep -c cleaned)" 0

python3 -I -c 'import pathlib,sys; pathlib.Path(sys.argv[1]).write_bytes(b"\0\0binary cookie-value-123456")' "$TMP/out/raw.bin"
"$SCRUB" "$TMP/out/raw.bin" >/dev/null 2>&1; eq "a secret it cannot clean exits 1" "$?" 1
rm "$TMP/out/raw.bin"
"$SCRUB" "$TMP/out/missing" >/dev/null 2>&1; eq "a missing file exits 1" "$?" 1
"$SCRUB" >/dev/null 2>&1; eq "no argument is usage" "$?" 2

rm "$LOOP_DIR/test-sites"
echo 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTYifQ.c2lnbmF0dXJlMTIz' > "$TMP/out/jwt.log"
"$SCRUB" "$TMP/out/jwt.log" >/dev/null 2>&1; eq "it works without test-sites" "$?" 0
eq "and still removes a JWT" "$(cat "$TMP/out/jwt.log")" "REDACTED"

echo "loop-scrub: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
