#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off LOOP_DIR="$TMP/loop" HOME="$TMP/home"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export CALLS="$TMP/calls" REVIEWER="$TMP/reviewer"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$TMP/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
STATE="$LOOP_DIR/bin/loop-state"
DUTY="$REPO/loop/bin/loop-duty"
PUSH="$REPO/loop/bin/loop-push"
MAIN="$TMP/api"
git init -q --bare "$TMP/origin.git"
git init -q "$MAIN"
git -C "$MAIN" remote add origin "$TMP/origin.git"
git -C "$MAIN" commit -q --allow-empty -m init
git -C "$MAIN" branch -M develop
git -C "$MAIN" push -q origin develop
change() {
  git -C "$MAIN" switch -q -c "$1" develop
  mkdir -p "$MAIN/$(dirname "$2")"
  echo x > "$MAIN/$2"
  git -C "$MAIN" add -- "$2" && git -C "$MAIN" commit -q -m x && git -C "$MAIN" push -q origin "$1"
}
change feat/table db/upgrades/a.sql
change feat/code app.py
echo "api $MAIN develop repo:api" > "$LOOP_DIR/repos"
cat > "$LOOP_DIR/config.sh" <<'CONFIG'
LOOP_QUEUE_REPOS="api"
LOOP_DEV_READY_FILES='(^db/.*\.sql|(^|/)\.env\.example)$'
LOOP_GLAB_REPO_api="git.example.com/team/api"
CONFIG
URL="https://git.example.com/team/api/-/merge_requests/7"
"$STATE" set EX-1 mr-open repo=api branch=feat/table mr="$URL"
"$STATE" set EX-2 mr-open repo=api branch=feat/code mr="$URL"

cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
case "$1 $2" in
  "mr view") python3 -I -c 'import json,sys; name=open(sys.argv[1]).read().strip(); print(json.dumps({"reviewers": [{"username": name}] if name else []}))' "$REVIEWER" ;;
  "mr update") printf '%s\n' "$*" >> "$CALLS"; [ -n "${GLAB_DROPS:-}" ] || printf '%s' "${!#}" > "$REVIEWER" ;;
esac
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"
: > "$REVIEWER"

has "a changed upgrade needs dev-ready" "$("$DUTY" EX-1)" "dev-ready needed: the merge duty adds the label once dev has db/upgrades/a.sql"
eq "plain code needs nothing" "$("$DUTY" EX-2)" ""
[ -e "$CALLS" ] && fail "without an account nothing changes" || ok
has "a task not handed over gets no reviewer" "$("$DUTY" EX-2 duty.one 2>&1)" "was not handed over yet"
"$STATE" set EX-2 mr-open rota=yes
eq "GitLab dropping the reviewer is an error" "$(GLAB_DROPS=1 "$DUTY" EX-2 duty.one >/dev/null 2>&1; echo $?)" "1"
rm -f "$CALLS"
eq "the duty becomes the reviewer" "$("$DUTY" EX-2 duty.one)" "reviewer: duty.one"
has "the reviewer is set on the task's MR" "$(cat "$CALLS")" "mr update 7 -R git.example.com/team/api --reviewer duty.one"
rm -f "$CALLS"
eq "a reviewer someone set is kept" "$("$DUTY" EX-2 duty.two)" "reviewer: duty.one (kept)"
[ -e "$CALLS" ] && fail "a kept reviewer changes nothing" || ok
"$DUTY" EX-2 "--x" >/dev/null 2>&1 && fail "a flag is no account" || ok
"$DUTY" EX-9 >/dev/null 2>&1 && fail "an unknown task is refused" || ok
sed -i.bak 's/LOOP_QUEUE_REPOS="api"/LOOP_QUEUE_REPOS=""/' "$LOOP_DIR/config.sh"
eq "a repo with no queue needs no dev-ready" "$("$DUTY" EX-1)" ""

git -C "$MAIN" switch -q feat/code
git -C "$MAIN" commit -q --allow-empty -m more
OUT=$(cd "$MAIN" && "$PUSH" 2>&1); CODE=$?
eq "a push goes through" "$CODE $(git -C "$TMP/origin.git" rev-parse feat/code)" "0 $(git -C "$MAIN" rev-parse feat/code)"
has "a push of a handed-over task says the approval is void" "$OUT" "/jk-loop:merge-approved EX-2"
eq "a push takes the task back from the duty" "$("$STATE" get EX-2 rota) $("$STATE" get EX-2 status)" "no mr-open"
git -C "$MAIN" switch -q feat/table
OUT=$(cd "$MAIN" && "$PUSH" 2>&1)
case "$OUT" in *merge-approved*) fail "a task that was not handed over gets no warning" ;; *) ok ;; esac

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
