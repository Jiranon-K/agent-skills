#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off
export LOOP_DIR="$TMP/loop" LOOP_MERGE_WAIT=0
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$TMP/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
ln -s "$REPO/loop/bin/loop-verdict" "$LOOP_DIR/bin/loop-verdict"
export HOME="$TMP/home"
MERGE="$REPO/loop/bin/loop-merge"
ORIGIN="$TMP/origin.git"
MAIN="$TMP/web-app"
URL="https://gitlab.com/team/web-app/-/merge_requests/7"
export CALLS="$TMP/glab-calls" MR_JSON="$TMP/mr.json" THREADS="$TMP/threads.ndjson" ORIGIN

git init -q --bare "$ORIGIN"
git init -q "$MAIN"
git -C "$MAIN" remote add origin "$ORIGIN"
echo one > "$MAIN/a.txt"
git -C "$MAIN" add a.txt
git -C "$MAIN" commit -q -m init
git -C "$MAIN" branch -M staging
git -C "$MAIN" push -q origin staging
git -C "$MAIN" switch -q -c feat/ex-1
echo two > "$MAIN/b.txt"
git -C "$MAIN" add b.txt
git -C "$MAIN" commit -q -m "wip one"
echo three >> "$MAIN/b.txt"
git -C "$MAIN" commit -q -am "wip two"
git -C "$MAIN" push -q origin feat/ex-1
git -C "$MAIN" switch -q staging
HEAD_SHA=$(git -C "$MAIN" rev-parse feat/ex-1)

echo "web-app $MAIN staging repo:web-app" > "$LOOP_DIR/repos"
printf 'LOOP_MR_LABELS="owner:you,needs:human-verify"\nRELEASE_REPO="other"\n' > "$LOOP_DIR/config.sh"

cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
case "$1 $2" in
  "mr view")
    python3 -I -c '
import json, os, subprocess, sys
mr = json.load(open(sys.argv[1]))
if os.path.exists(sys.argv[1] + ".merged"):
    mr["state"] = "merged"
    mr["merge_commit_sha"] = "abc123"
head = subprocess.run(["git", "-C", sys.argv[2], "rev-parse", "-q", "--verify", "refs/heads/" + mr["source_branch"]], capture_output=True, text=True).stdout.strip()
if head and subprocess.run(["git", "-C", sys.argv[2], "merge-base", "--is-ancestor", head, "staging"]).returncode == 0:
    mr["state"] = "merged"
print(json.dumps(mr))' "$MR_JSON" "$ORIGIN" ;;
  "mr update")
    printf '%s\n' "$*" >> "$CALLS"
    python3 -I -c '
import json, sys
mr = json.load(open(sys.argv[1]))
if "--ready" in sys.argv:
    mr["draft"] = False
gone = [value for flag, value in zip(sys.argv, sys.argv[1:]) if flag == "--unlabel"]
mr["labels"] = [label for label in mr["labels"] if label not in gone]
json.dump(mr, open(sys.argv[1], "w"))' "$MR_JSON" "$@" ;;
  "api "*) cat "$THREADS" ;;
  "mr merge") printf '%s\n' "$*" >> "$CALLS"; touch "$MR_JSON.merged" ;;
  *) printf '%s\n' "$*" >> "$CALLS" ;;
esac
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"

mr_json() {
  python3 -I -c '
import json, sys
print(json.dumps({"iid": 7, "project_id": 1, "state": "opened", "draft": True, "title": "Draft: feat(x): add b",
  "source_branch": "feat/ex-1", "target_branch": "staging", "sha": sys.argv[1], "web_url": sys.argv[3],
  "labels": sys.argv[2].split(","), "head_pipeline": {"status": sys.argv[4]}}))' "$HEAD_SHA" "$1" "$URL" "${2:-success}" > "$MR_JSON"
  : > "$THREADS"
  rm -f "$CALLS"
}
run() { "$MERGE" "$@" 2>/dev/null; }
judged() {
  local head
  head=$(git -C "$MAIN" rev-parse "refs/remotes/origin/$("$LOOP_DIR/bin/loop-state" get "$1" branch)" 2>/dev/null || echo "$HEAD_SHA")
  printf '%s\n' "Judged commit: $head" '| Criterion | How I checked it (exit code) | On base | On HEAD | Result |' '|---|---|---|---|---|' \
    '| it adds b | test.sh (0) | red: exit 1 | green: exit 0 |'" $([ "$2" = FAIL ] && echo FAIL || echo PASS) |" > "$TMP/notes"
  [ "$2" != PASS+NOTES ] || printf '## Owner must do\n- Walk it on dev.\n' >> "$TMP/notes"
}
verdict() {
  judged "$1" "$2"
  "$REPO/loop/test/witness.sh" "$LOOP_DIR/bin/loop-verdict" loop-verifier "$1" "$2" "$TMP/notes" >/dev/null 2>&1
}
refused() {
  local out
  out=$(run EX-1)
  [ $? -ne 0 ] && ok || fail "$1: expected a non-zero exit"
  out=$(printf '%s\n' "$out" | tail -n 1)
  eq "$1 starts with refused" "${out%%:*}" "refused"
  has "$1" "$out" "$2"
  grep -qv -- '-R gitlab.com/team/web-app --unlabel needs:' "$CALLS" 2>/dev/null && fail "$1: glab changed more than the labels" || ok
}
mr_labels() { python3 -I -c 'import json,sys; print(",".join(json.load(open(sys.argv[1]))["labels"]))' "$MR_JSON"; }

mr_json "owner:you,needs:human-verify"
eq "a task with no state is refused" "$(run EX-9)" "refused: EX-9 has no loop-state"
"$LOOP_DIR/bin/loop-state" set EX-1 working repo=web-app branch=feat/ex-1 mr="$URL"
refused "a task that is not mr-open" "EX-1 is working, not mr-open"
"$LOOP_DIR/bin/loop-state" set EX-1 mr-open
mr_json "owner:you,needs:human-verify,needs:e2e"
has "a dry run refuses an MR with needs:e2e" "$(run --dry-run EX-1)" "still has needs:e2e"
eq "a dry run keeps the labels" "$(mr_labels)" "owner:you,needs:human-verify,needs:e2e"
refused "a refused merge with needs:e2e goes on to the next gate" "the verdict of EX-1 is none"
eq "a refused merge still removes the owner-wait labels" "$(mr_labels)" "owner:you"
"$LOOP_DIR/bin/loop-state" set EX-1 working
mr_json "owner:you,needs:human-verify,needs:e2e,risk:low"
eq "--labels takes a task of any status" "$(run --labels EX-1)" "labels-removed $URL"
eq "--labels keeps the other labels" "$(mr_labels)" "owner:you,risk:low"
"$LOOP_DIR/bin/loop-state" set EX-1 mr-open
mr_json "owner:you,needs:human-verify"
eq "--labels takes an MR URL with no loop-state" "$(run --labels "$URL")" "labels-removed $URL"
eq "--labels by URL removes the label" "$(mr_labels)" "owner:you"
rm -f "$CALLS"
eq "--labels with nothing to remove succeeds" "$(run --labels "$URL")" "labels-removed $URL"
[ -e "$CALLS" ] && fail "--labels with nothing to remove changes nothing" || ok
mr_json "owner:other,needs:human-verify"
eq "--labels refuses an MR of another owner" "$(run --labels "$URL")" "refused: MR !7 lacks the label owner:you"
eq "an MR of another owner keeps its labels" "$(mr_labels)" "owner:other,needs:human-verify"
eq "--labels needs the URL when there is no loop-state" "$(run --labels EX-9)" "refused: EX-9 has no loop-state: give the MR URL"
eq "a merge takes no URL" "$(run "$URL")" "refused: bad task key '$URL'"
mr_json "needs:human-verify"
refused "an MR without the owner label" "lacks the label owner:you"
mr_json "owner:you,needs:human-verify" failed
refused "an MR whose pipeline failed" "pipeline of MR !7 failed"
mr_json "owner:you,needs:human-verify"
echo '{"notes":[{"resolvable":true,"resolved":false}]}' > "$THREADS"
refused "an MR with an unresolved thread" "1 unresolved thread"
mr_json "owner:you,needs:human-verify"
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["has_conflicts"]=True; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
refused "an MR with a conflict" "conflicts with staging"
mr_json "owner:you,needs:human-verify"
refused "an MR with no verdict" "the verdict of EX-1 is none"
verdict EX-1 FAIL
has "a verdict is posted on the MR" "$(cat "$CALLS")" "mr note create 7 -R gitlab.com/team/web-app --resolvable=false -m **Loop verdict: FAIL**"
mr_json "owner:you,needs:human-verify"
refused "an MR whose verdict is FAIL" "the verdict of EX-1 is current FAIL"
judged EX-1 PASS
"$LOOP_DIR/bin/loop-verdict" EX-1 PASS "$TMP/notes" >/dev/null 2>&1
rm -f "$CALLS"
refused "an MR whose PASS no verifier recorded" "the verdict of EX-1 is unproven PASS"
verdict EX-1 PASS
eq "a verdict on the pushed patch is current" "$("$LOOP_DIR/bin/loop-verdict" EX-1 check)" "current PASS"
"$LOOP_DIR/bin/loop-verdict" EX-1 MAYBE "$TMP/notes" >/dev/null 2>&1 && fail "an unknown verdict is refused" || ok
: > "$TMP/empty"
"$LOOP_DIR/bin/loop-verdict" EX-1 PASS "$TMP/empty" >/dev/null 2>&1 && fail "a verdict without notes is refused" || ok
mr_json "owner:you,needs:human-verify"
eq "a dry run only checks the gates" "$(run --dry-run EX-1)" "would merge $URL into staging (pipeline success)"
eq "a dry run changes nothing" "$([ -e "$CALLS" ] && echo called || echo none)" "none"

OUT=$(run EX-1)
LAST=$(printf '%s\n' "$OUT" | tail -n 1)
MERGE_SHA=$(git -C "$ORIGIN" rev-parse staging)
eq "the last line names the merge commit" "$LAST" "merged $MERGE_SHA $URL"
has "the MR is marked ready" "$(cat "$CALLS")" "mr update 7 -R gitlab.com/team/web-app --ready"
eq "the base gets a merge commit" "$(git -C "$ORIGIN" rev-list --count --merges staging)" "1"
eq "the merge keeps the branch name" "$(git -C "$ORIGIN" log -1 --format=%s staging)" "Merge branch 'feat/ex-1' into 'staging'"
has "the merge links the MR" "$(git -C "$ORIGIN" log -1 --format=%B staging)" "See merge request team/web-app!7"
eq "the squash commit has the MR title" "$(git -C "$ORIGIN" log -1 --format=%s staging^2)" "feat(x): add b"
eq "the squash commit sits on the old base" "$(git -C "$ORIGIN" rev-parse staging^2^)" "$(git -C "$MAIN" rev-parse staging)"
eq "the merged branch is deleted on origin" "$(git -C "$ORIGIN" branch --list feat/ex-1)" ""
eq "no temporary worktree is left" "$(git -C "$MAIN" worktree list | wc -l | tr -d ' ')" "1"

git -C "$MAIN" fetch -q origin
git -C "$MAIN" switch -q -c feat/ex-2 origin/staging
echo conflict > "$MAIN/a.txt"
git -C "$MAIN" commit -q -am "change a"
git -C "$MAIN" push -q origin feat/ex-2
git -C "$MAIN" switch -q staging
git -C "$MAIN" reset -q --hard origin/staging
echo other > "$MAIN/a.txt"
git -C "$MAIN" commit -q -am "other a"
git -C "$MAIN" push -q origin staging
HEAD_SHA=$(git -C "$MAIN" rev-parse feat/ex-2)
"$LOOP_DIR/bin/loop-state" set EX-2 mr-open repo=web-app branch=feat/ex-2 mr="$URL"
verdict EX-2 PASS
git -C "$MAIN" switch -q feat/ex-2
echo more >> "$MAIN/a.txt"
git -C "$MAIN" commit -q -am "change a again"
git -C "$MAIN" push -q origin feat/ex-2
git -C "$MAIN" switch -q staging
HEAD_SHA=$(git -C "$MAIN" rev-parse feat/ex-2)
eq "a verdict on an older patch is stale" "$("$LOOP_DIR/bin/loop-verdict" EX-2 check)" "stale PASS"
verdict EX-2 PASS
mr_json "owner:you,needs:human-verify"
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["source_branch"]="feat/ex-2"; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
OUT=$(run EX-2)
eq "a squash conflict exits non-zero" "$?" "1"
eq "a squash conflict names the files" "$(printf '%s\n' "$OUT" | tail -n 1)" "refused: squash conflicts in: a.txt; resolve them on feat/ex-2 first"
eq "a conflict leaves no temporary worktree" "$(git -C "$MAIN" worktree list | wc -l | tr -d ' ')" "1"
eq "a conflict leaves the branch on origin as it was" "$(git -C "$ORIGIN" rev-parse feat/ex-2)" "$HEAD_SHA"

git -C "$MAIN" switch -q -c feat/ex-3 origin/staging
echo four > "$MAIN/c.txt"
git -C "$MAIN" add c.txt
git -C "$MAIN" commit -q -m "add c"
git -C "$MAIN" push -q origin feat/ex-3
git -C "$MAIN" switch -q staging
printf '#!/bin/sh\nwhile read old new ref; do [ "$ref" = refs/heads/staging ] && { echo "You are not allowed to push code to protected branches on this project." >&2; exit 1; }; done\nexit 0\n' > "$ORIGIN/hooks/pre-receive"
chmod +x "$ORIGIN/hooks/pre-receive"
HEAD_SHA=$(git -C "$MAIN" rev-parse feat/ex-3)
BASE_SHA=$(git -C "$ORIGIN" rev-parse staging)
"$LOOP_DIR/bin/loop-state" set EX-3 mr-open repo=web-app branch=feat/ex-3 mr="$URL"
verdict EX-3 PASS
mr_json "owner:you,needs:human-verify"
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["source_branch"]="feat/ex-3"; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
OUT=$(run EX-3)
eq "a protected base exits non-zero" "$?" "1"
has "a protected base sends the owner to the web" "$(printf '%s\n' "$OUT" | tail -n 1)" "refused: GitLab rejected the push to refs/heads/staging as protected"
eq "a protected base leaves the base as it was" "$(git -C "$ORIGIN" rev-parse staging)" "$BASE_SHA"

SELF_URL="https://git.example.com/team/web-app/-/merge_requests/7"
"$LOOP_DIR/bin/loop-state" set EX-4 mr-open repo=web-app branch=feat/ex-3 mr="$SELF_URL"
verdict EX-4 PASS
mr_json "owner:you,needs:human-verify"
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["source_branch"]="feat/ex-3"; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
OUT=$(run EX-4)
eq "a self-hosted merge names the merge commit" "$(printf '%s\n' "$OUT" | tail -n 1)" "merged abc123 $SELF_URL"
has "a self-hosted merge sends the head sha" "$(cat "$CALLS")" "--sha $HEAD_SHA"

git -C "$MAIN" fetch -q origin
git -C "$MAIN" switch -q -c epic/ex-1-thing origin/staging
git -C "$MAIN" push -q origin epic/ex-1-thing
git -C "$MAIN" switch -q -c feat/ex-5 epic/ex-1-thing
echo five > "$MAIN/e.txt"
git -C "$MAIN" add e.txt
git -C "$MAIN" commit -q -m "add e"
git -C "$MAIN" push -q origin feat/ex-5
git -C "$MAIN" switch -q staging
HEAD_SHA=$(git -C "$MAIN" rev-parse feat/ex-5)
rm -f "$MR_JSON.merged"
"$LOOP_DIR/bin/loop-state" set EX-5 mr-open repo=web-app branch=feat/ex-5 base=epic/ex-1-thing mr="$SELF_URL"
verdict EX-5 PASS
mr_json "owner:you,needs:human-verify"
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["source_branch"]="feat/ex-5"; m["target_branch"]="epic/ex-1-thing"; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
eq "a dry run into an Epic branch checks the gates" "$(run --dry-run EX-5)" "would merge $SELF_URL into epic/ex-1-thing (pipeline success)"
export LOOP_ROTA_REPOS="web-app"
rota_notes() {
  python3 -I -c '
import json, sys
for body in sys.argv[1:]:
    print(json.dumps({"notes": [{"body": body, "resolvable": False}]}))' "$@" > "$THREADS"
}
reviews() {
  rota_notes "Spec, standards and bug-hunt read.
Review: no open finding at ${1:-$HEAD_SHA}" "Findings ruled one by one.
Second review: no open finding at ${2:-${1:-$HEAD_SHA}}"
}
mr_into() {
  mr_json "owner:you,needs:human-verify"
  python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["source_branch"]="feat/ex-5"; m["target_branch"]=sys.argv[2]; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON" "$1"
}

mr_into epic/ex-1-thing
has "a rota repo refuses an MR with no review notes" "$(run --dry-run EX-5)" "refused: MR !7 has no note ending with \"Review: no open finding at $HEAD_SHA\" and \"Second review: no open finding at $HEAD_SHA\""
rota_notes "Review: no open finding at $HEAD_SHA"
OUT=$(run --dry-run EX-5)
has "the second review is named when only the first exists" "$OUT" "refused: MR !7 has no note ending with \"Second review: no open finding at $HEAD_SHA\""
case "$OUT" in *'"Review: no open finding'*) fail "the first review is not named when it exists" ;; *) ok ;; esac
rota_notes "Second review: no open finding at $HEAD_SHA"
has "the first review is named when only the second exists" "$(run --dry-run EX-5)" "refused: MR !7 has no note ending with \"Review: no open finding at $HEAD_SHA\""
reviews 0000000000000000000000000000000000000000
has "review notes at another commit are refused" "$(run --dry-run EX-5)" "refused: MR !7 has no note ending with"
rota_notes "Review: no open finding at $HEAD_SHA
Still open: one finding" "Second review: no open finding at $HEAD_SHA"
has "a review note whose last line is not the verdict is refused" "$(run --dry-run EX-5)" "refused: MR !7 has no note ending with \"Review: no open finding at"
reviews "${HEAD_SHA:0:6}"
has "a sha prefix of six characters is refused" "$(run --dry-run EX-5)" "refused: MR !7 has no note ending with"
reviews "${HEAD_SHA:0:7}"
eq "a sha prefix of seven characters is accepted" "$(run --dry-run EX-5)" "would merge $SELF_URL into epic/ex-1-thing (pipeline success)"
reviews
eq "a dry run into an Epic branch passes for a rota repo with both reviews" "$(run --dry-run EX-5)" "would merge $SELF_URL into epic/ex-1-thing (pipeline success)"
[ -e "$CALLS" ] && fail "a refused or dry run changes nothing" || ok

"$LOOP_DIR/bin/loop-state" set EX-6 mr-open repo=web-app branch=feat/ex-5 mr="$SELF_URL"
verdict EX-6 PASS
mr_into staging
BASE_BEFORE=$(git -C "$ORIGIN" rev-parse staging)
reviews
eq "a rota repo's base is handed over in a dry run" "$(run --dry-run EX-6)" "would hand MR $SELF_URL to the merge rota (pipeline success)"
[ -e "$CALLS" ] && fail "a dry run of a handover changes nothing" || ok
mr_into staging
reviews
OUT=$(LOOP_MERGE_HANDS_OVER_ONLY=1 run EX-6)
eq "a machine that never merges still hands over" "$(printf '%s\n' "$OUT" | tail -n 1)" "ready-for-rota $SELF_URL"
mr_into epic/ex-1-thing
reviews
has "but it merges into no Epic branch" "$(LOOP_MERGE_HANDS_OVER_ONLY=1 run EX-5)" "refused: this machine only hands an MR to the merge rota"
[ -e "$CALLS" ] && fail "and changes nothing there" || ok
mr_into staging
reviews
OUT=$(run EX-6)
eq "a rota repo's base is handed over" "$(printf '%s\n' "$OUT" | tail -n 1)" "ready-for-rota $SELF_URL"
eq "the hand-over is recorded" "$("$LOOP_DIR/bin/loop-state" get EX-6 rota)" "yes"
has "the handover removes needs:human-verify" "$(cat "$CALLS")" "mr update 7 -R git.example.com/team/web-app --unlabel needs:human-verify"
has "the handover posts one note with the head sha" "$(cat "$CALLS")" "mr note create 7 -R git.example.com/team/web-app --resolvable=false -m Ready for the merge rota: verified by the card owner at $HEAD_SHA"
case "$(cat "$CALLS")" in *"mr merge"*) fail "the handover never merges" ;; *) ok ;; esac
eq "the handover leaves the base as it was" "$(git -C "$ORIGIN" rev-parse staging)" "$BASE_BEFORE"
eq "the handover leaves the branch on origin" "$(git -C "$ORIGIN" rev-parse feat/ex-5)" "$HEAD_SHA"
mr_into staging
rota_notes "Review: no open finding at $HEAD_SHA" "Second review: no open finding at $HEAD_SHA" "Ready for the merge rota: verified by the card owner at $HEAD_SHA"
OUT=$(run EX-6)
eq "a second handover prints the same line" "$(printf '%s\n' "$OUT" | tail -n 1)" "ready-for-rota $SELF_URL"
case "$(cat "$CALLS")" in *"mr note create"*) fail "a second handover posts no second note" ;; *) ok ;; esac
mr_into staging
reviews
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["has_conflicts"]=True; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON"
has "the handover keeps every gate" "$(run EX-6)" "refused: MR !7 conflicts with staging"
eq "a refused handover changes only the labels" "$(cat "$CALLS")" "mr update 7 -R git.example.com/team/web-app --unlabel needs:human-verify"

mr_into epic/ex-1-thing
reviews
OUT=$(run EX-5)
eq "an Epic merge names the merge commit" "$(printf '%s\n' "$OUT" | tail -n 1)" "merged abc123 $SELF_URL"
has "an Epic merge is a squash through glab" "$(cat "$CALLS")" "mr merge 7 -R git.example.com/team/web-app --squash --remove-source-branch"
eq "an Epic merge pushes nothing to the Epic branch" "$(git -C "$ORIGIN" rev-parse epic/ex-1-thing)" "$(git -C "$ORIGIN" rev-parse staging)"
cp "$TMP/bin/glab" "$TMP/glab.plain"
cat > "$TMP/bin/glab" <<GLAB
#!/bin/bash
case "\$*" in
  *"/pipelines/55/jobs"*) echo '[{"id": 8, "name": "deploy-preview"}, {"id": 9, "name": "review-gate"}]' ;;
  *"/jobs/9/play"*) printf '%s\n' "\$*" >> "$CALLS"; sed -i.bak "s/\"manual\"/\"\$(cat "$TMP/after-play")\"/" "$MR_JSON" ;;
  *) exec "$TMP/glab.plain" "\$@" ;;
esac
GLAB
export LOOP_MERGE_GATE_POLL=0
manual_mr() {
  rm -f "$MR_JSON.merged"
  mr_into epic/ex-1-thing
  python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["head_pipeline"]={"id": 55, "status": sys.argv[2]}; json.dump(m, open(sys.argv[1],"w"))' "$MR_JSON" "$1"
  reviews
}
manual_mr manual
echo success > "$TMP/after-play"
eq "an Epic merge plays the review gate and merges once it is green" "$(run EX-5 | tail -n 1)" "merged abc123 $SELF_URL"
has "the gate is played on the MR's pipeline" "$(cat "$CALLS")" "projects/1/jobs/9/play"
manual_mr manual
echo failed > "$TMP/after-play"
has "a gate that fails refuses the merge" "$(run EX-5)" "refused: the head pipeline of MR !7 is failed"
case "$(cat "$CALLS")" in *"mr merge"*|*"--ready"*) fail "a failed gate leaves the MR unmerged" ;; *) ok ;; esac
manual_mr running
has "a pipeline that does not end refuses the merge" "$(LOOP_MERGE_GATE_WAIT=0 run EX-5)" "refused: the head pipeline of MR !7 is still running"
unset LOOP_ROTA_REPOS

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
