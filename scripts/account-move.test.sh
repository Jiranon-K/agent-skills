#!/bin/bash
set -u
SKILL="$(cd "$(dirname "$0")/.." && pwd)/skills/productivity/account-move"
TOOL="$SKILL/scripts/account-move"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export ACCOUNT_MOVE_DIR="$TMP/move"

PASS=0 FAIL=0
ok()      { PASS=$((PASS + 1)); }
fail()    { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
has()     { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
refused() { local what="$1"; shift; "$TOOL" "$@" > /dev/null 2>&1 && fail "$what" || ok; }
steps_of() { python3 -c 'import json,re,sys; print(eval(sys.argv[1], {"s": json.loads(re.search(r"^const steps=(.*);$", sys.stdin.read(), re.M).group(1))}))' "$1"; }

has "it asks for init first" "$("$TOOL" status 2>&1)" "account-move init"
"$TOOL" init > /dev/null && ok || fail "init copies the templates"
has "it names what to fill" "$("$TOOL")" "NEW_DOMAIN"
refused "a widget with placeholders is refused" widget
echo "my own note" >> "$ACCOUNT_MOVE_DIR/inventory.md"
"$TOOL" init > /dev/null; has "a second init keeps my copy" "$(cat "$ACCOUNT_MOVE_DIR/inventory.md")" "my own note"

for file in checklist prompts; do
  python3 -c 'import re,sys; p=sys.argv[1]; t=open(p).read(); open(p,"w").write(re.sub(r"\{\{\w+\}\}", "</script>", t))' "$ACCOUNT_MOVE_DIR/$file.md"
done
FULL=$("$TOOL" widget) && ok || fail "the widget prints"
[ "$(steps_of 'all(b[1] in ("Admin", "Me", "Claude") for x in s for b in x["b"])' <<< "$FULL")" = True ] && ok || fail "every box names who does it"
[ "$(steps_of 'all(x["p"] and all(p[2] for p in x["p"]) for x in s)' <<< "$FULL")" = True ] && ok || fail "every step has a prompt with its text"
[ "$(steps_of '[x["n"] for x in s if any(p[2] for p in x["p"])]' <<< "$("$TOOL" widget 5)")" = "['5']" ] && ok || fail "a widget of one step carries only its prompts"
[ "$(grep -c '</script>' <<< "$FULL")" = 1 ] && ok || fail "a prompt cannot close the script"
[ "$("$TOOL" status | grep -c 'to fill')" = 0 ] && ok || fail "a filled copy has nothing to fill"
has "a prompt is shown by its name" "$("$TOOL" show admin-request)" "monthly budget"
refused "an unknown prompt is refused" show nothing-like-this
refused "an unknown step is refused" widget 99

printf '# Move\n\n## About\n\n- [ ] not a step\n\n## 1. First\n\n- [x] one\n- [ ] two\n\n## 2. Second\n\n- [ ] three\n' > "$ACCOUNT_MOVE_DIR/checklist.md"
OUT=$("$TOOL"); has "it counts the boxes" "$OUT" "1. First: 1/2"
has "it names the next box" "$OUT" "1.2  two"
case "$OUT" in *three*|*"not a step"*) fail "it shows one step only: $OUT" ;; *) ok ;; esac
"$TOOL" done 1.2 2.1 > /dev/null; has "several boxes are ticked at once" "$("$TOOL")" "every box is ticked"
"$TOOL" undo 1.2 > /dev/null; has "undo opens it again" "$("$TOOL")" "1.2  two"
refused "an unknown box is refused" done 1.2 9.9
has "one unknown box changes nothing" "$("$TOOL")" "1.2  two"

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
