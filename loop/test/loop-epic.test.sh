#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_ORCA=off LOOP_NO_NEXT=1 LOOP_DIR="$TMP/loop" HOME="$TMP/home" TMP
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in '$2'" ;; esac; }

mkdir -p "$LOOP_DIR/bin" "$TMP/bin" "$HOME"
ln -s "$REPO/loop/bin/loop-state" "$LOOP_DIR/bin/loop-state"
STATE="$LOOP_DIR/bin/loop-state"
EPIC="$REPO/loop/bin/loop-epic"
for name in web api; do
  git init -q --bare "$TMP/$name.git"
  git init -q "$TMP/$name"
  git -C "$TMP/$name" remote add origin "$TMP/$name.git"
  echo base > "$TMP/$name/shared.txt"
  printf 'epic-merge: %s\n' "$([ $name = web ] && echo squash || echo merge)" > "$TMP/$name/.epic-branch"
  git -C "$TMP/$name" add .
  git -C "$TMP/$name" commit -q -m init
  git -C "$TMP/$name" branch -M develop
  git -C "$TMP/$name" push -q origin develop
  echo "$name $TMP/$name develop repo:$name" >> "$LOOP_DIR/repos"
done
echo "other $TMP/web develop repo:other" >> "$LOOP_DIR/repos"
cat > "$LOOP_DIR/config.sh" <<'CONFIG'
LOOP_EPIC_REPOS="web api"
LOOP_QUEUE_REPOS="web"
LOOP_DEV_READY_FILES='^db/'
LOOP_MR_LABELS="owner:you,needs:human-verify"
LOOP_GLAB_REPO_web="git.example.com/team/web"
LOOP_GLAB_REPO_api="git.example.com/team/api"
CONFIG
cat > "$TMP/bin/glab" <<'GLAB'
#!/bin/bash
printf '%s\n' "$*" >> "$TMP/calls"
name=$(printf '%s' "$*" | sed -n 's|.*projects/team%2F\([a-z]*\)/.*|\1|p')
case "$*" in
  *repository/branches*)
    [ -e "$TMP/refuse" ] && exit 1
    branch=$(printf '%s' "$*" | sed -n 's/.*branch=\([^ ]*\) .*/\1/p')
    git -C "$TMP/$name.git" branch "$branch" develop ;;
  *"--method POST"*) cp "${!#}" "$TMP/payload"; echo '{"iid": 12}' ;;
  *"state=merged"*) cat "$TMP/merged" 2>/dev/null || echo '[]' ;;
  *"state=opened&target_branch"*) cat "$TMP/into" 2>/dev/null || echo '[]' ;;
  *"state=opened&source_branch"*) cat "$TMP/from" 2>/dev/null || echo '[]' ;;
esac
GLAB
chmod +x "$TMP/bin/glab"
export PATH="$TMP/bin:$PATH"
run() { "$EPIC" "$@" 2>&1; }
refused() { local out; out=$(run "${@:3}") && fail "$1: expected a refusal"; has "$1" "$out" "$2"; }

eq "a card with no Epic stays on the base" "$(run ensure web "" "")" "base develop"
eq "a repo that collects no Epics stays on the base" "$(run ensure other EX-1 ex-1-shop)" "base develop"
refused "a name of another Epic is refused" "names none of the keys" ensure web EX-9,EX-1 ex-2-shop
refused "a name with a space is refused" "is not <epic key>-<slug>" ensure web EX-1 "ex-1 shop"
refused "a name with no slug is refused" "is not <epic key>-<slug>" ensure web EX-1 ex-1
eq "a missing Epic branch is made from the base" "$(run ensure web EX-9,EX-1 ex-1-shop)" "created epic/ex-1-shop from develop in web"
eq "the new branch starts at the base" "$(git -C "$TMP/web.git" rev-parse epic/ex-1-shop)" "$(git -C "$TMP/web.git" rev-parse develop)"
eq "the second card uses the same branch" "$(run ensure web EX-9,EX-1 ex-1-store)" "epic epic/ex-1-shop"
eq "another repo takes the name the Epic already has" "$(run ensure api EX-1 ex-1-store)" "created epic/ex-1-shop from develop in api"
touch "$TMP/refuse"
refused "a branch GitLab did not make is refused" "could not create epic/ex-3-new" ensure web EX-3 ex-3-new
rm "$TMP/refuse"
mv "$TMP/api.git" "$TMP/api.away"
refused "an origin that does not answer never falls back to the base" "gave no answer" ensure api EX-1 ex-1-shop
mv "$TMP/api.away" "$TMP/api.git"

git -C "$TMP/web" fetch -q origin
card() {
  git -C "$TMP/web" fetch -q origin
  git -C "$TMP/web" switch -q -C work "origin/$1"
  mkdir -p "$TMP/web/$(dirname "$2")"
  echo "$3" > "$TMP/web/$2"
  git -C "$TMP/web" add -A
  git -C "$TMP/web" commit -q -m "feat: $2"
  git -C "$TMP/web" push -q origin "work:refs/heads/$1"
  git -C "$TMP/web" fetch -q origin
}
printf '# feat(shop): the shop\n\n## Cards\n- EX-9\n' > "$TMP/body.md"
refused "an empty Epic branch has no MR" "has nothing that develop lacks" open web epic/ex-1-shop "$TMP/body.md"
card epic/ex-1-shop db/a.sql one
"$STATE" set EX-9 mr-open repo=web branch=feat/ex-9 base=epic/ex-1-shop
OUT=$(run status web epic/ex-1-shop)
has "status counts the commits" "$OUT" "ahead: 1 commit(s) not in develop"
has "status names the author" "$OUT" "t: feat: db/a.sql"
has "status names the card on its way" "$OUT" "Loop cards not merged: EX-9 status=mr-open"
refused "a card still on its way holds the MR" "cards are still on their way" open web epic/ex-1-shop "$TMP/body.md"
"$STATE" set EX-9 merged
echo '[{"iid": 4, "source_branch": "feat/x", "target_branch": "epic/ex-1-shop", "web_url": "https://u/4"}]' > "$TMP/into"
refused "an open MR into the Epic holds the MR" "are still open: !4" open web epic/ex-1-shop "$TMP/body.md"
rm "$TMP/into"
printf 'no title\n' > "$TMP/bad.md"
refused "a body with no title is refused" "Conventional Commit" open web epic/ex-1-shop "$TMP/bad.md"
OUT=$(run open --reviewer few web epic/ex-1-shop "$TMP/body.md")
eq "open prints the MR" "$(printf '%s\n' "$OUT" | tail -n 1)" "opened https://git.example.com/team/web/-/merge_requests/12"
has "open says when dev-ready is needed" "$OUT" "dev-ready needed: the merge duty adds the label once dev has db/a.sql"
has "open makes the account the reviewer" "$(cat "$TMP/calls")" "mr update 12 -R git.example.com/team/web --reviewer few"
eq "the MR goes from the Epic to the base, finished, squashed as the repo asks" \
  "$(python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["source_branch"], m["target_branch"], m["labels"], m["squash"], m["title"], "|", m["description"].splitlines()[0])' "$TMP/payload")" \
  "epic/ex-1-shop develop owner:you,epic-complete True feat(shop): the shop | ## Cards"
"$STATE" set EX-10 working repo=web branch=feat/ex-10 base=epic/ex-1-shop
run open --early web epic/ex-1-shop "$TMP/body.md" >/dev/null
has "an early MR carries its own label" "$(cat "$TMP/payload")" "owner:you,epic-early-merge"
"$STATE" set EX-10 merged
echo '[{"iid": 12, "source_branch": "epic/ex-1-shop", "target_branch": "develop", "web_url": "https://u/12"}]' > "$TMP/from"
refused "a second MR is refused" "already open: !12" open web epic/ex-1-shop "$TMP/body.md"
rm "$TMP/from"
card develop shared.txt theirs
card epic/ex-1-shop shared.txt ours
refused "a conflict with the base is refused" "conflicts with develop" open web epic/ex-1-shop "$TMP/body.md"
refused "only an Epic branch gets an MR" "is not an Epic branch" open web feat/x "$TMP/body.md"

printf '[{"sha": "%s"}]' "$(git -C "$TMP/web.git" rev-parse epic/ex-1-shop)" > "$TMP/merged"
eq "after the Epic landed the next card gets a new branch" "$(run ensure web EX-1 ex-1-shop)" "created epic/ex-1-shop-2 from develop in web"
card epic/ex-1-shop-2 b.txt two
eq "the card after it joins the new branch" "$(run ensure web EX-1 ex-1-shop)" "epic epic/ex-1-shop-2"
git -C "$TMP/web.git" branch epic/ex-10-far develop
eq "a key is never taken for a longer one" "$(run ensure web EX-10 ex-10-near)" "epic epic/ex-10-far"

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
