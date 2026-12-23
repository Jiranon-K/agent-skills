#!/bin/bash
# Tests for loop/bin/loop-state. Run: loop/test/loop-state.test.sh
set -u
cd "$(dirname "$0")/../.."
LS="$(pwd)/loop/bin/loop-state"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop" WT_ROOT="$TMP/worktree" LOOP_ORCA_BIN="$TMP/orca-spy" LOOP_NEXT_BIN="$TMP/next-spy"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/marks"\n' "$TMP" > "$TMP/orca-spy"
printf '#!/bin/bash\necho next >> "%s/nexts"\necho "loop-next: started a run"\n' "$TMP" > "$TMP/next-spy"
chmod +x "$TMP/orca-spy" "$TMP/next-spy"
nexts() { [ -f "$TMP/nexts" ] && wc -l < "$TMP/nexts" | tr -d ' ' || echo 0; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
errs() { "$LS" "${@:2}" >/dev/null 2>&1 && fail "$1: expected an error" || ok; }

# repo / path
mkdir -p "$LOOP_DIR"
printf 'web-app %s staging\nproject-b-web %s develop\nmain-repo %s main\n' "$TMP/web-app" "$TMP/project-b-web" "$TMP/main" > "$LOOP_DIR/repos"
eq "repo" "$("$LS" repo web-app)" "$TMP/web-app staging"
errs "repo unknown" repo nope
eq "path" "$("$LS" path web-app EX-1)" "$TMP/web-app/.claude/worktrees/EX-1"
errs "path unknown repo" path nope EX-1
errs "path needs two args" path web-app
mkdir -p "$WT_ROOT/web-app-EX-9"
eq "path keeps a legacy worktree" "$("$LS" path web-app EX-9)" "$WT_ROOT/web-app-EX-9"

# set / get
"$LS" set EX-1 working repo=web-app
eq "get status" "$("$LS" get EX-1 status)" "working"
eq "get repo" "$("$LS" get EX-1 repo)" "web-app"
eq "get whole file" "$("$LS" get EX-1)" "status=working
repo=web-app"
"$LS" set EX-1 working ui=yes
"$LS" set EX-1 mr-open branch=feat/x mr=https://example.com/mr/1
eq "set keeps earlier keys" "$("$LS" get EX-1 repo)" "web-app"
eq "set keeps ui" "$("$LS" get EX-1 ui)" "yes"
eq "set adds mr" "$("$LS" get EX-1 mr)" "https://example.com/mr/1"
eq "missing key is empty" "$("$LS" get EX-2 repo 2>/dev/null)" ""
errs "get unknown ticket" get EX-2
errs "unknown status" set EX-1 done
errs "unknown key" set EX-1 working foo=bar
errs "first set needs repo" set EX-3 working
errs "ui must be yes or no" set EX-1 working ui=maybe

# list
"$LS" set EX-4 blocked repo=project-b-web
eq "list all" "$("$LS" list)" "EX-1 status=mr-open repo=web-app branch=feat/x mr=https://example.com/mr/1 ui=yes
EX-4 status=blocked repo=project-b-web"
eq "list by status" "$("$LS" list blocked)" "EX-4 status=blocked repo=project-b-web"
eq "list none" "$("$LS" list working)" ""
errs "list unknown status" list done

# reset: no worktree → only state goes
"$LS" reset EX-4
errs "reset removes state" get EX-4
errs "reset unknown ticket" reset EX-4

# reset with a worktree
git init -q --bare "$TMP/origin.git"
git clone -q "$TMP/origin.git" "$TMP/main" 2>/dev/null
git -C "$TMP/main" commit -q --allow-empty -m init
git -C "$TMP/main" push -q origin HEAD 2>/dev/null
mkworktree() {  # $1 = ticket
  "$LS" set "$1" blocked repo=main-repo
  git -C "$TMP/main" worktree add -q --detach "$("$LS" path main-repo "$1")" HEAD
}

mkworktree EX-5
"$LS" reset EX-5
[ -d "$TMP/main/.claude/worktrees/EX-5" ] && fail "reset removes a clean worktree" || ok
errs "reset removes state with worktree" get EX-5

mkworktree EX-6
touch "$TMP/main/.claude/worktrees/EX-6/dirty"
errs "reset refuses uncommitted changes" reset EX-6
[ -d "$TMP/main/.claude/worktrees/EX-6" ] && ok || fail "dirty worktree kept"
eq "dirty keeps state" "$("$LS" get EX-6 status)" "blocked"

mkworktree EX-7
git -C "$TMP/main/.claude/worktrees/EX-7" commit -q --allow-empty -m local
errs "reset refuses unpushed commits" reset EX-7
[ -d "$TMP/main/.claude/worktrees/EX-7" ] && ok || fail "unpushed worktree kept"

grep -q '^main-repo' "$LOOP_DIR/repos" || printf 'main-repo %s main\n' "$TMP/main" >> "$LOOP_DIR/repos"
eq "a new task's worktree is named after it" "$("$LS" path main-repo EX-8)" "$TMP/main/.claude/worktrees/EX-8"
"$LS" set EX-10 working repo=main-repo wt="$TMP/main/.claude/worktrees/loop-1"
eq "a task started in an old slot keeps its slot" "$("$LS" path main-repo EX-10)" "$TMP/main/.claude/worktrees/loop-1"

"$LS" set EX-10 working session=abc-123
eq "set keeps the Worker's session id" "$("$LS" get EX-10 session)" "abc-123"

mkworktree EX-11
"$LS" set EX-11 mr-open mr=https://example.com/mr/2
eq "set shows the status on the task's terminal in Orca" "$(tail -n 1 "$TMP/marks")" "mark $TMP/main/.claude/worktrees/EX-11 รอ verify"
LOCK="$(git -C "$TMP/main/.claude/worktrees/EX-11" rev-parse --absolute-git-dir)/index.lock"
eq "unlock with no lock says so" "$("$LS" unlock EX-11)" "no index.lock"
: > "$LOCK"
errs "unlock refuses a fresh lock" unlock EX-11
touch -t 202001010000 "$LOCK"
echo busy > "$LOCK"
touch -t 202001010000 "$LOCK"
errs "unlock refuses a lock with content" unlock EX-11
: > "$LOCK"
touch -t 202001010000 "$LOCK"
if pgrep -x git >/dev/null; then ok; else
  "$LS" unlock EX-11 >/dev/null
  [ -e "$LOCK" ] && fail "unlock removes an empty stale lock" || ok
fi
errs "unlock unknown ticket" unlock EX-99

git -C "$TMP/main" push -q origin HEAD:refs/heads/main
git -C "$TMP/main" push -q origin HEAD:refs/heads/epic/ex-30-thing
git -C "$TMP/main" push -q origin HEAD:refs/heads/feat/ex-32-plain
eq "base is the repo's base with no epics file" "$("$LS" base main-repo EX-30)" "main"
printf '%s\n' "# key branch" "EX-30 epic/ex-30-thing" "EX-31 epic/ex-31-gone" "EX-32 feat/ex-32-plain" > "$LOOP_DIR/epics"
eq "a mapped Epic branch on origin is ignored while the repo's base has no .epic-branch" "$("$LS" base main-repo EX-30)" "main"
git -C "$TMP/main" switch -q -c with-marker
echo > "$TMP/main/.epic-branch"
git -C "$TMP/main" add .epic-branch
git -C "$TMP/main" commit -q -m "mark the repo for Epic branches"
git -C "$TMP/main" push -q origin with-marker:refs/heads/main
git -C "$TMP/main" switch -q -
eq "a key mapped to an Epic branch on origin gives that branch" "$("$LS" base main-repo EX-30)" "epic/ex-30-thing"
eq "no key gives the repo's base" "$("$LS" base main-repo)" "main"
eq "an unmapped key gives the repo's base" "$("$LS" base main-repo EX-99)" "main"
eq "a mapped Epic branch missing on origin gives the repo's base" "$("$LS" base main-repo EX-31)" "main"
eq "a branch that is not under epic/ gives the repo's base" "$("$LS" base main-repo EX-32)" "main"
eq "the first key that has a branch on origin wins" "$("$LS" base main-repo EX-99,EX-31,EX-30)" "epic/ex-30-thing"
errs "base of an unknown repo" base nope EX-30
git -C "$TMP/main" push -q origin HEAD:refs/heads/epic/ex-35-unlisted HEAD:refs/heads/epic/ex-350-other
eq "an Epic branch on origin needs no line in the epics file" "$("$LS" base main-repo EX-35)" "epic/ex-35-unlisted"
eq "the parent card's key is asked first" "$("$LS" base main-repo EX-30,EX-35)" "epic/ex-30-thing"
mv "$TMP/origin.git" "$TMP/origin.away"
errs "an origin that gives no answer is an error, never the repo's base" base main-repo EX-35
mv "$TMP/origin.away" "$TMP/origin.git"
"$LS" set EX-40 working repo=main-repo
eq "target falls back to the repo's base" "$("$LS" target EX-40)" "main"
"$LS" set EX-40 working base=epic/ex-30-thing
eq "target is the base the ticket started on" "$("$LS" target EX-40)" "epic/ex-30-thing"
eq "set keeps the base key" "$("$LS" get EX-40 base)" "epic/ex-30-thing"
errs "target of an unknown ticket" target EX-98

mkdir -p "$TMP/fake"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/glab-calls"\ncat "%s/glab-answer" 2>/dev/null || exit 1\n' "$TMP" "$TMP" > "$TMP/fake/glab"
chmod +x "$TMP/fake/glab"
REAL_PATH="$PATH"
export PATH="$TMP/fake:$PATH"
EPIC_TIP=$(git -C "$TMP/main" ls-remote --heads origin refs/heads/epic/ex-30-thing | cut -f1)
eq "an Epic without a GitLab project in config.sh has not landed" "$("$LS" landed EX-40)" "no"
echo 'LOOP_GLAB_REPO_main_repo="git.example.com/team/main-repo"' > "$LOOP_DIR/config.sh"
eq "an Epic whose MRs cannot be read has not landed" "$("$LS" landed EX-40)" "no"
eq "an Epic whose MRs cannot be read keeps its branch" "$("$LS" base main-repo EX-30)" "epic/ex-30-thing"
echo '[]' > "$TMP/glab-answer"
eq "an Epic with no merged MR has not landed" "$("$LS" landed EX-40)" "no"
echo '[{"iid": 7, "sha": "0000000"}]' > "$TMP/glab-answer"
eq "an Epic with commits after its merged MR has not landed" "$("$LS" landed EX-40)" "no"
eq "an Epic with commits after its merged MR keeps its branch" "$("$LS" base main-repo EX-30)" "epic/ex-30-thing"
printf '[{"iid": 8, "sha": "%s"}]' "$EPIC_TIP" > "$TMP/glab-answer"
eq "an Epic merged at its tip has landed" "$("$LS" landed EX-40)" "yes"
eq "a landed Epic gives the repo's base" "$("$LS" base main-repo EX-30)" "main"
eq "a ticket keeps the base it started on after the Epic landed" "$("$LS" target EX-40)" "epic/ex-30-thing"
"$LS" set EX-41 working repo=main-repo
eq "a ticket on the repo's base has no Epic to land" "$("$LS" landed EX-41)" "no"
errs "landed of an unknown ticket" landed EX-98
grep -q 'projects/team%2Fmain-repo/merge_requests?state=merged&source_branch=epic/ex-30-thing&target_branch=main' "$TMP/glab-calls" && ok || fail "landed asks for the merged MRs of the Epic branch into the base"
export PATH="$REAL_PATH"
rm "$LOOP_DIR/config.sh"

# a task leaving working frees a Worker slot, so the next run starts
rm -f "$TMP/nexts"
"$LS" set EX-50 working repo=web-app
eq "a new working task starts no run" "$(nexts)" "0"
"$LS" set EX-50 working ui=no
eq "working to working starts no run" "$(nexts)" "0"
out=$("$LS" set EX-50 mr-open mr=https://example.com/mr/50)
eq "working to mr-open starts the next run" "$(nexts)" "1"
eq "set prints nothing when it starts a run" "$out" ""
"$LS" set EX-50 merged
eq "mr-open to merged starts no run" "$(nexts)" "1"
"$LS" set EX-51 blocked repo=web-app
eq "a new blocked task starts no run" "$(nexts)" "1"
"$LS" set EX-52 working repo=web-app
LOOP_NO_NEXT=1 "$LS" set EX-52 blocked
eq "LOOP_NO_NEXT=1 starts no run" "$(nexts)" "1"
"$LS" set EX-53 working repo=web-app
"$LS" set EX-53 blocked
eq "working to blocked starts the next run" "$(nexts)" "2"

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
