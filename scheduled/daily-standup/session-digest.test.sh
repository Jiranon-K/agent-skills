#!/bin/bash
set -u

SCRIPT="$(cd "$(dirname "$0")" && pwd)/session-digest.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

check() {
  if grep -qF -- "$2" "$WORK/out.md"; then echo "ok   $1"; else echo "FAIL $1: missing '$2'"; FAILED=1; fi
}

refute() {
  if grep -qF -- "$2" "$WORK/out.md"; then echo "FAIL $1: found '$2'"; FAILED=1; else echo "ok   $1"; fi
}

transcript="$WORK/aaaabbbb-0000-0000-0000-000000000000.jsonl"
cat > "$transcript" <<'JSONL'
{"type":"user","uuid":"u1","timestamp":"2026-01-05T03:00:00.000Z","cwd":"/work/web-app","gitBranch":"main","origin":{"kind":"human"},"message":{"role":"user","content":"show the board"}}
{"type":"user","uuid":"u2","timestamp":"2026-01-05T03:01:00.000Z","cwd":"/work/web-app","gitBranch":"main","message":{"role":"user","content":"<command-message>loop:merge-approved</command-message>\n<command-name>/loop:merge-approved</command-name>\n<command-args>EX-50</command-args>"}}
{"type":"assistant","uuid":"a1","timestamp":"2026-01-05T03:02:00.000Z","cwd":"/work/web-app","gitBranch":"main","message":{"role":"assistant","content":[{"type":"text","text":"EX-50 merged"}]}}
{"type":"user","uuid":"u3","timestamp":"2026-01-05T03:03:00.000Z","cwd":"/work/web-app","gitBranch":"main","origin":{"kind":"task-notification"},"message":{"role":"user","content":"<task-notification>pipeline done</task-notification>"}}
JSONL

STANDUP_OUT_DIR="$WORK/out" "$SCRIPT" "$transcript"
cat "$WORK"/out/sessions/2026-01-05/*.md > "$WORK/out.md" 2>/dev/null

check "a typed prompt is kept" "show the board"
check "a slash command with no origin is kept as the user's" "/loop:merge-approved EX-50"
refute "a task notification is not the user's" "task-notification"

exit "$FAILED"
