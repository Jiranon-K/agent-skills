#!/bin/bash
set -u
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

SCRIPT="$(cd "$(dirname "$0")" && pwd)/card-digest.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

check() {
  if grep -qF -- "$2" "$WORK/out.md"; then echo "ok   $1"; else echo "FAIL $1: missing '$2'"; FAILED=1; fi
}

refute() {
  if grep -qF -- "$2" "$WORK/out.md"; then echo "FAIL $1: found '$2'"; FAILED=1; else echo "ok   $1"; fi
}

today="$(date +%Y-%m-%d)"
repo="$WORK/projects/web-app"
mkdir -p "$repo" "$WORK/loop/designs/EX-20" "$WORK/loop/specs" "$WORK/loop/state/tickets" "$WORK/out/sessions/$today"
git -C "$repo" init -q -b main
git -C "$repo" config user.email dev@example.com
git -C "$repo" config user.name Dev
git -C "$repo" commit -q --allow-empty -m "chore: start"
git -C "$repo" checkout -q -b feat/ex-10-login
git -C "$repo" commit -q --allow-empty -m "feat(login): show the error under the field"
git -C "$repo" checkout -q main
git -C "$repo" commit -q --allow-empty -m "docs: fix a typo"
git -C "$repo" commit -q --allow-empty -m "feat(cart): keep the basket after login (EX-11)"
git -C "$repo" -c user.email=other@example.com commit -q --allow-empty -m "feat(admin): EX-99 not mine"

printf 'spec\n' > "$WORK/loop/specs/EX-21.md"
printf 'status=mr-open\nrepo=web-app\n' > "$WORK/loop/state/tickets/EX-10"

cat > "$WORK/out/sessions/$today/web-app__aaaa.md" <<'MD'
# (untitled session)

- Branch: main

### 00:00 User

please test EX-30 on dev

### 00:01 Claude

EX-30 passes. EX-31 is someone else's card.
MD
cat > "$WORK/out/sessions/$today/loop__bbbb.md" <<'MD'
# (untitled session)

### 00:00 Claude

NOTIFY: EX-40
MD
cat > "$WORK/out/sessions/$today/web-app__cccc.md" <<'MD'
# tidy the README

### 00:00 User

tidy the README please
MD

cat > "$WORK/out/sessions/$today/web-app__dddd.md" <<'MD'
# (untitled session)

- Branch: main

### 00:00 User

/loop:board

### 00:01 Claude

EX-50 waits for your verify.

### 00:02 User

/loop:merge-approved EX-50

### 00:03 Claude

EX-50 merged.
MD

STANDUP_REPO_ROOTS="$WORK/projects" STANDUP_OUT_DIR="$WORK/out" LOOP_DIR="$WORK/loop" \
  "$SCRIPT" "$today 00:00" --no-fetch > "$WORK/out.md" 2> "$WORK/err.txt"

check "commit on a card branch counts for the card" "## EX-10"
check "card key from the branch name" "feat(login): show the error under the field"
check "card key from the commit message" "## EX-11"
check "loop worker state" "loop: status=mr-open repo=web-app"
check "loop design package" "## EX-20"
check "loop approved spec" "## EX-21"
check "session whose prompt names the card" "## EX-30"
check "card only mentioned in a session" "EX-31"
check "card named in a later prompt of the session" "## EX-50"
check "session with no card is listed" "tidy the README (web-app__cccc.md)"
check "commit with no card is listed" "web-app"
check "commit with no card subject" "docs: fix a typo"
refute "another author's commit is left out" "EX-99"
refute "a session with no user message is skipped" "EX-40"
refute "the mentioned card gets no section" "## EX-31"

if "$SCRIPT" "yesterday" > /dev/null 2>&1; then echo "FAIL rejects a bad SINCE"; FAILED=1; else echo "ok   rejects a bad SINCE"; fi

exit "$FAILED"
