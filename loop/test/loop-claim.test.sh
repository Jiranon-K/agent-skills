#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
CLAIM="$(pwd)/loop/bin/loop-claim"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
exits() { local want="$1" what="$2"; shift 2; "$@" > /dev/null 2>&1; eq "$what" "$?" "$want"; }

export LOOP_CLAIM_REMOTE="$TMP/origin.git"
git init -q --bare "$LOOP_CLAIM_REMOTE"
on() { local host="$1"; shift; LOOP_DIR="$TMP/$host" LOOP_HOST="$host" "$CLAIM" "$@"; }
for host in main alpha beta; do mkdir -p "$TMP/$host/specs" "$TMP/$host/designs"; done
for task in EX-1 EX-2 EX-3 EX-4 EX-5; do printf 'task: %s\nstatus: ready\nsee ~/loop/designs/EX-9/design.md\n' "$task" > "$TMP/main/specs/$task.md"; done
mkdir -p "$TMP/main/designs/EX-1/candidates" "$TMP/main/designs/EX-9"
echo sketch > "$TMP/main/designs/EX-1/design.md"
echo parent > "$TMP/main/designs/EX-9/design.md"
echo big > "$TMP/main/designs/EX-1/candidates/a.md"
printf 'status: proposed\n' > "$TMP/main/specs/EX-8.md"

exits 1 "a card with no approved spec is not offered" on main offer EX-8 web-app low
exits 1 "a card that was never offered cannot be taken" on alpha take EX-1
exits 0 "an approved card is offered" on main offer EX-1 web-app low EX-9
exits 0 "the main machine remembers the offer" on main was-offered EX-1
exits 1 "a card is offered once" on main offer EX-1 web-app low
eq "the list names the card" "$(on alpha list | awk '{ print $1, $2, $3, $5, $6, $7 }')" "EX-1 offered main web-app low EX-9"
exits 0 "a helper takes it" on alpha take EX-1
eq "the spec arrives" "$(cat "$TMP/alpha/specs/EX-1.md")" "$(cat "$TMP/main/specs/EX-1.md")"
eq "the design arrives" "$(cat "$TMP/alpha/designs/EX-1/design.md")" "sketch"
eq "a design the spec names arrives" "$(cat "$TMP/alpha/designs/EX-9/design.md")" "parent"
[ -e "$TMP/alpha/designs/EX-1/candidates" ] && fail "the losing candidates stay behind" || ok
exits 1 "a second helper is refused" on beta take EX-1
exits 1 "the main machine cannot take back a live claim" on main withdraw EX-1
exits 0 "the holder passes the check" on alpha check EX-1
exits 1 "another machine fails the check" on beta check EX-1
exits 0 "the holder renews" on alpha renew EX-1
exits 0 "the holder may take it again" on alpha take EX-1

LOOP_CLAIM_TTL=1 on alpha renew EX-1; sleep 2
exits 0 "a helper that comes back renews a lapsed claim nobody took" on alpha renew EX-1
LOOP_CLAIM_TTL=1 on alpha renew EX-1; sleep 2
exits 0 "a lapsed claim goes to another machine" on beta take EX-1
exits 1 "the old holder fails the check" on alpha check EX-1
exits 1 "the old holder cannot renew" on alpha renew EX-1
exits 1 "the old holder cannot free it" on alpha free EX-1
LOOP_CLAIM_TTL=1 on beta renew EX-1; sleep 2
exits 0 "the main machine takes back a lapsed claim" on main withdraw EX-1
exits 1 "the main machine forgets the offer" on main was-offered EX-1
exits 1 "the holder finds its claim gone" on beta check EX-1

on main offer EX-2 web-app low; on alpha take EX-2 > /dev/null
exits 0 "the holder gives a card back" on alpha release EX-2
exits 0 "another helper takes it then" on beta take EX-2
exits 0 "the holder frees a finished card" on beta free EX-2
eq "a freed card leaves the list" "$(on main list)" ""

for round in 1 2 3 4 5 6 7 8; do
  on main withdraw EX-3 2>/dev/null
  on main offer EX-3 web-app low
  rm -f "$TMP"/won-*
  for host in alpha beta; do ( on "$host" take EX-3 > /dev/null 2>&1 && touch "$TMP/won-$host" ) & done
  ( on main withdraw EX-3 > /dev/null 2>&1 && touch "$TMP/won-main" ) &
  wait
  eq "round $round has one winner" "$(ls "$TMP"/won-* 2>/dev/null | wc -l | tr -d ' ')" 1
  for host in alpha beta; do [ -e "$TMP/won-$host" ] && on "$host" free EX-3; done
done

mkdir -p "$TMP/bin"
printf '#!/bin/bash\ncase " $* " in *" fetch "*) [ -e "%s/raced" ] || { touch "%s/raced"; exit 1; } ;; esac\nexec "%s" "$@"\n' "$TMP" "$TMP" "$(command -v git)" > "$TMP/bin/git"
chmod +x "$TMP/bin/git"
exits 0 "a card is offered again" on main offer EX-5 web-app low
PATH="$TMP/bin:$PATH" exits 0 "a ref that changed while it was read is read again" on alpha take EX-5
[ -e "$TMP/raced" ] && ok || fail "the changed ref was not reached"
on alpha free EX-5

mv "$LOOP_CLAIM_REMOTE" "$TMP/away.git"
for verb in take check renew withdraw free; do exits 3 "$verb says when the store gives no answer" on alpha "$verb" EX-3; done
exits 3 "list says when the store gives no answer" on alpha list
exits 0 "was-offered needs no store" on main was-offered EX-2
exits 2 "an unknown verb is usage" on main steal EX-1

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
