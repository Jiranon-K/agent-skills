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
has()  { grep -qF -- "$3" "$2" 2>/dev/null && ok || fail "$1: '$3' not in $2"; }

mkdir -p "$LOOP_DIR/bin" "$LOOP_DIR/state" "$TMP/bin"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
MR="$REPO/loop/bin/loop-mr"
BODY="$LOOP_DIR/state/mr-body-EX-1.md"
CALLS="$TMP/glab-calls"
export CALLS MR_JSON="$TMP/mr.json"

git init -q "$TMP/web-app"
git -C "$TMP/web-app" commit -q --allow-empty -m init
git -C "$TMP/web-app" branch -M staging
git -C "$TMP/web-app" switch -q -c loop/ex-1
echo "web-app $TMP/web-app staging repo:web-app" > "$LOOP_DIR/repos"
printf 'LOOP_MR_LABELS="owner:you,needs:human-verify"\nLOOP_GLAB_REPO_web_app="git.example.com/team/web-app"\n' > "$LOOP_DIR/config.sh"
"$LOOP_DIR/bin/loop-state" set EX-1 working repo=web-app branch=loop/ex-1

cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
case "$1 $2" in
  "mr view") cat "$MR_JSON" 2>/dev/null || exit 1 ;;
  "api projects/"*)
    printf '%s\n' "$*" >> "$CALLS"
    while [ $# -gt 0 ]; do [ "$1" = "--input" ] && payload="$2"; shift; done
    cat "$payload" >> "$CALLS"
    python3 -I -c 'import json,sys; print(json.dumps({"iid": 7, "state": "opened", "draft": json.load(open(sys.argv[1]))["title"].startswith("Draft: "), "labels": json.load(open(sys.argv[1]))["labels"].split(","), "web_url": "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"}))' "$payload" > "$MR_JSON" ;;
  "mr create"|"mr update")
    printf '%s\n' "$*" >> "$CALLS"
    labels="" unlabel="" draft=False
    while [ $# -gt 0 ]; do
      [ "$1" = "--label" ] && labels="$2"
      [ "$1" = "--unlabel" ] && unlabel="$2"
      [ "$1" = "--draft" ] && draft=True
      shift
    done
    [ -n "$unlabel" ] && labels=$(python3 -I -c 'import json,sys; print(",".join(label for label in json.load(open(sys.argv[1]))["labels"] if label != sys.argv[2]))' "$MR_JSON" "$unlabel")
    python3 -I -c 'import json,sys; print(json.dumps({"iid": 7, "state": "opened", "draft": sys.argv[2] == "True", "labels": sys.argv[1].split(","), "web_url": "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"}))' "$labels" "$draft" > "$MR_JSON" ;;
esac
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"

run() { (cd "$TMP/web-app" && "$MR" "$@" 2>&1); }
write_body() {
  printf '%s\n' '# feat(x): add the thing' '' '## Why' '' 'Users could not add the thing.' '' \
    '## What changed' '' '- Adds the thing.' '' '```diff' '+ thing' '```' '' \
    '## Scope' '' 'The thing only.' '' \
    '## Blast Radius' '' '**Door:** two-way' '' 'Touches the thing page only.' '' \
    '## Verification' '' '- **Before:** 1 failed' '  **After:** 9 passed' '' \
    '| Criterion | Result | Where | Proof |' '|---|---|---|---|' '| The list loads | passed | local, real API | ac1.png |' > "$BODY"
}
refused() {
  run EX-1 >/dev/null && fail "$1: expected a refusal" || ok
  [ -e "$CALLS" ] && fail "$1: glab was called" || ok
}

run EX-1 >/dev/null && fail "a missing body is refused" || ok
echo 'Full description follows in the next update.' > "$BODY"
refused "a one-line body"
write_body; sed -i.bak '/^```/d' "$BODY"
refused "a change list without a diagram"
write_body; sed -i.bak '/Before/d' "$BODY"
refused "a verification without a before"
write_body; sed -i.bak 's/two-way/maybe/' "$BODY"
refused "a door that is neither one-way nor two-way"
write_body; sed -i.bak '/Criterion/d' "$BODY"
refused "a verification without the results table"
write_body; sed -i.bak '/The list loads/d' "$BODY"
refused "a results table with no row"
write_body; sed -i.bak 's/| passed |/| |/' "$BODY"
refused "a row without a result"
write_body; echo '| The mail arrives | probably | local | none |' >> "$BODY"
refused "a later row with a result of its own wording"
write_body; sed -i.bak 's/local, real API/somewhere/' "$BODY"
refused "a row that does not say where it ran"
write_body; sed -i.bak 's/^## Verification$/## Evidence/' "$BODY"
refused "a renamed section"
write_body; sed -i.bak '/^## Scope$/d' "$BODY"
refused "a body without a scope"
write_body; sed -i.bak -e 's/^## Why$/## Swap/' -e 's/^## Scope$/## Why/' -e 's/^## Swap$/## Scope/' "$BODY"
refused "sections out of order"

write_body
eq "a full body opens the MR and prints its https link on the glab host" "$(run EX-1)" "https://git.example.com/team/web-app/-/merge_requests/7"
has "a repo on a glab host is created through the API, not from its git remotes" "$CALLS" "api projects/team%2Fweb-app/merge_requests --hostname git.example.com --method POST --header Content-Type: application/json"
has "the MR targets the repo's base branch" "$CALLS" '"source_branch": "loop/ex-1", "target_branch": "staging"'
has "the MR is created ready with the title from line 1" "$CALLS" '"title": "feat(x): add the thing"'
has "the labels come from the config" "$CALLS" '"labels": "owner:you,needs:human-verify"'
grep -q '# feat' "$CALLS" && fail "the title line stays out of the description" || ok

lines() { seq 1 "$1" > "$TMP/web-app/big.txt"; git -C "$TMP/web-app" add big.txt; git -C "$TMP/web-app" commit -q -m big; }
git -C "$TMP/web-app" update-ref refs/remotes/origin/staging staging
lines 800
run EX-1 > "$TMP/out"
grep -q 'lines changed' "$TMP/out" && fail "800 changed lines are fine" || ok
lines 801
run EX-1 > "$TMP/out"
has "a larger MR is named" "$TMP/out" "loop-mr: 801 lines changed, more than 800"
has "a larger MR still opens" "$TMP/out" "https://git.example.com/team/web-app/-/merge_requests/7"
echo 'LOOP_MR_WARN_LINES=1000' >> "$LOOP_DIR/config.sh"
run EX-1 > "$TMP/out"
grep -q 'lines changed' "$TMP/out" && fail "the limit comes from the config" || ok
lines 1

run EX-1 e2e >/dev/null
has "a second run updates the same MR and keeps it ready" "$CALLS" "mr update 7 -R git.example.com/team/web-app --ready"
has "e2e adds its label" "$CALLS" "--label owner:you,needs:human-verify,needs:e2e"

eq "e2e-done reports the MR it cleared" "$(cd "$TMP" && "$MR" EX-1 e2e-done 2>&1)" "needs:e2e removed from https://git.example.com/team/web-app/-/merge_requests/7"
has "e2e-done removes only the e2e label" "$CALLS" "mr update 7 -R git.example.com/team/web-app --unlabel needs:e2e"
eq "e2e-done keeps the other labels" "$(python3 -I -c 'import json,sys; print(",".join(json.load(open(sys.argv[1]))["labels"]))' "$MR_JSON")" "owner:you,needs:human-verify"
run EX-1 nonsense >/dev/null && fail "an unknown mode is refused" || ok

"$LOOP_DIR/bin/loop-state" set EX-1 working base=epic/ex-1-thing
rm -f "$MR_JSON" "$CALLS"
run EX-1 >/dev/null
has "a task started on an Epic branch opens its MR into it" "$CALLS" '"source_branch": "loop/ex-1", "target_branch": "epic/ex-1-thing"'
git -C "$TMP/web-app" switch -q -c epic/ex-1-thing
rm -f "$CALLS"
refused "an Epic branch is never an MR source"
git -C "$TMP/web-app" switch -q loop/ex-1
"$LOOP_DIR/bin/loop-state" set EX-1 working base=staging
rm -f "$MR_JSON" "$CALLS"

printf 'LOOP_MR_LABELS="owner:you,needs:human-verify"\n' > "$LOOP_DIR/config.sh"
eq "a repo without a glab host prints GitLab's own link" "$(run EX-1)" "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"

write_rota_body() {
  printf '%s\n' '# feat(x): add the thing' '' '## Why' '' 'Users could not add the thing.' '' \
    '## What changed' '' '- Adds the thing.' '' '```diff' '+ thing' '```' '' \
    '## Tasks' '' '- Add the thing page (AC1: users can add the thing)' '' \
    '## Scope' '' 'The thing only.' '' \
    '## Decisions made by the agent' '' 'None' '' \
    '## Blast Radius' '' '**Door:** two-way' '' 'Touches the thing page only.' '' \
    '## Verification' '' '- **Before:** 1 failed' '  **After:** 9 passed' '' \
    '| Criterion | Result | Where | Proof |' '|---|---|---|---|' '| The list loads | passed | local, real API | ac1.png |' > "$BODY"
}
tradeoffs_before() { awk -v heading="$1" '$0 == heading { print "## Tradeoffs"; print ""; print "None."; print "" } { print }' "$BODY" > "$BODY.new" && mv "$BODY.new" "$BODY"; }
echo 'LOOP_ROTA_REPOS="other web-app"' >> "$LOOP_DIR/config.sh"
rm -f "$MR_JSON" "$CALLS"
write_body
refused "a rota repo refuses a body with no Tasks and no Decisions"
write_rota_body; sed -i.bak '/^## Tasks$/d' "$BODY"
refused "a rota repo refuses a body with no Tasks"
write_rota_body; sed -i.bak '/^## Decisions made by the agent$/d' "$BODY"
refused "a rota repo refuses a body with no Decisions made by the agent"
write_rota_body; sed -i.bak 's/^- Add the thing page.*$/Add the thing page/' "$BODY"
refused "a rota repo refuses Tasks that is not a list"
write_rota_body; sed -i.bak '/^None$/d' "$BODY"
refused "a rota repo refuses an empty Decisions made by the agent"
write_rota_body; sed -i.bak -e 's/^## Tasks$/## Swap/' -e 's/^## Scope$/## Tasks/' -e 's/^## Swap$/## Scope/' "$BODY"
refused "a rota repo refuses Tasks after Scope"
write_rota_body; sed -i.bak -e 's/^## Decisions made by the agent$/## Swap/' -e 's/^## Blast Radius$/## Decisions made by the agent/' -e 's/^## Swap$/## Blast Radius/' "$BODY"
refused "a rota repo refuses Decisions after Blast Radius"
write_rota_body; tradeoffs_before "## Blast Radius"
refused "a rota repo refuses Tradeoffs after Decisions made by the agent"
write_rota_body
eq "a rota repo opens an MR with Tasks and Decisions made by the agent" "$(run EX-1)" "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"
write_rota_body; tradeoffs_before "## Scope"
rm -f "$CALLS"
refused "a rota repo refuses Tradeoffs before Scope"
write_rota_body; tradeoffs_before "## Decisions made by the agent"
rm -f "$CALLS"
eq "a rota repo accepts Tradeoffs between Scope and Decisions made by the agent" "$(run EX-1)" "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"
printf 'LOOP_MR_LABELS="owner:you,needs:human-verify"\n' > "$LOOP_DIR/config.sh"
write_body
rm -f "$CALLS"
eq "a repo outside the rota list keeps the five sections" "$(run EX-1)" "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"

git -C "$TMP/web-app" update-ref refs/remotes/origin/staging staging
mkdir -p "$TMP/web-app/src/app"
echo '<p>x</p>' > "$TMP/web-app/src/app/page.html"
git -C "$TMP/web-app" add src && git -C "$TMP/web-app" commit -q -m ui
rm -f "$MR_JSON" "$CALLS"
write_body
refused "a new MR that changes UI waits for the owner's UX/UI review"
has "the UI refusal names the changed file" <(run EX-1) "src/app/page.html"
"$LOOP_DIR/bin/loop-state" set EX-1 working ui_ok=yes
eq "a UI change opens its MR once the owner passed the UX/UI" "$(run EX-1)" "http://10.0.0.1:3000/team/web-app/-/merge_requests/7"
"$LOOP_DIR/bin/loop-state" set EX-1 ui-review ui=yes 2>/dev/null && fail "ui-review without a screenshot is refused" || ok
eq "a refused ui-review changes nothing" "$("$LOOP_DIR/bin/loop-state" get EX-1 status)" "working"
mkdir -p "$LOOP_DIR/state/e2e-EX-1"
echo "staging is closed" > "$LOOP_DIR/state/e2e-EX-1/not-run.md"
"$LOOP_DIR/bin/loop-state" set EX-1 ui-review ui=yes && ok || fail "a written reason stands in for the screenshots"
rm "$LOOP_DIR/state/e2e-EX-1/not-run.md"; touch "$LOOP_DIR/state/e2e-EX-1/ac1.png"
"$LOOP_DIR/bin/loop-state" set EX-1 ui-review ui=yes
eq "loop-state keeps ui-review as a status" "$("$LOOP_DIR/bin/loop-state" get EX-1 status)" "ui-review"

mkdir -p "$TMP/web-app/db/schema"
echo 'create table x (id int);' > "$TMP/web-app/db/schema/x.sql"
echo 'value = os.getenv("NEW_FLAG")' > "$TMP/web-app/app.py"
echo 'NEW_FLAG:' > "$TMP/web-app/env-contract.yaml"
git -C "$TMP/web-app" add db app.py && git -C "$TMP/web-app" commit -q -m team
printf '%s\n' 'LOOP_ROTA_REPOS="web-app"' "LOOP_MR_SECTIONS='Env=(^|/)env-contract\.yaml$ Schema=^db/schema/'" >> "$LOOP_DIR/config.sh"
write_rota_body
run EX-1 > "$TMP/out"
has "a schema change with no Schema section is named" "$TMP/out" "loop-mr: the branch changes files of Schema, but the description has no '## Schema'"
has "a new env read with no Env section is named" "$TMP/out" "reads an env variable, but the description has no '## Env'"
has "a new env read with no contract change is named" "$TMP/out" "but not env-contract.yaml"
has "the missing sections do not stop the MR" "$TMP/out" "/-/merge_requests/7"
git -C "$TMP/web-app" add env-contract.yaml && git -C "$TMP/web-app" commit -q -m contract
printf '%s\n' '' '## Env' '' 'Names: NEW_FLAG' '' '## Schema' '' 'x' >> "$BODY"
run EX-1 > "$TMP/out"
grep -q 'loop-mr:' "$TMP/out" && fail "a complete description gets no warning: $(cat "$TMP/out")" || ok
echo 'LOOP_ROTA_REPOS=""' >> "$LOOP_DIR/config.sh"
write_body
run EX-1 > "$TMP/out"
grep -q 'loop-mr:' "$TMP/out" && fail "a repo outside the rota gets no section warning" || ok

git -C "$TMP/web-app" switch -q staging
run EX-1 >/dev/null && fail "the base branch is refused" || ok

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
