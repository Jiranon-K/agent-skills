#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }

GIT="$TMP/repo"
git init -q "$GIT"
git -C "$GIT" config merge.loop-counter.driver "$REPO/loop/bin/loop-merge-counter %O %A %B"
echo "counts.py merge=loop-counter" >> "$GIT/.git/info/attributes"
printf '# counts\nOPERATIONS = 10\nROUTES = 12\n\nNAME = "x"\n' > "$GIT/counts.py"
printf 'one\n' > "$GIT/other.txt"
git -C "$GIT" add counts.py other.txt
git -C "$GIT" commit -q -m init
git -C "$GIT" branch -M develop
git -C "$GIT" switch -q -c epic
printf '# counts\nOPERATIONS = 12\nROUTES = 14\n\nNAME = "x"\n' > "$GIT/counts.py"
git -C "$GIT" commit -q -am "epic adds two endpoints"
git -C "$GIT" switch -q develop
printf '# counts\nOPERATIONS = 11\nROUTES = 13\n\nNAME = "x"\n' > "$GIT/counts.py"
git -C "$GIT" commit -q -am "develop adds one endpoint"
git -C "$GIT" switch -q epic

git -C "$GIT" merge -q --no-edit develop >/dev/null 2>&1
eq "two sides that both add to a counter merge without a conflict" "$?" "0"
eq "a merged counter adds both sides' changes" "$(sed -n 2,3p "$GIT/counts.py" | paste -sd ' ' -)" "OPERATIONS = 13 ROUTES = 15"
eq "the other lines are kept" "$(sed -n 5p "$GIT/counts.py")" 'NAME = "x"'

git -C "$GIT" switch -q -c epic-two develop~1
printf '# counts\nOPERATIONS = 10\nROUTES = 12\n\nNAME = "epic"\n' > "$GIT/counts.py"
git -C "$GIT" commit -q -am "epic renames"
git -C "$GIT" switch -q -c develop-two develop~1
printf '# counts\nOPERATIONS = 10\nROUTES = 12\n\nNAME = "develop"\n' > "$GIT/counts.py"
git -C "$GIT" commit -q -am "develop renames"
git -C "$GIT" switch -q epic-two
git -C "$GIT" merge -q --no-edit develop-two >/dev/null 2>&1
[ $? -ne 0 ] && ok || fail "a conflict outside the counters is still a conflict"
git -C "$GIT" merge --abort

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
