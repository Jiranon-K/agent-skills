#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off
export LOOP_DIR="$TMP/loop"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$TMP/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
SYNC="$REPO/loop/bin/loop-sync-epic"
ORIGIN="$TMP/origin.git"
MAIN="$TMP/ex-api"
CALLS="$TMP/glab-calls"
export CALLS

git init -q --bare "$ORIGIN"
git init -q "$MAIN"
git -C "$MAIN" remote add origin "$ORIGIN"
echo one > "$MAIN/a.txt"
touch "$MAIN/.epic-branch"
git -C "$MAIN" add a.txt .epic-branch
git -C "$MAIN" commit -q -m init
git -C "$MAIN" branch -M develop
git -C "$MAIN" push -q origin develop
git -C "$MAIN" push -q origin develop:refs/heads/epic/ex-24-example
echo two > "$MAIN/b.txt"
git -C "$MAIN" add b.txt
git -C "$MAIN" commit -q -m "feat: add b"
git -C "$MAIN" push -q origin develop

echo "ex-api $MAIN develop repo:ex-api" > "$LOOP_DIR/repos"
echo "EX-24 epic/ex-24-example" > "$LOOP_DIR/epics"
printf 'LOOP_MR_LABELS="owner:you,needs:human-verify"\nLOOP_GLAB_REPO_ex_api="git.example.com/team/ex-api"\n' > "$LOOP_DIR/config.sh"

FAKE="$TMP/fake"
mkdir -p "$FAKE"
export FAKE
cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
printf '%s\n' "$*" >> "$CALLS"
if [ "$1 $2" = "mr create" ]; then
  echo "http://10.0.0.1:3000/team/ex-api/-/merge_requests/9"
  exit 0
fi
path="$2" method=GET
while [ $# -gt 0 ]; do
  case "$1" in
    --method) method="$2" ;;
    --input) cat "$2" >> "$CALLS" ;;
  esac
  shift
done
case "$method $path" in
  "GET "*"merge_requests?state=opened"*) cat "$FAKE/open-mrs" 2>/dev/null || echo "[]" ;;
  "POST "*"/merge_requests") echo '{"iid": 9}' ;;
  "GET "*"/jobs?"*) echo '[{"id": 70, "name": "job-security"}, {"id": 77, "name": "review-gate"}]' ;;
  "POST "*"/jobs/77/play") echo play >> "$FAKE/played"; echo '{}' ;;
  "PUT "*"/merge?"*) echo "$path" > "$FAKE/merged"; echo '{"state": "merged"}' ;;
  "GET "*"/merge_requests/"*)
    status=$(head -n 1 "$FAKE/statuses")
    tail -n +2 "$FAKE/statuses" > "$FAKE/statuses.next"
    [ -s "$FAKE/statuses.next" ] && mv "$FAKE/statuses.next" "$FAKE/statuses"
    printf '{"state": "opened", "sha": "abc123", "head_pipeline": {"id": 5, "status": "%s"}}\n' "$status" ;;
esac
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"

run() { "$SYNC" "$@" 2>/dev/null; }
wrote_to_gitlab() { grep -qE '^mr create|--method (POST|PUT|DELETE)' "$CALLS" 2>/dev/null; }
sync_branches() { git -C "$ORIGIN" for-each-ref --format='%(refname:short)' 'refs/heads/chore/*'; }
EPIC_TIP=$(git -C "$ORIGIN" rev-parse epic/ex-24-example)
DEVELOP_TIP=$(git -C "$ORIGIN" rev-parse develop)

eq "a dry run says what it would open" "$(run --dry-run ex-api EX-24 | sed 's/-[0-9]\{12\} /-STAMP /')" "would open chore/sync-develop-ex24-STAMP into epic/ex-24-example with 1 commit(s) of develop"
eq "a dry run pushes nothing" "$(sync_branches)" ""
wrote_to_gitlab && fail "a dry run writes to GitLab" || ok
OUT=$(run ex-api NOPE-1)
eq "a card with no Epic branch is refused" "$OUT" "refused: NOPE-1 has no Epic branch on origin of ex-api (see $LOOP_DIR/epics)"
echo "EX-30 epic/ex-30-gone" >> "$LOOP_DIR/epics"
has "an Epic branch missing on origin is refused" "$(run ex-api EX-30)" "refused: EX-30 has no Epic branch"
wrote_to_gitlab && fail "a refusal writes to GitLab" || ok

OUT=$(run ex-api EX-24)
eq "the MR link is printed" "$OUT" "https://git.example.com/team/ex-api/-/merge_requests/9"
BRANCH=$(sync_branches)
case "$BRANCH" in chore/sync-develop-ex24-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ok ;; *) fail "the sync branch is named after the base, the Epic and the time: '$BRANCH'" ;; esac
eq "the Epic branch is not pushed" "$(git -C "$ORIGIN" rev-parse epic/ex-24-example)" "$EPIC_TIP"
eq "the sync branch merges the base into the Epic branch with a merge commit" "$(git -C "$ORIGIN" rev-parse "$BRANCH^1" "$BRANCH^2" | paste -sd ' ' -)" "$EPIC_TIP $DEVELOP_TIP"
eq "the merge commit says what it merges" "$(git -C "$ORIGIN" log -1 --format=%s "$BRANCH")" "Merge branch 'develop' into 'epic/ex-24-example'"
has "the MR targets the Epic branch" "$(cat "$CALLS")" "\"source_branch\": \"$BRANCH\", \"target_branch\": \"epic/ex-24-example\""
has "the MR carries the Loop's labels" "$(cat "$CALLS")" '"labels": "owner:you,needs:human-verify"'
has "the sync MR opens with squash off" "$(cat "$CALLS")" '"squash": false'
has "the MR title names both branches" "$(cat "$CALLS")" '"title": "chore: sync develop into epic/ex-24-example"'
case "$(cat "$CALLS")" in *remove_labels*) fail "an MR left open for the owner keeps its labels" ;; *) ok ;; esac
eq "no temporary worktree is left" "$(git -C "$MAIN" worktree list | wc -l | tr -d ' ')" "1"
eq "no local branch is left" "$(git -C "$MAIN" branch --list 'chore/*')" ""

export LOOP_SYNC_POLL=0
printf 'running\nmanual\nmanual\nsuccess\n' > "$FAKE/statuses"
git -C "$ORIGIN" branch -D "$BRANCH" >/dev/null
BEFORE=$(sync_branches | wc -l | tr -d ' ')
OUT=$(run --merge ex-api EX-24)
eq "a merge run opens the MR and merges it once green" "$OUT" "merged https://git.example.com/team/ex-api/-/merge_requests/9"
has "a merge run removes the owner-wait labels of the MR it opened" "$(cat "$CALLS")" "merge_requests/9?squash=false&remove_labels=needs:human-verify,needs:e2e"
eq "a merge run with no open sync MR pushes a new sync branch" "$(sync_branches | wc -l | tr -d ' ')" "$((BEFORE + 1))"
eq "the review gate is played once per pipeline" "$(cat "$FAKE/played")" "play"
has "the merge names the head it saw" "$(cat "$FAKE/merged")" "sha=abc123"
has "the merge keeps a merge commit" "$(cat "$FAKE/merged")" "squash=false"

rm -f "$FAKE/played" "$FAKE/merged"
echo '[{"iid": 12, "source_branch": "chore/sync-develop-ex24-202601010000"}, {"iid": 13, "source_branch": "feat/ex-25-other"}]' > "$FAKE/open-mrs"
echo success > "$FAKE/statuses"
BEFORE=$(sync_branches | wc -l | tr -d ' ')
OUT=$(run --merge ex-api EX-24)
eq "a merge run reuses the open sync MR" "$OUT" "merged https://git.example.com/team/ex-api/-/merge_requests/12"
has "a reused sync MR gets its squash turned off and loses the owner-wait labels" "$(cat "$CALLS")" "merge_requests/12?squash=false&remove_labels=needs:human-verify,needs:e2e"
eq "reusing an open sync MR pushes no branch" "$(sync_branches | wc -l | tr -d ' ')" "$BEFORE"
[ -e "$FAKE/played" ] && fail "a green pipeline plays no job" || ok

echo failed > "$FAKE/statuses"
OUT=$(run --merge ex-api EX-24)
eq "a red pipeline is refused" "$OUT" "refused: the pipeline of https://git.example.com/team/ex-api/-/merge_requests/12 is failed"

echo running > "$FAKE/statuses"
OUT=$(LOOP_SYNC_WAIT=0 run --merge ex-api EX-24)
eq "a pipeline that does not finish in time is refused" "$OUT" "refused: the pipeline of https://git.example.com/team/ex-api/-/merge_requests/12 did not finish in 0s; run loop-sync-epic --merge again"
rm -f "$FAKE/open-mrs"

grep -v LOOP_GLAB_REPO "$LOOP_DIR/config.sh" > "$TMP/config.sh"
cp "$LOOP_DIR/config.sh" "$TMP/config.keep"
cp "$TMP/config.sh" "$LOOP_DIR/config.sh"
eq "a merge run needs the repo's GitLab project" "$(run --merge ex-api EX-24)" "refused: --merge needs LOOP_GLAB_REPO_ex_api in $LOOP_DIR/config.sh"
cp "$TMP/config.keep" "$LOOP_DIR/config.sh"

git -C "$MAIN" push -q origin "$DEVELOP_TIP:refs/heads/epic/ex-24-example"
OUT=$(run ex-api EX-24)
eq "an Epic branch that has the base is up to date" "$OUT" "up to date: epic/ex-24-example already has develop"

git -C "$MAIN" switch -q -c epic-side "$DEVELOP_TIP"
echo three > "$MAIN/b.txt"
git -C "$MAIN" commit -q -am "epic change"
git -C "$MAIN" push -q origin epic-side:refs/heads/epic/ex-24-example
git -C "$MAIN" switch -q -c develop-side "$DEVELOP_TIP"
echo four > "$MAIN/b.txt"
git -C "$MAIN" commit -q -am "develop change"
git -C "$MAIN" push -q origin develop-side:refs/heads/develop
git -C "$MAIN" switch -q develop
BEFORE=$(sync_branches)
rm -f "$CALLS"
OUT=$(run ex-api EX-24)
eq "a conflict is refused and names the files" "$OUT" "refused: conflicts in: b.txt; merge develop into epic/ex-24-example by hand"
eq "a conflict pushes nothing" "$(sync_branches)" "$BEFORE"
wrote_to_gitlab && fail "a conflict writes to GitLab" || ok
eq "a conflict leaves no temporary worktree" "$(git -C "$MAIN" worktree list | wc -l | tr -d ' ')" "1"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
