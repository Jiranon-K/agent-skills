#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
WAITS="$(pwd)/loop/bin/loop-waits"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" TZ=UTC
mkdir -p "$LOOP_DIR/logs" "$LOOP_DIR/state/tickets" "$TMP/fake" "$TMP/answers"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }
hasnt() { case "$2" in *"$3"*) fail "$1: '$3' is in '$2'" ;; *) ok ;; esac; }

cat > "$TMP/fake/glab" <<GLAB
#!/bin/bash
case "\$4" in
  *source_branch=epic/done*) cat "$TMP/answers/epic" ;;
  *source_branch=*) echo '[]' ;;
  *) cat "$TMP/answers/\${4##*/}" 2>/dev/null || exit 1 ;;
esac
GLAB
chmod +x "$TMP/fake/glab"
export PATH="$TMP/fake:$PATH"

python3 -I - "$TMP" <<'PY'
import json, sys
from datetime import datetime, timedelta, timezone
root = sys.argv[1]
noon = (datetime.now(timezone.utc) - timedelta(days=3)).replace(hour=12, minute=0, second=0, microsecond=0)
at = lambda offset: (noon + timedelta(hours=offset)).strftime("%Y-%m-%dT%H:%M:%SZ")
with open(f"{root}/loop/logs/{noon:%Y-%m-%d}.md", "w") as log:
    log.write("## 10:00 designer started EX-1 (web, risk:low)\n## 12:00 worker started EX-1 (web, risk:low)\n## 12:00 worker started EX-2 (web, risk:low)\n")
def mr(number, target, created, merged):
    json.dump({"target_branch": target, "created_at": at(created), "merged_at": at(merged) if merged is not None else None}, open(f"{root}/answers/{number}", "w"))
mr(1, "develop", 3, 4)
mr(2, "epic/done", 1, 2)
mr(3, "epic/open", 1, 2)
mr(4, "develop", 1, None)
mr(5, "develop", -2400, -2390)
json.dump([{"target_branch": "develop", "merged_at": at(1)}, {"target_branch": "develop", "merged_at": at(32)}], open(f"{root}/answers/epic", "w"))
for number in range(1, 6):
    open(f"{root}/loop/state/tickets/EX-{number}", "w").write(f"status=merged\nrepo=web\nmr=https://git.example.com/team/web/-/merge_requests/{number}\n")
PY

OUT=$("$WAITS" 7)
row() { printf '%s\n' "$OUT" | grep "^$1 " | tr -s ' ' | sed 's/ $//'; }
eq "a task into the base" "$(row EX-1)" "EX-1 2.0 3.0 1.0 0.0 develop"
eq "an Epic task waits until its Epic lands" "$(row EX-2)" "EX-2 - 1.0 1.0 30.0 epic/done"
eq "an Epic that has not landed shows no number" "$(row EX-3)" "EX-3 - - 1.0 - epic/open"
hasnt "an open MR is left out" "$OUT" "EX-4"
hasnt "an old merge is left out" "$OUT" "EX-5"
has "the longest stage is named" "$OUT" "longest wait: land"
has "tasks still on an Epic branch are named" "$OUT" "still on an Epic branch: EX-3"
rm "$TMP/answers/1"
"$WAITS" 7 >/dev/null 2>"$TMP/err"; eq "an unread MR exits 1" "$?" "1"
has "an unread MR is named" "$(cat "$TMP/err")" "could not read the MR of EX-1"
"$WAITS" nope >/dev/null 2>&1; eq "a bad window is a usage error" "$?" "2"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
