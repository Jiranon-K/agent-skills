#!/bin/bash
set -u
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

ok() { echo "ok   $1"; }
fail() { echo "FAIL $1"; FAILED=1; }
check() { if grep -qF -- "$2" "$WORK/out.md"; then ok "$1"; else fail "$1: missing '$2'"; fi; }
refute() { if grep -qF -- "$2" "$WORK/out.md"; then fail "$1: found '$2'"; else ok "$1"; fi; }
same() { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1: expected '$3', got '$2'"; fi; }

REMOTE="$WORK/remote"
today="$(date +%Y-%m-%d)"
days_ago() { date -v-"$1"d +%Y-%m-%d 2>/dev/null || date -d "$1 days ago" +%Y-%m-%d; }
mkdir -p "$REMOTE/.claude/scheduled-tasks" "$REMOTE/.claude/projects/-web-app" "$REMOTE/loop/state/tickets" "$REMOTE/Home/web-app" "$WORK/out" "$WORK/none"
ln -s "$HERE" "$REMOTE/.claude/scheduled-tasks/daily-standup"
git -C "$REMOTE/Home/web-app" init -q -b main
git -C "$REMOTE/Home/web-app" config user.email dev@example.com
git -C "$REMOTE/Home/web-app" config user.name Dev
git -C "$REMOTE/Home/web-app" commit -q --allow-empty -m "chore: start"
git -C "$REMOTE/Home/web-app" commit -q --allow-empty -m "feat(login): unpushed work (EX-61)"
git -C "$REMOTE/Home/web-app" commit -q --allow-empty -m "docs: remote typo"
printf 'status=working\nrepo=web-app\n' > "$REMOTE/loop/state/tickets/EX-62"
stamp="$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"
cat > "$REMOTE/.claude/projects/-web-app/aaaabbbb-0000-0000-0000-000000000000.jsonl" <<JSONL
{"type":"user","uuid":"u1","timestamp":"$stamp","cwd":"/work/web-app","gitBranch":"main","origin":{"kind":"human"},"message":{"role":"user","content":"test EX-63 on the notebook"}}
{"type":"assistant","uuid":"a1","timestamp":"$stamp","cwd":"/work/web-app","gitBranch":"main","message":{"role":"assistant","content":[{"type":"text","text":"EX-63 passes"}]}}
JSONL

cat > "$WORK/ssh" <<SSH
#!/bin/bash
[ -e "$WORK/offline" ] && { echo "connect timed out" >&2; exit 255; }
while [ "\$1" = -o ] || [ "\$1" = -l ]; do shift 2; done
shift
cd "$REMOTE" && unset STANDUP_OUT_DIR LOOP_DIR STANDUP_REPO_ROOTS STANDUP_HOSTS_FILE && HOME="$REMOTE" exec bash -c "\$*"
SSH
chmod +x "$WORK/ssh"
echo "notebook me@notebook" > "$WORK/hosts"
export STANDUP_SSH="$WORK/ssh" STANDUP_HOSTS_FILE="$WORK/hosts" STANDUP_OUT_DIR="$WORK/out" LOOP_DIR="$WORK/none" STANDUP_REPO_ROOTS="$WORK/none"
report() { "$HERE/card-digest.sh" "$1" --no-fetch > "$WORK/out.md" 2>/dev/null; }

"$HERE/host-pull.sh" && ok "the pull works" || fail "the pull works"
report "$today 00:00"
check "an unpushed commit of the other machine" "## EX-61"
check "a Loop ticket of the other machine" "status=working repo=web-app [notebook]"
check "a session of the other machine" "## EX-63"
check "the session path can be opened" "hosts/notebook/sessions/$today/"
check "a commit with no card of the other machine" "docs: remote typo"
check "the machine is named as up to date" "(up to date)"
[ -f "$WORK/out/$(grep -oE 'hosts/notebook/sessions/[^)]*' "$WORK/out.md" | head -n 1)" ] && ok "the named digest exists" || fail "the named digest exists"

"$HERE/host-pull.sh" --covered "$today 00:00"
same "a second report of the day keeps its start" "$("$HERE/host-pull.sh" --since notebook "$today 12:00")" "$today 00:00"

printf '%s\t%s\t%s\n' "$(days_ago 1)" "$(days_ago 3) 00:00" "$(days_ago 2) 18:00" > "$WORK/out/hosts/notebook/covered"
same "a day the machine was away is caught up" "$("$HERE/host-pull.sh" --since notebook "$today 00:00")" "$(days_ago 2) 18:00"
same "an older start of the report wins" "$("$HERE/host-pull.sh" --since notebook "$(days_ago 5) 00:00")" "$(days_ago 5) 00:00"

touch "$WORK/offline"
"$HERE/host-pull.sh" --if-older 10 2>/dev/null && ok "a fresh pull is not repeated" || fail "a fresh pull is not repeated"
"$HERE/host-pull.sh" 2>/dev/null && fail "an unreachable machine is an error" || ok "an unreachable machine is an error"
report "$today 00:00"
check "the last evidence stays when the machine is away" "## EX-61"
check "the report says the machine was away" "NOT REACHED NOW"

rm "$WORK/hosts"; rm -rf "$WORK/out/hosts"
report "$today 00:00"
refute "one machine alone has no machines section" "## Other machines"

exit "$FAILED"
