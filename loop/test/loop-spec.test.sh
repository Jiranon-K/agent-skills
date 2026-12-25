#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
SPEC="$(pwd)/loop/bin/loop-spec"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off
export LOOP_DIR="$TMP/loop"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
errs() { "$SPEC" "${@:2}" >/dev/null 2>&1 && fail "$1: expected an error" || ok; }

write_package() {
  printf -- '---\ntask: %s\nstatus: proposed\n---\n\n## Acceptance criteria\n\n- it works\n' "$1" > "$LOOP_DIR/designs/$1/spec.md"
  echo "sketch" > "$LOOP_DIR/designs/$1/design.md"
}

eq "unknown task is none" "$("$SPEC" status EX-1)" "none"
errs "bad task key" status ../x
errs "done before start" done EX-1
errs "approve before a design" approve EX-1

"$SPEC" start EX-1 web-app low
eq "start claims the design" "$("$SPEC" status EX-1)" "designing"
errs "start twice" start EX-1 web-app low
eq "list shows meta" "$("$SPEC" list)" "EX-1 designing repo=web-app risk=low"
errs "done without files" done EX-1

write_package EX-1
sed -i.bak 's/status: proposed/status: ready/' "$LOOP_DIR/designs/EX-1/spec.md"
errs "done refuses a spec the Designer marked ready" done EX-1
write_package EX-1
"$SPEC" done EX-1
eq "done proposes" "$("$SPEC" status EX-1)" "proposed"
eq "list filters by status" "$("$SPEC" list proposed)" "EX-1 proposed repo=web-app risk=low"
eq "list filters out" "$("$SPEC" list redo)" ""
errs "start a proposed design" start EX-1 web-app low

sleep 1
echo "split the module" | "$SPEC" feedback EX-1
eq "feedback asks for a redo" "$("$SPEC" status EX-1)" "redo"
errs "approve a redo" approve EX-1
errs "empty feedback" feedback EX-1 < /dev/null
"$SPEC" start EX-1 web-app low
sleep 1
"$SPEC" done EX-1
eq "redo done proposes again" "$("$SPEC" status EX-1)" "proposed"

"$SPEC" approve EX-1 >/dev/null
eq "approve marks ready" "$("$SPEC" status EX-1)" "approved"
eq "approved spec is ready" "$(grep -c '^status: ready$' "$LOOP_DIR/specs/EX-1.md")" "1"
eq "approved spec is dated" "$(grep -c "^approved: $(date +%F)\$" "$LOOP_DIR/specs/EX-1.md")" "1"
eq "package keeps proposed" "$(grep -c '^status: proposed$' "$LOOP_DIR/designs/EX-1/spec.md")" "1"
errs "start an approved design" start EX-1 web-app low

sleep 1
echo "the sketch cannot absorb the cache" | "$SPEC" feedback EX-1
eq "worker scrap demotes an approved spec" "$("$SPEC" status EX-1)" "redo"

"$SPEC" start EX-2 web-app high
"$SPEC" block EX-2 "needs the copy from product"
eq "block" "$("$SPEC" status EX-2)" "blocked"
"$SPEC" start EX-2 web-app high
eq "a blocked design can restart" "$("$SPEC" status EX-2)" "designing"

"$SPEC" start EX-3 web-app low
LOOP_DESIGN_STALE_MINUTES=0 "$SPEC" status EX-3 >/dev/null
touch -t 202001010000 "$LOOP_DIR/designs/EX-3/.designing"
eq "a stale claim is released" "$("$SPEC" status EX-3)" "none"
"$SPEC" start EX-3 web-app low
eq "a stale claim can restart" "$("$SPEC" status EX-3)" "designing"

"$SPEC" log EX-4 sketch "picked candidate B" "smaller	surface" "design.md" "=open"
eq "log writes a header" "$(head -n 1 "$LOOP_DIR/designs/EX-4/decisions.tsv")" "ts	phase	decision	why	evidence	result"
eq "log strips tabs and guards formulas" "$(tail -n 1 "$LOOP_DIR/designs/EX-4/decisions.tsv" | cut -f2-)" "sketch	picked candidate B	smaller surface	design.md	'=open"
errs "log needs six arguments" log EX-4 sketch only

"$SPEC" start EX-6 web-app,api high
write_package EX-6
errs "done needs a part per repo" done EX-6
mkdir -p "$LOOP_DIR/designs/EX-6/parts"
for repo in web-app api; do cp "$LOOP_DIR/designs/EX-6/spec.md" "$LOOP_DIR/designs/EX-6/parts/$repo.md"; done
"$SPEC" done EX-6
eq "a design over several repos is proposed" "$("$SPEC" status EX-6)" "proposed"
errs "a design over several repos is not approved whole" approve EX-6
errs "a part needs a repo of the design" part EX-6 other EX-7
errs "a part needs its own task" part EX-6 api EX-6
"$SPEC" part EX-6 api EX-7 >/dev/null
eq "a handed-out part is a ready spec" "$("$SPEC" status EX-7)" "approved"
eq "the part carries its own task key" "$(grep -c '^task: EX-7$' "$LOOP_DIR/specs/EX-7.md")" "1"
eq "the parent design is split" "$("$SPEC" status EX-6)" "split"
errs "a split design is not designed again" start EX-6 web-app,api high
"$SPEC" part EX-6 web-app EX-8 >/dev/null
eq "the second part is handed out from a split design" "$("$SPEC" status EX-8)" "approved"

"$SPEC" start EX-40 web-app medium
write_package EX-40
mkdir -p "$LOOP_DIR/designs/EX-40/slices"
echo "no contract" > "$LOOP_DIR/designs/EX-40/slices/1-types.md"
errs "done refuses a slice that is no spec" done EX-40
for slice in 1-types 2-page; do cp "$LOOP_DIR/designs/EX-40/spec.md" "$LOOP_DIR/designs/EX-40/slices/$slice.md"; done
"$SPEC" done EX-40
errs "a sliced design is not approved as one" approve EX-40
errs "a slice needs a slice of the design" slice EX-40 3-none EX-41
errs "a slice needs its own task" slice EX-40 1-types EX-40
errs "a slice name is a file name" slice EX-40 ../spec EX-41
"$SPEC" slice EX-40 1-types EX-41 >/dev/null
eq "a handed-out slice is a ready spec" "$("$SPEC" status EX-41)" "approved"
eq "the slice carries its own task key" "$(grep -c '^task: EX-41$' "$LOOP_DIR/specs/EX-41.md")" "1"
eq "the design is split" "$("$SPEC" status EX-40)" "split"
"$SPEC" slice EX-40 2-page EX-42 >/dev/null
eq "the second slice is handed out from a split design" "$("$SPEC" status EX-42)" "approved"
errs "a slice is handed out once" slice EX-40 1-types EX-44
"$SPEC" start EX-45 web-app low
write_package EX-45
mkdir -p "$LOOP_DIR/designs/EX-45/slices"
cp "$LOOP_DIR/designs/EX-45/spec.md" "$LOOP_DIR/designs/EX-45/slices/1-a.md"
"$SPEC" done EX-45
errs "a slice never overwrites a ready spec" slice EX-45 1-a EX-41
sleep 1
echo "one MR is enough" | "$SPEC" feedback EX-45
"$SPEC" start EX-45 web-app low
sleep 1
write_package EX-45
"$SPEC" done EX-45
"$SPEC" approve EX-45 >/dev/null 2>&1 && ok || fail "a redesign without slices is approved as one"
sed -i.bak '/^task:/d' "$LOOP_DIR/designs/EX-45/slices.old/1-a.md"
"$SPEC" start EX-46 web-app low
write_package EX-46
mkdir -p "$LOOP_DIR/designs/EX-46/slices"
cp "$LOOP_DIR/designs/EX-45/slices.old/1-a.md" "$LOOP_DIR/designs/EX-46/slices/1-a.md"
errs "a slice names its task" done EX-46
"$SPEC" start EX-43 web-app,api low
write_package EX-43
mkdir -p "$LOOP_DIR/designs/EX-43/parts" "$LOOP_DIR/designs/EX-43/slices"
for repo in web-app api; do cp "$LOOP_DIR/designs/EX-43/spec.md" "$LOOP_DIR/designs/EX-43/parts/$repo.md"; done
cp "$LOOP_DIR/designs/EX-43/spec.md" "$LOOP_DIR/designs/EX-43/slices/1.md"
errs "a design has parts or slices, not both" done EX-43

printf '#!/bin/bash\necho next >> "%s/next-calls"\n' "$TMP" > "$TMP/next"
chmod +x "$TMP/next"
"$SPEC" start EX-44 web-app low
write_package EX-44
"$SPEC" done EX-44
LOOP_NEXT_BIN="$TMP/next" "$SPEC" approve EX-44
eq "an approval starts the next run" "$(cat "$TMP/next-calls")" "next"
LOOP_NEXT_BIN="$TMP/next" "$SPEC" approve EX-44 2>/dev/null
eq "a refused approval starts nothing" "$(wc -l < "$TMP/next-calls" | tr -d ' ')" "1"

export LOOP_DESIGN_CHECK=agent
propose() { "$SPEC" start "$1" "${2:-web-app}" high; write_package "$1"; "$SPEC" done "$1"; }
redesign() { sleep 1; "$SPEC" start "$1" web-app high; sleep 1; "$SPEC" done "$1"; }
approver() { sed -n 's/^approved_by: //p' "$LOOP_DIR/specs/$1.md"; }
eq "a spec names the owner who approved it" "$(approver EX-41)" "owner"
errs "an owner's design has no check to claim" check EX-46

propose EX-60
eq "a finished design goes to the check" "$("$SPEC" status EX-60)" "checking"
errs "a design in checking is not designed again" start EX-60 web-app high
"$SPEC" check EX-60 && ok || fail "a design-check session claims it"
errs "one session checks a design" check EX-60
touch -t 202001010000 "$LOOP_DIR/designs/EX-60/.checking"
"$SPEC" check EX-60 && ok || fail "a stale check can be claimed again"
LOOP_CHECK_TASK=EX-61 errs "a session approves no other design" approve EX-60
LOOP_CHECK_TASK=EX-60 "$SPEC" approve EX-60 >/dev/null
eq "the check approves" "$("$SPEC" status EX-60)" "approved"
eq "a spec names the check that approved it" "$(approver EX-60)" "design-check"

propose EX-61
"$SPEC" escalate EX-61 "who may see this"
eq "an escalated design waits for the owner" "$("$SPEC" status EX-61)" "proposed"
eq "the reason is kept" "$(tail -n 1 "$LOOP_DIR/designs/EX-61/escalated.md")" "who may see this"
LOOP_CHECK_TASK=EX-61 errs "a session cannot approve what it escalated" approve EX-61
errs "a design is escalated once" escalate EX-61 again
"$SPEC" approve EX-61 >/dev/null
eq "the owner approves an escalated design" "$(approver EX-61)" "owner"

propose EX-62
for round in 1 2; do
  sleep 1
  echo "point $round" | LOOP_CHECK_TASK=EX-62 "$SPEC" feedback EX-62
  eq "pushback $round asks for a redo" "$("$SPEC" status EX-62)" "redo"
  redesign EX-62
  eq "redesign $round is checked again" "$("$SPEC" status EX-62)" "checking"
done
eq "an agent's pushback is marked" "$(grep -c '^## .* design-check$' "$LOOP_DIR/designs/EX-62/feedback.md")" "2"
sleep 1
echo "point 3" | "$SPEC" feedback EX-62
redesign EX-62
eq "a third pushback sends the redesign to the owner" "$("$SPEC" status EX-62)" "proposed"
sleep 1
echo "do it like this" | "$SPEC" feedback EX-62
redesign EX-62
eq "the owner's pushback starts the count again" "$("$SPEC" status EX-62)" "checking"

"$SPEC" start EX-63 web-app,api high
write_package EX-63
mkdir -p "$LOOP_DIR/designs/EX-63/parts"
for repo in web-app api; do cp "$LOOP_DIR/designs/EX-63/spec.md" "$LOOP_DIR/designs/EX-63/parts/$repo.md"; done
"$SPEC" done EX-63
LOOP_CHECK_TASK=EX-63 "$SPEC" part EX-63 api EX-64 >/dev/null
LOOP_CHECK_TASK=EX-63 "$SPEC" part EX-63 web-app EX-65 >/dev/null
eq "the check hands out every part" "$(approver EX-64) $(approver EX-65)" "design-check design-check"
unset LOOP_DESIGN_CHECK
echo 'LOOP_DESIGN_CHECK="agent"' > "$LOOP_DIR/config.sh"
propose EX-66
eq "config.sh turns the check on" "$("$SPEC" status EX-66)" "checking"
printf '#!/bin/sh\ncat "%s/approver"\n' "$TMP" > "$TMP/approver-now" && chmod +x "$TMP/approver-now"
printf 'LOOP_DESIGN_CHECK="agent"\nLOOP_DESIGN_CHECK_COMMAND="%s"\n' "$TMP/approver-now" > "$LOOP_DIR/config.sh"
echo owner > "$TMP/approver"
propose EX-67
eq "a command that says owner leaves the design to the owner" "$("$SPEC" status EX-67)" "proposed"
echo agent > "$TMP/approver"
"$SPEC" done EX-67
eq "a waiting design goes to the check once the command says agent" "$("$SPEC" status EX-67)" "checking"
rm "$TMP/approver"
propose EX-68 2>/dev/null
eq "a command that fails leaves the design to the owner" "$("$SPEC" status EX-68)" "proposed"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
