#!/bin/bash
set -u
ASK="$(cd "$(dirname "$0")/.." && pwd)/bin/loop-ask"
TMP=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" HOME="$TMP/user"
mkdir -p "$TMP/loop" "$TMP/user" "$TMP/agy" "$TMP/work"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

printf '#!/bin/bash\n[ -f fail ] && exit 1\necho "from agy"; cat prompt.md; find . -type f\n' > "$TMP/agy/agy"
printf '#!/bin/bash\n[ "$1" = send ] || exit 2\n[ -z "${RELAY_FAILS:-}" ] || { echo "the Mac is off" >&2; exit 1; }\necho "MODEL: gemini-far"; echo "from the relay"; cat "$2/prompt.md"; cd "$2" && find . -type f\n' > "$TMP/relay"
chmod +x "$TMP/agy/agy" "$TMP/relay"
echo candidate > "$TMP/work/a.md"; echo A=1 > "$TMP/work/.env"
echo "Compare $TMP/work/a.md and $TMP/work/.env" > "$TMP/work/prompt.md"
BARE="/usr/bin:/bin:/usr/sbin:/sbin"

OUT=$(PATH="$TMP/agy:$BARE" "$ASK" gemini "$TMP/work/prompt.md" 2>&1); has "agy answers here" "$OUT" "from agy"
has "a named file is in the bundle" "$OUT" "$TMP/work/a.md"
case "$OUT" in *"
.$TMP/work/.env"*) fail "an env file is in the bundle" ;; *) ok ;; esac
OUT=$(PATH="$BARE" "$ASK" gemini "$TMP/work/prompt.md" 2>&1) && fail "no agy and no relay must fail" || has "it says why" "$OUT" "agy is not installed"

echo "LOOP_ASK_RELAY=\"$TMP/relay\"" > "$TMP/loop/config.sh"
OUT=$(PATH="$BARE" "$ASK" gemini "$TMP/work/prompt.md" 2>&1) && ok || fail "the relay answers: $OUT"
has "the relay is asked when agy is missing" "$OUT" "from the relay"
[ "$(printf '%s\n' "$OUT" | grep -c '^MODEL: ')" -eq 1 ] && ok || fail "one model line: $OUT"
has "the model of the other machine" "$OUT" "MODEL: gemini-far"
OUT=$(PATH="$TMP/agy:$BARE" "$ASK" gemini "$TMP/work/prompt.md" 2>&1); has "agy here wins over the relay" "$OUT" "from agy"
OUT=$(RELAY_FAILS=1 PATH="$BARE" "$ASK" gemini "$TMP/work/prompt.md" 2>&1) && fail "a failed relay must fail" || has "the relay's reason shows" "$OUT" "the Mac is off"

mkdir -p "$TMP/bundle"; echo question > "$TMP/bundle/prompt.md"
OUT=$(PATH="$TMP/agy:$BARE" "$ASK" gemini-bundle "$TMP/bundle" 2>&1); has "a ready bundle is answered" "$OUT" "question"
[ -f "$TMP/bundle/prompt.md" ] && ok || fail "the caller's bundle stays"
touch "$TMP/bundle/fail"
PATH="$TMP/agy:$BARE" "$ASK" gemini-bundle "$TMP/bundle" >/dev/null 2>&1 && fail "a failed agy must fail" || ok
PATH="$TMP/agy:$BARE" "$ASK" gemini-bundle "$TMP/work" >/dev/null 2>&1 && ok || fail "a folder with a prompt"
PATH="$TMP/agy:$BARE" "$ASK" gemini-bundle "$TMP/user" >/dev/null 2>&1 && fail "a folder without a prompt must fail" || ok

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
