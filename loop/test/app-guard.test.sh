#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
GUARD="$PWD/loop/terminal/app-guard"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export LOOP_DIR="$TMP/loop"
mkdir -p "$LOOP_DIR/state/deny"
PASS=0 FAIL=0
ok() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }

for name in loop-work-ex-1-abc loop-design-ex-1-abc loop-check-ex-1-abc loop-app-probe plain; do
  mkdir -p "$TMP/$name"
  echo "gitdir: elsewhere" > "$TMP/$name/.git"
done
mkdir -p "$TMP/main/.git"
printf '%s\n' "Read(**/.env*)" "Bash(git push:*)" "Bash(git -C:*)" "Bash(rm -rf:*)" "WebFetch" "mcp__tracker__create_task" "Bash(~/loop/bin/loop-spec approve:*)" "Edit(/$TMP/rules/**)" > "$LOOP_DIR/state/deny/worker"
cp "$LOOP_DIR/state/deny/worker" "$LOOP_DIR/state/deny/designer"

call() { python3 -I -c 'import json, sys
folder, tool, key, value = sys.argv[1:]
print(json.dumps({"transcript_path": "/home/.claude/projects/" + folder.replace("/", "-") + "/session.jsonl", "cwd": sys.argv[1], "tool_name": tool, "tool_input": {key: value}}))' "$TMP/$1" "$2" "$3" "$4" | CLAUDE_PROJECT_DIR="$TMP/main" "$GUARD"; }
denied() { case "$(call "$2" "$3" "$4" "$5")" in *'"permissionDecision": "deny"'*) ok ;; *) fail "$1" ;; esac; }
allowed() { [ -z "$(call "$2" "$3" "$4" "$5")" ] && ok || fail "$1"; }

W=loop-work-ex-1-abc
denied "a push" $W Bash command "git push origin HEAD"
denied "a bare push" $W Bash command "git push"
denied "a push after another command" $W Bash command "git status && git push"
denied "a push on a second line" $W Bash command $'git status\ngit push'
denied "a push behind an env prefix" $W Bash command "GIT_TRACE=1 env git  push"
denied "a push in a nested shell" $W Bash command "bash -lc 'cd x && git push'"
denied "a push in a substitution" $W Bash command 'echo $(git push)'
denied "rm -rf" $W Bash command "rm -rf /tmp/x"
denied "git -C" $W Bash command "git -C /tmp status"
allowed "a status" $W Bash command "git status --short"
allowed "a command that only starts alike" $W Bash command "git pushy"
allowed "a push named in a message" $W Bash command 'git commit -m "explain git push"'
denied "an env file" $W Read file_path "$TMP/$W/.env.local"
allowed "a source file" $W Read file_path "$TMP/$W/src/a.ts"
denied "an edit of the learned rules" $W Edit file_path "$TMP/rules/learned.md"
allowed "a Worker edits its worktree" $W Edit file_path "$TMP/$W/src/a.ts"
denied "a tracker write" $W mcp__tracker__create_task title x
denied "the same tracker write through the app's connector" $W mcp__0a1b-2c__create_task title x
allowed "a tracker read" $W mcp__0a1b-2c__get_task task EX-1
denied "a script by its ~ path" $W Bash command "~/loop/bin/loop-spec approve EX-1"
denied "a script by its \$HOME path" $W Bash command '"$HOME/loop/bin/loop-spec" approve EX-1'
denied "a script by its full path" $W Bash command "$HOME/loop/bin/loop-spec approve EX-1"
denied "a web fetch" $W WebFetch url https://example.com
denied "a Designer edits its worktree" loop-design-ex-1-abc Edit file_path "$TMP/loop-design-ex-1-abc/src/a.ts"
allowed "a Designer writes its package" loop-design-ex-1-abc Write file_path "$TMP/loop/designs/EX-1/spec.md"
denied "a Designer edits the main checkout" loop-design-ex-1-abc Edit file_path "$TMP/main/src/a.ts"
denied "a role with no deny list" loop-check-ex-1-abc Bash command "git status"
allowed "a worktree outside the Loop" plain Bash command "git push"
allowed "another loop-named worktree" loop-app-probe Bash command "git push"
allowed "a main checkout" main Bash command "git push"

echo "app-guard: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
