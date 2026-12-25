#!/bin/bash
# Loop Engineering runner. Started by /jk-loop:start, and by loop-next when a session ends.
# One run: Coordinator (triage + route + pick, headless) → for each picked task, while Worker slots are free:
#   prepare a worktree and open a Claude Code session in an Orca terminal running `/jk-loop:work <task> <repo> <risk>`.
#   The Worker session claims the task, builds, gets an independent review and verdict, opens an MR and records loop-state itself,
#   then calls loop-next so a freed slot is filled the same day. Each task gets its own worktree (.claude/worktrees/<task>),
#   kept until /jk-loop:merge-approved removes it; it inherits the main checkout's folder trust.
# One task only:                    ONLY_TASK=EX-1 ~/loop/bin/loop-run.sh
# Triage only (no Worker):          TRIAGE_ONLY=1 ~/loop/bin/loop-run.sh
# Parallel Workers (default 2):     LOOP_MAX_WORKERS=3 ~/loop/bin/loop-run.sh
set -u

main() {

LOOP_DIR="$HOME/loop"
CLAIM="$LOOP_DIR/bin/loop-claim"
STATE="$LOOP_DIR/bin/loop-state"   # owns task state and worktree paths
SPEC="$LOOP_DIR/bin/loop-spec"
ORCA_BIN="$LOOP_DIR/bin/loop-orca"
SELF="$0"
[ -L "$SELF" ] && SELF=$(readlink "$SELF")
REFUSE_ASK="$(cd "$(dirname "$SELF")/../terminal" && pwd)/refuse-ask"
CONFIG="$LOOP_DIR/config.sh"
[ -f "$CONFIG" ] || { echo "loop-run: missing $CONFIG (copy loop/config.example.sh and fill it in)" >&2; exit 1; }
. "$CONFIG"
MAX_WORKERS="${LOOP_MAX_WORKERS:-2}"
ROLE="${LOOP_ROLE:-main}"
HELPERS="${LOOP_HELPERS:-}"
HELPER_REPOS=" ${LOOP_HELPER_REPOS:-} "
HELPER_SLOTS="${LOOP_HELPER_SLOTS:-1}"
REFUSED_MINUTES=60
MAX_DESIGNERS="${LOOP_MAX_DESIGNERS:-1}"
ROTA_REPOS=" ${LOOP_ROTA_REPOS:-} "
ROTA_AUTHOR="${LOOP_ROTA_AUTHOR:-}"
WIP_CAP="${LOOP_ROTA_WIP_CAP:-}"
ROTA_MERGED_FILE="$LOOP_DIR/state/rota-merged"
RELEASE_LINE=""
[ -n "$RELEASE_REPO" ] && RELEASE_LINE="🚦 release $RELEASE_REPO: <วัน DD/MM> · merge-back <✅ หรือ ⛔ รอ N commits>"
export PATH="${LOOP_PATH:+$LOOP_PATH:}$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

TODAY=$(date +%F)
NOW=$(date +%H:%M)
LOG="$LOOP_DIR/logs/$TODAY.md"
LAST="$LOOP_DIR/state/last-triage.md"
SPECS="$LOOP_DIR/specs"
LOCK="$LOOP_DIR/state/run.lock"
AGAIN="$LOOP_DIR/state/run.again"
mkdir -p "$LOOP_DIR/logs" "$LOOP_DIR/state"
cd "$LOOP_DIR" || exit 1

SYNC_BLOCKED="$LOOP_DIR/state/sync-blocked"
NEW_SYNC_BLOCK=0
WIP_UNKNOWN="$LOOP_DIR/state/wip-unknown"
WORKTREE_ERROR="$LOOP_DIR/state/worktree-error"
notify() {
  if command -v osascript >/dev/null 2>&1; then
    osascript -e "display notification \"$1\" with title \"Loop\"" >/dev/null 2>&1
    return
  fi
  notify-send Loop "$1" >/dev/null 2>&1
}
log() { printf '%s\n' "$@" >> "$LOG"; }

# One runner at a time. Workers run in their own sessions, so the runner itself is short.
if [ -d "$LOCK" ] && [ -n "$(find "$LOCK" -maxdepth 0 -mmin +60)" ]; then
  rmdir "$LOCK"
fi
full_run() { [ -z "${ONLY_TASK:-}" ] && [ "${TRIAGE_ONLY:-0}" != 1 ]; }
[ "${LOOP_CHAINED:-0}" = 1 ] && full_run && touch "$AGAIN"
if ! mkdir "$LOCK" 2>/dev/null; then
  log "## $NOW skipped — previous run still active"
  exit 0
fi
full_run && rm -f "$AGAIN"

# This run's part of the log starts here; summarize() reads it back.
RUN_START=1
[ -f "$LOG" ] && RUN_START=$(( $(wc -l < "$LOG") + 1 ))
DID=0   # set to 1 when the run changed something or failed, so a summary is worth writing

terminal_label() {
  local terminal
  terminal=$("$ORCA_BIN" terminal 2>/dev/null)
  if [ "${terminal:-orca}" = orca ]; then echo Orca; elif [ "$terminal" = claude-app ]; then echo "Claude app"; else echo "$terminal"; fi
}

# Summary session: turns this run's log into a short Thai digest with a link to every place acted on.
summarize() {
  local section summary
  section=$(tail -n +"$RUN_START" "$LOG")
  summary=$(cd "$LOOP_DIR" && claude -p "สรุปผลการรันรอบนี้ของ Loop Engineering ให้เจ้าของงานอ่าน โดยใช้เฉพาะข้อมูลจาก log ด้านล่าง ห้ามเดา ห้ามเรียก tool

ใช้รูปแบบ Dashboard นี้เป๊ะ ๆ (ภาษาไทย ไม่เกิน 16 บรรทัด ไม่ต้องมีหัวข้ออื่นเพิ่ม):

☀️ Loop <DD/MM> · <HH:MM>
${RELEASE_LINE}

✅ ทำแล้ว    <สรุปสั้น เช่น route 2 ใบ · comment คำถาม 1 ใบ — ลิงก์ task ที่ถูกแก้ทุกใบ> หรือ —
🔨 กำลังทำ   <task → Worker session ที่เปิด (risk) พร้อมลิงก์> หรือ —
🧩 design    <task → Designer session หรือ session รีวิว design (design check) ที่เปิดรอบนี้> (แสดงเฉพาะเมื่อมี)
🧹 cleanup   <บรรทัด \"cleanup: archived … removed … kept …\" จาก log และของที่ kept พร้อมเหตุผล> (แสดงเฉพาะเมื่อมี)
👀 รอรีวิว   <task ที่ design เป็น proposed → สั่ง /jk-loop:design-review <task>> (แสดงเฉพาะเมื่อมี)
⛔ หยุด      <task: เหตุผลสั้น> (แสดงเฉพาะเมื่อมี)
❓ ต้อง grill  <task → ถามใคร เรื่องอะไร> (แสดงเฉพาะเมื่อมี ห้ามยกตัวคำถามมาซ้ำ)
💤 ไม่ขยับ    <N ใบ>

👉 ต้องทำ
1. <action สั้น> → [เปิด](<ลิงก์>)
(เฉพาะเรื่องใหม่รอบนี้: ดู Worker session ใน $(terminal_label), ไปถามข้อมูลของ task ที่เพิ่งติด needs:human ห้ามยกคำถามเก่าที่ยังไม่ได้คำตอบมาซ้ำ ถ้าไม่มีให้เขียน \"ไม่มี\" แทนรายการ)

ถ้ารันพัง ให้บรรทัด ✅ เป็น \"รันไม่สำเร็จ: <สาเหตุสั้น>\" และ 👉 เป็นสิ่งที่ควรเช็ค

รูปแบบลิงก์:
- Workspace task: ใช้ลิงก์ที่อยู่ในตารางของ log เท่านั้น (รูปแบบ $TASK_LINK_EXAMPLE)
- MR: ใช้ URL ตามที่อยู่ใน log
- ไฟล์บนเครื่อง: เขียนเป็น path เต็ม

Log:
$section" --model sonnet --effort medium --permission-mode default --max-turns 2 < /dev/null 2>&1) || return
  mkdir -p "$LOOP_DIR/summaries"
  printf '## %s\n\n%s\n\n' "$NOW" "$summary" >> "$LOOP_DIR/summaries/$TODAY.md"
}

on_exit() {
  [ "$DID" = "1" ] && [ "$ROLE" != helper ] && summarize
  rmdir "$LOCK"
  [ -e "$AGAIN" ] && "$LOOP_DIR/bin/loop-next" >/dev/null
}
trap on_exit EXIT

# Prints the value after "<KEY>: " on the first matching line of $1.
field() { printf '%s\n' "$1" | grep -m1 "^$2:" | sed "s/^$2: *//"; }
pick_value() { printf '%s\n' "$1" | tr ' ' '\n' | sed -n "s/^$2=//p" | head -n 1; }

DENY_COMMON=(
  "Read(**/.env*)" "Edit(**/.env*)" "Write(**/.env*)" "Read(**/.npmrc)"
  "Bash(git push --force:*)" "Bash(git push -f:*)" "Bash(git push --force-with-lease:*)"
  "Bash(git reset:*)" "Bash(git rebase:*)" "Bash(git merge:*)" "Bash(git clean:*)"
  "Bash(glab mr merge:*)" "Bash(glab mr approve:*)" "Bash(rm -rf:*)" "WebFetch"
  "Edit(**/.claude/settings*)" "Write(**/.claude/settings*)" "Edit(/$LOOP_DIR/state/deny/**)" "Write(/$LOOP_DIR/state/deny/**)"
)
WORKSPACE_READ=(
  "mcp__${WORKSPACE_MCP}__list_spaces" "mcp__${WORKSPACE_MCP}__list_sprints" "mcp__${WORKSPACE_MCP}__query_view"
  "mcp__${WORKSPACE_MCP}__get_task" "mcp__${WORKSPACE_MCP}__list_comments"
)
WORKSPACE_DENY=(
  "mcp__${WORKSPACE_MCP}__create_task" "mcp__${WORKSPACE_MCP}__send_task_to_space"
  "mcp__${WORKSPACE_MCP}__add_subtask" "mcp__${WORKSPACE_MCP}__add_dependency"
  "mcp__${WORKSPACE_MCP}__create_space_doc" "mcp__${WORKSPACE_MCP}__update_space_doc"
  "mcp__${WORKSPACE_MCP}__add_doc_image" "mcp__${WORKSPACE_MCP}__send_request"
  "mcp__${WORKSPACE_MCP}__decide_request"
)

LEARNED_DENY=()
for LEARNED in "$LOOP_DIR/learned" "$LOOP_DIR/state/learn" "$HOME/.claude/rules"; do
  LEARNED_DENY+=("Edit(/$LEARNED/**)" "Write(/$LEARNED/**)")
done

WORKER_DENY=(
  "${DENY_COMMON[@]}" "${WORKSPACE_DENY[@]}"
  "Bash(git push:*)" "Bash(git -C:*)" "Bash(glab mr create:*)" "Bash(glab mr update:*)" "Bash(glab api -X:*)" "Bash(glab api --method:*)"
  "Bash(~/loop/bin/loop-spec slice:*)" "Bash($HOME/loop/bin/loop-spec slice:*)"
  "Bash(~/loop/bin/loop-spec approve:*)" "Bash($HOME/loop/bin/loop-spec approve:*)"
  "Bash(~/loop/bin/loop-spec part:*)" "Bash($HOME/loop/bin/loop-spec part:*)"
  "Bash(~/loop/bin/loop-verdict owner:*)" "Bash($HOME/loop/bin/loop-verdict owner:*)"
  "Bash(~/loop/bin/loop-learn approve:*)" "Bash($HOME/loop/bin/loop-learn approve:*)"
  "Bash(~/loop/bin/loop-learn revert:*)" "Bash($HOME/loop/bin/loop-learn revert:*)"
  "Bash(~/loop/bin/loop-sync-epic:*)" "Bash($HOME/loop/bin/loop-sync-epic:*)"
  "${LEARNED_DENY[@]}"
  "${LEARNED_DENY[@]}"
)
READER_DENY=(
  "${DENY_COMMON[@]}" "${WORKSPACE_DENY[@]}" "NotebookEdit"
  "Bash(git push:*)" "Bash(git commit:*)" "Bash(git add:*)" "Bash(git checkout:*)" "Bash(git switch:*)"
  "Bash(~/loop/bin/loop-spec slice:*)" "Bash($HOME/loop/bin/loop-spec slice:*)"
  "Bash(~/loop/bin/loop-learn approve:*)" "Bash($HOME/loop/bin/loop-learn approve:*)"
  "Bash(~/loop/bin/loop-learn revert:*)" "Bash($HOME/loop/bin/loop-learn revert:*)"
  "${LEARNED_DENY[@]}"
  "mcp__${WORKSPACE_MCP}__transition_task" "mcp__${WORKSPACE_MCP}__start_work"
  "mcp__${WORKSPACE_MCP}__finish_work" "mcp__${WORKSPACE_MCP}__update_work_state"
  "mcp__${WORKSPACE_MCP}__add_task_link"
)
DESIGNER_DENY=(
  "${READER_DENY[@]}"
  "Bash(~/loop/bin/loop-spec approve:*)" "Bash($HOME/loop/bin/loop-spec approve:*)"
  "Bash(~/loop/bin/loop-spec part:*)" "Bash($HOME/loop/bin/loop-spec part:*)"
  "Bash(~/loop/bin/loop-spec feedback:*)" "Bash($HOME/loop/bin/loop-spec feedback:*)"
)
CHECKER_DENY=("${READER_DENY[@]}")
for PACKAGE_FILE in spec.md design.md grounding.md "parts/**" "sketch/**"; do
  CHECKER_DENY+=("Edit(/$LOOP_DIR/designs/*/$PACKAGE_FILE)" "Write(/$LOOP_DIR/designs/*/$PACKAGE_FILE)")
done

write_deny_lists() {
  mkdir -p "$LOOP_DIR/state/deny"
  printf '%s\n' "${WORKER_DENY[@]}" > "$LOOP_DIR/state/deny/worker"
  printf '%s\n' "${DESIGNER_DENY[@]}" > "$LOOP_DIR/state/deny/designer"
  printf '%s\n' "${CHECKER_DENY[@]}" > "$LOOP_DIR/state/deny/checker"
}

in_app() { [ "$("$ORCA_BIN" terminal 2>/dev/null)" = claude-app ]; }

request_app_session() {
  local name="$1" folder="$2" command="$3" how="$4" request="$LOOP_DIR/state/launch-${1// /-}.json" main
  read -r main _ < <("$STATE" repo "$SESSION_REPO")
  python3 -I -c 'import json, sys
name, repo, main, command, how, model, effort = sys.argv[1:]
prompt = command
if command.startswith("/"):
    skill, _, arguments = command[1:].partition(" ")
    prompt = "Use the Skill tool with the skill `%s` and the arguments `%s`, and follow it to the end." % (skill, arguments)
print(json.dumps({"task": name.split(" ", 1)[1], "repo": repo, "main": main, "prompt": prompt, "resume": how == "--resume", "model": model, "effort": effort}))' \
    "$name" "$SESSION_REPO" "$main" "$command" "$how" "${SESSION_MODEL:-sonnet}" "${SESSION_EFFORT:-medium}" > "$request" || return 1
  "$ORCA_BIN" launch "$name" "$folder" "$request" 2>&1 || return 1
  echo "Claude app session '$name' waits for /jk-loop:start to open it"
}

session_settings() {
  python3 -I -c 'import json, shlex, sys
hook = {"type": "command", "command": shlex.quote(sys.argv[1]), "timeout": 60}
print(json.dumps({"hooks": {"PreToolUse": [{"matcher": "Bash", "hooks": [hook]}]}}))' "$REFUSE_ASK"
}

write_launcher() {
  local script="$1" folder="$2"
  shift 2
  { printf '#!/bin/bash\ncd %q || exit 1\nexec' "$folder"; printf ' %q' "$@"; printf '\n'; } > "$script"
}

open_session() {
  local name="$1" folder="$2" session="$3" command="$4" how="${5:---session-id}" dirs=("$LOOP_DIR") remote=() line script
  if in_app; then request_app_session "$name" "$folder" "$command" "$how"; return; fi
  [ "${LOOP_REMOTE_CONTROL:-0}" != 1 ] || remote=(--remote-control "$name")
  while IFS= read -r line; do [ -n "$line" ] && dirs+=("$line"); done <<< "${SESSION_DIRS:-}"
  script="$LOOP_DIR/state/launch-${name// /-}.sh"
  write_launcher "$script" "$folder" env LOOP_CHECK_TASK="${CHECK_TASK:-}" CLAUDE_CODE_SUBAGENT_MODEL=sonnet CLAUDE_CODE_SUBAGENT_EFFORT=high claude "$how" "$session" -n "$name" --model "${SESSION_MODEL:-sonnet}" --effort "${SESSION_EFFORT:-medium}" \
    --permission-mode bypassPermissions --settings "$(session_settings)" --add-dir "${dirs[@]}" ${remote[@]+"${remote[@]}"} --disallowedTools "${SESSION_DENY[@]}" -- "$command"
  "$ORCA_BIN" launch "$name" "$folder" "$script" 2>&1 || return 1
  echo "$(terminal_label) session '$name' (claude --resume $session)"
}

new_session_id() { python3 -I -c 'import uuid; print(uuid.uuid4())'; }

resume_prompt() {
  local returned="$LOOP_DIR/state/owner-test-$1.md"
  if [ -f "$returned" ]; then
    echo "The owner tested the MR of $1 and it did not pass. Read $returned, then follow 'Sent back by the owner' under 'After the handoff' of the jk-loop:work skill ($HOME/.claude/skills/jk-loop/skills/work/SKILL.md)."
    return
  fi
  echo "The session was closed before the task ended. Continue the task from where you stopped."
}

resume_dead_workers() {
  local task repo wt session where
  while read -r task _; do
    [ -n "$task" ] || continue
    session=$("$STATE" get "$task" session)
    [ -n "$session" ] || continue
    wt=$("$STATE" path "$("$STATE" get "$task" repo)" "$task")
    [ -d "$wt" ] || continue
    "$ORCA_BIN" alive "$wt" >/dev/null 2>&1 && continue
    DID=1
    SESSION_DENY=("${WORKER_DENY[@]}")
    SESSION_REPO=$("$STATE" get "$task" repo)
    if where=$(open_session "loop $task" "$wt" "$session" "$(resume_prompt "$task")" --resume); then
      log "## $NOW worker resumed $task — $where" ""
    else
      log "## $NOW worker resume FAILED — $task: $where" ""
      notify "เปิด Worker $task ต่อไม่ได้"
    fi
  done < <("$STATE" list working)
}

is_rota_repo() { case "$ROTA_REPOS" in *" $1 "*) return 0 ;; esac; return 1; }

glab_project_of() {
  local name="LOOP_GLAB_REPO_$(echo "$1" | tr -c 'A-Za-z0-9\n' '_')"
  echo "${!name:-}"
}

mr_state() {
  local url="$1" repo="$2" rest project
  rest="${url#https://}"
  project=$(glab_project_of "$repo")
  [ -n "$project" ] || project="${rest%%/-/*}"
  glab mr view "${rest##*/merge_requests/}" -R "$project" -F json </dev/null 2>/dev/null \
    | python3 -I -c 'import json, sys; print(json.load(sys.stdin).get("state", ""))' 2>/dev/null
}

record_rota_merges() {
  local task repo base mr
  while read -r task _; do
    [ -n "$task" ] || continue
    repo=$("$STATE" get "$task" repo)
    is_rota_repo "$repo" || continue
    read -r _ base < <("$STATE" repo "$repo") || continue
    [ "$("$STATE" target "$task")" = "$base" ] || continue
    mr=$("$STATE" get "$task" mr)
    [ "$(mr_state "$mr" "$repo")" = merged ] || continue
    "$STATE" set "$task" merged
    echo "$task $mr" >> "$ROTA_MERGED_FILE"
    DID=1
    log "## $NOW merged by the merge rota — $task $mr"
  done < <("$STATE" list mr-open)
}

landed_epic_tasks() {
  local task repo base seen="" landed=""
  while read -r task _; do
    [ -n "$task" ] || continue
    repo=$("$STATE" get "$task" repo)
    base=$("$STATE" get "$task" base)
    case "$base" in epic/*) ;; *) continue ;; esac
    case "$seen" in *"|$repo $base|"*) ;; *)
      seen="$seen|$repo $base|"
      [ "$("$STATE" landed "$task" 2>/dev/null)" = yes ] && landed="$landed|$repo $base|" ;;
    esac
    case "$landed" in *"|$repo $base|"*) echo "- $task $base" ;; esac
  done < <("$STATE" list merged)
}

rota_open_mrs() {
  local repo="$1" dir="$2" base="$3" project out args
  [ -n "$ROTA_AUTHOR" ] || { echo 0; return; }
  args=(--author "$ROTA_AUTHOR" --target-branch "$base" --per-page 100 -F json)
  project=$(glab_project_of "$repo")
  [ -z "$project" ] || args+=(-R "$project")
  if ! out=$(cd "$dir" && glab mr list "${args[@]}" </dev/null 2>/dev/null); then
    log "## $NOW merge-rota WIP: could not list the open MRs of $repo; its new cards wait"
    echo "$repo" >> "$WIP_UNKNOWN"
    echo 0
    return
  fi
  printf '%s' "$out" | python3 -I -c 'import json, sys; print(len(json.load(sys.stdin)))' 2>/dev/null || echo 0
}

rota_wip() {
  : > "$WIP_UNKNOWN"
  [ -n "$WIP_CAP" ] || { echo 0; return; }
  local total=0 repo dir base task
  while read -r repo dir base _; do
    is_rota_repo "$repo" || continue
    total=$((total + $(rota_open_mrs "$repo" "$dir" "$base")))
  done < "$LOOP_DIR/repos"
  while read -r task _; do
    [ -n "$task" ] || continue
    repo=$("$STATE" get "$task" repo)
    is_rota_repo "$repo" || continue
    read -r _ base < <("$STATE" repo "$repo") || continue
    [ "$("$STATE" target "$task")" = "$base" ] && total=$((total + 1))
  done < <("$STATE" list working)
  echo "$total"
}

on_another_epic() {
  local target
  target=$("$STATE" target "$1" 2>/dev/null)
  case "$target" in epic/*) ;; *) return 1 ;; esac
  case ",$(echo "$2" | tr '[:upper:]' '[:lower:]')," in *",$(echo "$target" | sed -E 's|^epic/([a-z]+-[0-9]+).*|\1|'),"*) return 1 ;; esac
  [ "$("$STATE" landed "$1" 2>/dev/null)" != yes ]
}

blocker_unfinished() {
  local blocker status
  for blocker in ${1//,/ }; do
    status=$("$STATE" get "$blocker" status 2>/dev/null)
    if [ -n "$status" ] && [ "$status" != merged ]; then echo "$blocker"; return 0; fi
    if printf '%s\n' "$PICKS" | grep -q "^$blocker "; then echo "$blocker"; return 0; fi
    if [ "$status" = merged ] && on_another_epic "$blocker" "${2:-}"; then echo "$blocker (on another Epic branch)"; return 0; fi
  done
  return 1
}

trim_idle_sessions() {
  in_app && return
  local task wt seen live=0 idle=""
  while read -r task _; do
    [ -n "$task" ] || continue
    wt=$("$STATE" path "$("$STATE" get "$task" repo)" "$task")
    seen=$("$ORCA_BIN" alive "$wt" 2>/dev/null) || continue
    live=$((live + 1))
    case "$("$STATE" get "$task" status)" in mr-open|ready-to-ship|ui-review) idle="$idle$seen $task $wt"$'\n' ;; esac
  done < <("$STATE" list)
  while [ "$live" -gt "$MAX_WORKERS" ] && read -r _ task wt; do
    [ -n "$task" ] || break
    "$ORCA_BIN" close "$wt" >/dev/null 2>&1 || continue
    live=$((live - 1))
    log "## $NOW closed the idle session of $task (claude --resume $("$STATE" get "$task" session) opens it again)"
  done < <(printf '%s' "$idle" | sort -n)
}

open_reader_session() {
  local name="$1" repos="$2" command="$3" first_dir="" repo repo_dir base status
  SESSION_DIRS=""
  for repo in ${repos//,/ }; do
    read -r repo_dir base < <("$STATE" repo "$repo" 2>/dev/null)
    git -C "$repo_dir" fetch -q origin "$base" 2>/dev/null
    SESSION_DENY+=("Edit(/$repo_dir/**)" "Write(/$repo_dir/**)")
    if [ -z "$first_dir" ]; then first_dir="$repo_dir"; continue; fi
    SESSION_DIRS="$SESSION_DIRS$repo_dir"$'\n'
  done
  SESSION_REPO="${repos%%,*}"
  open_session "$name" "$first_dir" "$(new_session_id)" "$command"
  status=$?
  SESSION_DIRS=""
  return $status
}

unknown_repo_in() {
  local repo
  for repo in ${1//,/ }; do "$STATE" repo "$repo" >/dev/null 2>&1 || { echo "$repo"; return 0; }; done
  return 1
}

start_designer() {
  local task="$1" repos="$2" risk="${3:-?}" unknown where
  if unknown=$(unknown_repo_in "$repos"); then
    log "## $NOW designer skipped — unknown repo '$unknown' for $task (add it to $LOOP_DIR/repos)"
    return
  fi
  if ! "$SPEC" start "$task" "$repos" "$risk" 2>/dev/null; then
    log "## $NOW designer skipped — $task: design is $("$SPEC" status "$task")"
    return
  fi
  DID=1
  SESSION_DENY=("${DESIGNER_DENY[@]}")
  if where=$(open_reader_session "design $task" "$repos" "/jk-loop:design $task $repos $risk"); then
    log "## $NOW designer started $task ($repos, risk:$risk) — $where" "package: $("$SPEC" path "$task")" ""
    notify "Designer เริ่ม $task ($repos, risk:$risk)"
  else
    "$SPEC" block "$task" "could not open a session: $where"
    log "## $NOW designer FAILED — $task: could not open a session: $where" ""
    notify "เปิด Designer session ไม่ได้ ($task)"
  fi
}

start_design_check() {
  local task="$1" repos="$2" risk="$3" where
  "$SPEC" check "$task" 2>/dev/null || return 0
  DID=1
  SESSION_DENY=("${CHECKER_DENY[@]}")
  if where=$(SESSION_EFFORT=high CHECK_TASK="$task"; open_reader_session "check $task" "$repos" "/jk-loop:design-check $task $repos $risk"); then
    log "## $NOW design check started $task ($repos, risk:$risk) — $where" ""
    notify "เริ่มรีวิว design $task"
  else
    "$SPEC" escalate "$task" "could not open a design-check session: $where"
    log "## $NOW design check FAILED — $task: could not open a session: $where; the design waits for the owner" ""
    notify "เปิด session รีวิว design ไม่ได้ ($task)"
  fi
}

start_design_checks() {
  local task repos risk
  while read -r task _ repos risk; do
    [ -n "$task" ] || continue
    [ -z "${ONLY_TASK:-}" ] || [ "$task" = "$ONLY_TASK" ] || continue
    start_design_check "$task" "${repos#repo=}" "${risk#risk=}"
  done < <("$SPEC" list checking)
}

epic_behind() {
  git -C "$1" rev-list --count "origin/$2..origin/$3" 2>/dev/null || echo "?"
}

block_sync() {
  grep -qx "$1 $2 $3" "$SYNC_BLOCKED" 2>/dev/null && return 0
  echo "$1 $2 $3" >> "$SYNC_BLOCKED"
  NEW_SYNC_BLOCK=1
}

unblock_sync() {
  [ -f "$SYNC_BLOCKED" ] || return 0
  grep -v "^$1 [^ ]* $2\$" "$SYNC_BLOCKED" > "$SYNC_BLOCKED.next"
  mv "$SYNC_BLOCKED.next" "$SYNC_BLOCKED"
}

prune_sync_blocked() {
  local repo epic base repo_dir repo_base
  find "$LOOP_DIR/state" -maxdepth 1 -type d -name 'sync-running-*' -mmin +60 -exec rmdir {} + 2>/dev/null
  [ -s "$SYNC_BLOCKED" ] || return 0
  while read -r repo epic base; do
    read -r repo_dir repo_base < <("$STATE" repo "$repo" 2>/dev/null) || continue
    git -C "$repo_dir" fetch -q origin "$base" "$repo_base" 2>/dev/null || continue
    [ "$(epic_behind "$repo_dir" "$base" "$repo_base")" = 0 ] && unblock_sync "$repo" "$base"
  done < "$SYNC_BLOCKED"
}

epic_overlaps() {
  local fork
  fork=$(git -C "$1" merge-base "origin/$2" "origin/$3" 2>/dev/null) || return 0
  comm -12 <(git -C "$1" diff --name-only "$fork" "origin/$2" | sort -u) <(git -C "$1" diff --name-only "$fork" "origin/$3" | sort -u) | grep -q .
}

background_sync() {
  local repo="$1" epic="$2" base="$3" running="$4" out
  out=$("$LOOP_DIR/bin/loop-sync-epic" --merge "$repo" "$epic" 2>/dev/null | tail -n 1)
  case "$out" in
    merged*|"up to date"*)
      unblock_sync "$repo" "$base"
      log "## $(date +%H:%M) epic sync — $base: $out" ;;
    *)
      log "## $(date +%H:%M) epic sync FAILED — $base did not merge: ${out:-no answer}"
      notify "sync $base ไม่ผ่าน" ;;
  esac
  rmdir "$running"
  case "$out" in merged*|"up to date"*) "$LOOP_DIR/bin/loop-next" >/dev/null ;; esac
}

epic_key_of() {
  local key
  for key in ${2//,/ }; do
    case "$1" in "epic/$(echo "$key" | tr '[:upper:]' '[:lower:]')-"*) echo "$key"; return ;; esac
  done
  echo "${2%%,*}"
}

sync_epic() {
  local task="$1" repo="$2" repo_dir="$3" base="$4" repo_base="$5" epic="$6" behind running
  [ "$base" != "$repo_base" ] || return 0
  behind=$(epic_behind "$repo_dir" "$base" "$repo_base")
  [ "$behind" != 0 ] || return 0
  if ! epic_overlaps "$repo_dir" "$base" "$repo_base"; then
    log "## $NOW epic sync not needed — $task: $base is $behind commit(s) behind $repo_base, but they touch no file of the Epic"
    return 0
  fi
  running="$LOOP_DIR/state/sync-running-$repo"
  if [ -d "$running" ]; then
    log "## $NOW worker skipped — $task: the sync of $base is still running"
    return 1
  fi
  if [ -z "${ONLY_TASK:-}" ] && grep -q "^$repo [^ ]* $base\$" "$SYNC_BLOCKED" 2>/dev/null; then
    log "## $NOW worker skipped — $task: the last sync of $base did not merge; merge $repo_base into it by hand, or run /jk-loop:start $task"
    return 1
  fi
  block_sync "$repo" "$epic" "$base"
  DID=1
  mkdir "$running" 2>/dev/null || { log "## $NOW worker skipped — $task: the sync of $base is still running"; return 1; }
  log "## $NOW worker skipped — $task: $base is $behind commit(s) behind $repo_base and shares files with them; loop-sync-epic --merge $repo $epic runs in the background"
  ( trap - EXIT; trap '' HUP; background_sync "$repo" "$epic" "$base" "$running" ) </dev/null >/dev/null 2>&1 &
  return 1
}

start_worker() {
  local task="$1" repo="$2" risk="${3:-?}" epic_keys="${4:-}" repo_dir repo_base base behind wt branch where session
  if ! read -r repo_dir repo_base < <("$STATE" repo "$repo" 2>/dev/null) || [ -z "$repo_base" ]; then
    log "## $NOW worker skipped — unknown repo '$repo' for $task (add it to $LOOP_DIR/repos)"
    return
  fi
  if [ "$repo" = "$RELEASE_REPO" ] && [ "$MERGE_BACK_PENDING" != "0" ]; then
    log "## $NOW worker skipped — $task: $RELEASE_REPO merge-back master → staging pending ($MERGE_BACK_PENDING commits)"
    return
  fi
  if [ "$ROLE" != helper ] && "$CLAIM" was-offered "$task" 2>/dev/null && ! WHY=$("$CLAIM" withdraw "$task" 2>&1); then
    log "## $NOW worker skipped — $task was offered to a helper: ${WHY#loop-claim: }"
    return
  fi
  if "$STATE" get "$task" >/dev/null; then
    log "## $NOW worker skipped — $task already handled ($("$STATE" get "$task" status))"
    return
  fi

  if ! base=$("$STATE" base "$repo" "$epic_keys" 2>&1); then
    log "## $NOW worker skipped — $task: ${base#loop-state: }"
    DID=1
    return
  fi
  if ! git -C "$repo_dir" fetch -q origin "$base" "$repo_base" 2>/dev/null; then
    log "## $NOW worker FAILED — $task: could not fetch $base of $repo"
    DID=1
    return
  fi
  if ! sync_epic "$task" "$repo" "$repo_dir" "$base" "$repo_base" "$(epic_key_of "$base" "$epic_keys")"; then
    return
  fi

  wt=$("$STATE" path "$repo" "$task")
  if [ -e "$wt" ]; then
    log "## $NOW worker skipped — $task: $wt already exists (remove it, or finish the task by hand)"
    return
  fi
  branch="loop/$(echo "$task" | tr '[:upper:]' '[:lower:]')"
  if git -C "$repo_dir" show-ref --verify -q "refs/heads/$branch"; then
    if [ -n "$(git -C "$repo_dir" rev-list -1 "origin/$base..$branch" 2>/dev/null)" ]; then
      log "## $NOW worker skipped — $task: $branch already exists with commits not on origin/$base (push or delete it by hand)"
      notify "Worker ข้าม $task: branch $branch ค้างและมี commit"
      return
    fi
    git -C "$repo_dir" branch -D "$branch" >/dev/null 2>&1
    log "## $NOW worker: removed stale $branch of $task (no commits beyond origin/$base)"
  fi
  if in_app; then
    "$STATE" set "$task" working repo="$repo" branch="$branch" base="$base"
    open_worker "$task" "$repo" "$risk" "$wt" ""
    return
  fi
  mkdir -p "$(dirname "$wt")"
  if ! { git -C "$repo_dir" worktree add --no-track -b "$branch" "$wt" "origin/$base" >/dev/null 2>"$WORKTREE_ERROR"; }; then
    log "## $NOW worker FAILED — $task: could not create worktree $wt on $branch from origin/$base: $(tail -n 1 "$WORKTREE_ERROR")"
    notify "Worker สร้าง worktree ไม่ได้ ($task)"
    DID=1
    return
  fi
  "$HOME/.claude/hooks/wt-setup" "$wt" >/dev/null 2>&1 || log "## $NOW worker: wt-setup failed for $wt (local files not linked)"
  session=$(new_session_id)
  "$STATE" set "$task" working repo="$repo" branch="$branch" base="$base" session="$session"
  open_worker "$task" "$repo" "$risk" "$wt" "$session"
}

open_worker() {
  local task="$1" repo="$2" risk="$3" wt="$4" session="$5" where
  DID=1
  SESSION_REPO="$repo"
  SESSION_DENY=("${WORKER_DENY[@]}")
  if where=$(open_session "loop $task" "$wt" "$session" "/jk-loop:work $task $repo $risk"); then
    log "## $NOW worker started $task ($repo, risk:$risk) — $where" "worktree: $wt" ""
    notify "Worker เริ่ม $task ($repo, risk:$risk)"
  else
    LOOP_NO_NEXT=1 "$STATE" set "$task" blocked
    log "## $NOW worker FAILED — $task: could not open a session: $where" ""
    notify "เปิด Worker session ไม่ได้ ($task)"
  fi
}

working_here() { "$STATE" list working | grep -v ' host='; }

renew_claims() {
  local task rest why
  while read -r task rest; do
    [ -n "$task" ] || continue
    if [ "${rest%% *}" = status=merged ]; then "$CLAIM" free "$task" >/dev/null 2>&1; continue; fi
    why=$("$CLAIM" renew "$task" 2>&1) && continue
    [ $? -eq 1 ] || { log "## $NOW claim of $task not renewed: ${why#loop-claim: }"; continue; }
    [ "${rest%% *}" = status=blocked ] && continue
    DID=1
    LOOP_NO_NEXT=1 "$STATE" set "$task" blocked
    "$ORCA_BIN" close "$("$STATE" path "$("$STATE" get "$task" repo)" "$task")" >/dev/null 2>&1
    log "## $NOW worker stopped — ${why#loop-claim: }; its commits stay in the worktree"
    notify "หยุด $task: เครื่องอื่นรับไปแล้ว"
  done < <("$STATE" list)
}

was_refused() { [ -n "$(find "$LOOP_DIR/state/refused/$1" -maxdepth 0 -mmin -"$REFUSED_MINUTES" 2>/dev/null)" ]; }

take_offers() {
  local offers task state holder left repo risk epics free why
  free=$((MAX_WORKERS - $(working_here | grep -c .)))
  [ "$free" -gt 0 ] || return 0
  offers=$("$CLAIM" list 2>&1) || { log "## $NOW no offers read: ${offers#loop-claim: }"; return; }
  while read -r task state holder left repo risk epics; do
    [ -n "$task" ] && [ "$free" -gt 0 ] || continue
    [ "$state" = offered ] || continue
    "$STATE" get "$task" >/dev/null && continue
    "$STATE" repo "$repo" >/dev/null 2>&1 || continue
    was_refused "$task" && continue
    why=$("$CLAIM" take "$task" 2>&1) || { log "## $NOW offer not taken — ${why#loop-claim: }"; continue; }
    [ "$epics" = - ] && epics=""
    start_worker "$task" "$repo" "$risk" "$epics"
    if [ "$("$STATE" get "$task" status 2>/dev/null)" = working ]; then free=$((free - 1)); continue; fi
    mkdir -p "$LOOP_DIR/state/refused"
    touch "$LOOP_DIR/state/refused/$task"
    "$CLAIM" release "$task" >/dev/null 2>&1
  done <<< "$offers"
}

on_origin() { git -C "$1" ls-remote --exit-code --heads origin "loop/$(echo "$2" | tr '[:upper:]' '[:lower:]')" >/dev/null 2>&1; }

read_offers() {
  OFFERS="" OFFERS_KNOWN=no HELPER_AWAKE=no
  [ -n "$HELPERS" ] || return 0
  if "$LOOP_DIR/bin/loop-remote" awake; then
    HELPER_AWAKE=yes
    WHY=$("$LOOP_DIR/bin/loop-remote" pull 2>&1) || log "## $NOW helpers: $WHY"
  else
    log "## $NOW helpers: none answers, so every card is worked here"
  fi
  if OFFERS=$("$CLAIM" list 2>&1); then OFFERS_KNOWN=yes; return; fi
  log "## $NOW helpers: ${OFFERS#loop-claim: }; no card is offered this round"
  OFFERS=""
}

take_back_lapsed() {
  local task state holder left repo risk epics repo_dir
  while read -r task state holder left repo risk epics; do
    [ -n "$task" ] || continue
    [ "$left" -le 0 ] || { [ "$state" = offered ] && [ "$HELPER_AWAKE" = no ]; } || continue
    case "$("$STATE" get "$task" status 2>/dev/null)" in ""|working) ;; *) continue ;; esac
    read -r repo_dir _ < <("$STATE" repo "$repo" 2>/dev/null) || continue
    if on_origin "$repo_dir" "$task"; then
      log "## $NOW $task stays with $holder, which stopped answering: its branch is already on origin"
      continue
    fi
    [ "$SLOTS" -gt 0 ] || continue
    "$CLAIM" withdraw "$task" >/dev/null 2>&1 || continue
    [ -z "$("$STATE" get "$task" host 2>/dev/null)" ] || "$STATE" drop "$task"
    OFFERS=$(printf '%s\n' "$OFFERS" | grep -v "^$task ")
    log "## $NOW $task taken back from the helpers ($state by $holder)"
    [ "$epics" = - ] && epics=""
    start_worker "$task" "$repo" "$risk" "$epics"
    [ "$("$STATE" get "$task" status 2>/dev/null)" = working ] && SLOTS=$((SLOTS - 1))
  done <<< "$OFFERS"
}

count_helper_free() {
  local task repo busy=0
  HELPER_FREE=0
  [ "$OFFERS_KNOWN" = yes ] && [ "$HELPER_AWAKE" = yes ] && [ "${TRIAGE_ONLY:-0}" != 1 ] || return 0
  while read -r task _ _ _ repo _; do
    [ -n "$task" ] || continue
    case "$("$STATE" get "$task" status 2>/dev/null)" in
      "") busy=$((busy + 1)); is_rota_repo "$repo" && WIP=$((WIP + 1)) ;;
      working) busy=$((busy + 1)) ;;
    esac
  done <<< "$OFFERS"
  [ "$busy" -ge "$HELPER_SLOTS" ] || HELPER_FREE=$((HELPER_SLOTS - busy))
}

offer_to_helper() {
  local task="$1" repo="$2" risk="$3" epics="$4" why
  [ "$HELPER_FREE" -gt 0 ] || return 1
  case "$HELPER_REPOS" in *" $repo "*) ;; *) return 1 ;; esac
  "$STATE" get "$task" >/dev/null 2>&1 && return 1
  if ! why=$("$CLAIM" offer "$task" "$repo" "${risk:-?}" ${epics:+"$epics"} 2>&1); then
    log "## $NOW $task not offered to the helpers: ${why#loop-claim: }"
    return 1
  fi
  HELPER_FREE=$((HELPER_FREE - 1))
  DID=1
  log "## $NOW $task offered to the helper machines ($repo, risk:$risk)"
}

write_deny_lists
if ! WHY=$("$ORCA_BIN" up 2>&1); then
  DID=1
  if [ "$(terminal_label)" = Orca ]; then WHY="Orca did not start"; fi
  log "## $NOW run FAILED — ${WHY#session: }" ""
  notify "เปิด $(terminal_label) ไม่ได้ Loop ไม่ได้รัน"
  exit 1
fi

CLEANED=$("$LOOP_DIR/bin/loop-clean" 2>&1)
[ -n "$CLEANED" ] && { DID=1; log "## $NOW cleanup" "" "$CLEANED" ""; }
PSTACK=$(ls -dt "$HOME"/.claude/plugins/cache/*/pstack/${LOOP_PSTACK_VERSION:-*}/ 2>/dev/null | head -n 1)
[ -n "$PSTACK" ] && ln -sfn "${PSTACK%/}" "$LOOP_DIR/pstack"
if [ "$ROLE" = helper ]; then
  renew_claims
  resume_dead_workers
  record_rota_merges
  rm -f "$ROTA_MERGED_FILE"
  [ -e "$LOOP_DIR/state/paused" ] || take_offers
  exit 0
fi
resume_dead_workers
read_offers

record_rota_merges
[ "${TRIAGE_ONLY:-0}" = 1 ] || start_design_checks

# ---------- Coordinator ----------
PREV="(none)"
[ -f "$LAST" ] && PREV=$(cat "$LAST")
ROTA_MERGED=$(sed 's/^/- /' "$ROTA_MERGED_FILE" 2>/dev/null)
LANDED=$(landed_epic_tasks)
WIP=$(rota_wip)
if [ -n "$WIP_CAP" ]; then WIP_LINE="$WIP of $WIP_CAP"; else WIP_LINE="no cap"; fi
WORKING=$(working_here | grep -c .)
SLOTS=$(( MAX_WORKERS - WORKING ))
[ "$SLOTS" -lt 0 ] && SLOTS=0
[ "${TRIAGE_ONLY:-0}" = "1" ] && SLOTS=0
full_run && take_back_lapsed
count_helper_free
HANDLED=$("$STATE" list | sed 's/^/- /'; printf '%s\n' "$OFFERS" | awk 'NF { print "- " $1 " status=" $2 " host=" $3 }')
DESIGNING_KEYS=$("$SPEC" list designing | cut -d' ' -f1)
DESIGNING=$(printf '%s\n' "$DESIGNING_KEYS" | grep -c .)
[ "${TRIAGE_ONLY:-0}" = "1" ] && MAX_DESIGNERS=0
space_of() { echo "${1%%-*}"; }
designing_in() { printf '%s\n' "$DESIGNING_KEYS" | grep -c "^$1-"; }
max_designers_in() {
  local name="LOOP_MAX_DESIGNERS_$1"
  [ "$MAX_DESIGNERS" = 0 ] && { echo 0; return; }
  echo "${!name:-$MAX_DESIGNERS}"
}
designer_overrides() {
  local name
  for name in $(compgen -v LOOP_MAX_DESIGNERS_); do printf ', %s: %s' "${name#LOOP_MAX_DESIGNERS_}" "$(max_designers_in "${name#LOOP_MAX_DESIGNERS_}")"; done
}
FULL_SPACES=""
for DESIGN_SPACE in $(printf '%s\n' "$DESIGNING_KEYS" | grep . | sed 's/-.*//' | sort -u); do
  [ "$(designing_in "$DESIGN_SPACE")" -ge "$(max_designers_in "$DESIGN_SPACE")" ] && FULL_SPACES="$FULL_SPACES $DESIGN_SPACE"
done
FULL_SPACES="${FULL_SPACES# }"
DESIGNS=$("$SPEC" list | sed 's/^/- /')

# web-app releases every Wednesday: staging → master, semantic-release commits
# "chore(release): x.y.z" on master, then master is merged back into staging.
# Until that merge-back lands, master has commits staging lacks; merging into
# staging in that window breaks the version and CHANGELOG.
MERGE_BACK_PENDING=0
RELEASE_DIR=$("$STATE" repo "$RELEASE_REPO" 2>/dev/null | cut -d' ' -f1)
if [ -n "$RELEASE_REPO" ]; then
  git -C "$RELEASE_DIR" fetch -q origin master staging 2>/dev/null
  MERGE_BACK_PENDING=$(git -C "$RELEASE_DIR" rev-list --count origin/staging..origin/master 2>/dev/null || echo "?")
fi
in_days() { date -v+"$1"d +%F 2>/dev/null || date -d "+$1 days" +%F; }
NEXT_WED=$(in_days "$(( (3 - $(date +%u) + 7) % 7 ))")
RELEASE_CTX="- $RELEASE_REPO ($RELEASE_SPACE_NOTE): release every Wednesday. Next release: $NEXT_WED. Cut-off for that release: the Tuesday before, 17:00.
- $RELEASE_REPO merge-back pending (master commits not in staging): $MERGE_BACK_PENDING (0 = clear; >0 = do not merge anything into staging)
$OTHER_RELEASE_NOTE"
[ -n "$RELEASE_REPO" ] || RELEASE_CTX="${OTHER_RELEASE_NOTE:-- no release cadence}"

spec_ready() { grep -qx 'status: ready' "$SPECS/$1.md" 2>/dev/null; }
READY_SPECS=$(grep -lx 'status: ready' "$SPECS"/*.md 2>/dev/null | xargs -n1 basename 2>/dev/null | sed 's/\.md$//')

save_cards() {
  local cards="$LOOP_DIR/state/cards" new
  new=$(printf '%s\n' "$OUT" | sed -n 's/^CARD: *//p')
  [ -n "$new" ] || return 0
  if [ -n "${ONLY_TASK:-}" ]; then
    new=$(grep -v "^$ONLY_TASK|" "$cards" 2>/dev/null; printf '%s\n' "$new" | grep "^$ONLY_TASK|")
  fi
  printf '%s\n' "$new" > "$cards.tmp" && mv "$cards.tmp" "$cards"
}
save_round() {
  printf '%s\n' "at=$TODAY $NOW" "wip=$WIP" "wip_cap=$WIP_CAP" "merge_back=$MERGE_BACK_PENDING" \
    "release_repo=$RELEASE_REPO" "max_workers=$MAX_WORKERS" "max_designers=$MAX_DESIGNERS" \
    "wip_unknown=$(tr '\n' ' ' < "$WIP_UNKNOWN")" > "$LOOP_DIR/state/round"
}
tell_waits() {
  local waits asked others
  waits=$("$LOOP_DIR/bin/loop-why" --changed 2>&1) || { log "## $NOW loop-why FAILED: $waits" ""; return; }
  [ -n "$waits" ] || return 0
  log "## $NOW waits for the owner" "" "$waits" ""
  asked=$(printf '%s\n' "$waits" | grep -F ' มีคำถามค้างในการ์ด |' | cut -d' ' -f1 | paste -sd, - | sed 's/,/, /g')
  others=$(printf '%s\n' "$waits" | grep -vF ' มีคำถามค้างในการ์ด |' | cut -d'|' -f1 | head -n 3 | paste -sd, -)
  [ -z "$others" ] || notify "$others"
  [ -z "$asked" ] || notify "มีคำถามค้างในการ์ด: $asked"
}
prune_sync_blocked

OUT=$(cd "$LOOP_DIR" && claude -p "/jk-loop:triage

Only task: ${ONLY_TASK:-(all)}

Worker slots: $((SLOTS + HELPER_FREE))

Release context:
$RELEASE_CTX

Handled tickets (do not pick):
${HANDLED:-(none)}

Ready specs (only these may be picked):
${READY_SPECS:-(none)}

Merge-rota WIP: $WIP_LINE

Epic branches whose sync with develop is running or has conflicts (<repo> <epic key> <epic branch>; pick no task of that repo under that epic):
$(cat "$SYNC_BLOCKED" 2>/dev/null || echo "(none)")

Merged by the merge rota since the last round (move each from Done back to the space's After merge status):
${ROTA_MERGED:-(none)}

Merged cards whose Epic branch has reached the base (Board drift rule 1 leaves them):
${LANDED:-(none)}

Designer slots: $MAX_DESIGNERS per space$(designer_overrides)
Spaces with no free Designer slot: ${FULL_SPACES:-(none)}

Designs (do not send to design again unless the status is redo; checking = a design-check session has it):
${DESIGNS:-(none)}

Previous report:
$PREV" \
  --model sonnet --effort medium \
  --permission-mode default \
  --max-turns 80 \
  --allowedTools "Skill" "Read" "Grep" "Glob" "${WORKSPACE_READ[@]}" \
    "mcp__${WORKSPACE_MCP}__update_task" "mcp__${WORKSPACE_MCP}__add_comment" "mcp__${WORKSPACE_MCP}__transition_task" \
  --disallowedTools "Edit" "Write" "NotebookEdit" "Bash" "Agent" \
    "mcp__${WORKSPACE_MCP}__start_work" \
    "mcp__${WORKSPACE_MCP}__finish_work" "mcp__${WORKSPACE_MCP}__update_work_state" \
    "mcp__${WORKSPACE_MCP}__add_task_link" "${WORKSPACE_DENY[@]}" "${DENY_COMMON[@]}" 2>&1)
STATUS=$?

# The model sometimes prints a preamble line, so locate the first NOTIFY: line.
NLINE=$(printf '%s\n' "$OUT" | grep -n -m1 '^NOTIFY:' | cut -d: -f1)
if [ $STATUS -ne 0 ] || [ -z "$NLINE" ]; then
  DID=1
  log "## $NOW triage FAILED (exit $STATUS)" "" "$OUT" ""
  notify "triage พัง ดู logs/$TODAY.md"
  exit 1
fi

rm -f "$ROTA_MERGED_FILE"
MSG=$(field "$OUT" NOTIFY)
PICKS=$(printf '%s\n' "$OUT" | grep '^PICK:' | sed 's/^PICK: *//' | grep -v '^none$')
DESIGN_PICKS=$(printf '%s\n' "$OUT" | grep '^DESIGN:' | sed 's/^DESIGN: *//' | grep -v '^none$')
CLOSED=$(printf '%s\n' "$OUT" | grep '^CLOSED:' | sed 's/^CLOSED: *//' | grep -v '^none$' | tr '\n' ' ')
if [ -n "${ONLY_TASK:-}" ]; then
  PICKS=$(printf '%s\n' "$PICKS" | grep "^$ONLY_TASK ")
  DESIGN_PICKS=$(printf '%s\n' "$DESIGN_PICKS" | grep "^$ONLY_TASK ")
fi
REPORT=$(printf '%s\n' "$OUT" | tail -n +$((NLINE + 1)) | grep -v -e '^PICK:' -e '^DESIGN:' -e '^CLOSED:' -e '^CARD:')
printf '%s\n' "$REPORT" > "$LAST"
save_cards
save_round
log "## $NOW triage" "" "PICK: ${PICKS:-none}" "WORKERS: $WORKING working · $SLOTS free of $MAX_WORKERS" \
  "DESIGN: ${DESIGN_PICKS:-none}" "DESIGNERS: $DESIGNING designing · $MAX_DESIGNERS per space$(designer_overrides) · full: ${FULL_SPACES:-none}" \
  "RELEASE: ${RELEASE_REPO:+$RELEASE_REPO next $NEXT_WED · merge-back pending commits: $MERGE_BACK_PENDING}" "$REPORT" ""
[ "$MSG" != "none" ] && { DID=1; notify "$MSG"; }
if [ -n "${CLOSED// /}" ]; then
  CLEANED=$("$LOOP_DIR/bin/loop-clean" archive $CLOSED 2>&1)
  [ -n "$CLEANED" ] && { DID=1; log "## $NOW cleanup (closed outside the Loop)" "" "$CLEANED" ""; }
fi

# ---------- Workers ----------
[ "${TRIAGE_ONLY:-0}" = "1" ] && exit 0
[ -z "$PICKS" ] && [ -z "$DESIGN_PICKS" ] && { tell_waits; exit 0; }

STARTED=0
while read -r TASK REPO RISK EXTRAS; do
  [ -z "$TASK" ] && continue
  if BLOCKER=$(blocker_unfinished "$(pick_value "$EXTRAS" after)" "$(pick_value "$EXTRAS" epic)"); then
    log "## $NOW worker skipped — $TASK: its blocker $BLOCKER is not merged"
    continue
  fi
  spec_ready "$TASK" || { log "## $NOW worker skipped — $TASK: no ready spec in $SPECS"; continue; }
  if [ "$STARTED" -lt "$SLOTS" ]; then HERE=1; else HERE=0; fi
  [ "$HERE" = 1 ] || [ "$HELPER_FREE" -gt 0 ] || { log "## $NOW worker skipped — $TASK: no free Worker slot"; continue; }
  if grep -qxF "$REPO" "$WIP_UNKNOWN"; then
    log "## $NOW worker skipped — $TASK: the open MRs of $REPO are unknown (glab gave no answer)"
    notify "อ่าน MR ของ $REPO ไม่ได้ $TASK จึงรอ"
    continue
  fi
  if ! WHY=$("$LOOP_DIR/bin/loop-epic" ensure "$REPO" "$(pick_value "$EXTRAS" epic)" "$(pick_value "$EXTRAS" epic-name)" 2>&1); then
    DID=1
    log "## $NOW worker skipped — $TASK: ${WHY#loop-epic: }"
    notify "$TASK ยังไม่มี Epic branch"
    continue
  fi
  case "$WHY" in created*) DID=1; log "## $NOW Epic branch — $TASK: $WHY" ;; esac
  if is_rota_repo "$REPO"; then
    read -r _ REPO_BASE < <("$STATE" repo "$REPO")
    PICK_BASE=$("$STATE" base "$REPO" "$(pick_value "$EXTRAS" epic)")
    if [ -n "$WIP_CAP" ] && [ "$PICK_BASE" = "$REPO_BASE" ] && [ "$WIP" -ge "$WIP_CAP" ] && [ "$(pick_value "$EXTRAS" urgent)" != yes ]; then
      log "## $NOW worker skipped — $TASK: $WIP open MRs into $PICK_BASE reach the cap of $WIP_CAP"
      continue
    fi
  fi
  if [ "$HERE" = 0 ]; then
    if offer_to_helper "$TASK" "$REPO" "$RISK" "$(pick_value "$EXTRAS" epic)"; then
      is_rota_repo "$REPO" && [ "$PICK_BASE" = "$REPO_BASE" ] && WIP=$((WIP + 1))
    else
      log "## $NOW worker skipped — $TASK: no free Worker slot"
    fi
    continue
  fi
  "$STATE" get "$TASK" >/dev/null 2>&1 && KNOWN=1 || KNOWN=0
  start_worker "$TASK" "$REPO" "$RISK" "$(pick_value "$EXTRAS" epic)"
  "$STATE" get "$TASK" >/dev/null 2>&1 || continue
  STARTED=$((STARTED + 1))
  if [ "$KNOWN" = 0 ] && is_rota_repo "$REPO" && [ "$("$STATE" get "$TASK" status 2>/dev/null)" = working ] \
    && [ "$("$STATE" target "$TASK")" = "$REPO_BASE" ]; then
    WIP=$((WIP + 1))
  fi
done <<< "$PICKS"
if [ "$NEW_SYNC_BLOCK" = 1 ] && [ "$STARTED" -lt "$SLOTS" ] && full_run; then
  log "## $NOW a Worker slot is free because an Epic sync is running or has conflicts; the next run picks another task"
  touch "$AGAIN"
fi

while read -r TASK REPO RISK; do
  [ -z "$TASK" ] && continue
  [ "$(designing_in "$(space_of "$TASK")")" -ge "$(max_designers_in "$(space_of "$TASK")")" ] && { log "## $NOW designer skipped — $TASK: no free Designer slot in $(space_of "$TASK")"; continue; }
  start_designer "$TASK" "$REPO" "$RISK"
  DESIGNING_KEYS=$("$SPEC" list designing | cut -d' ' -f1)
done <<< "$DESIGN_PICKS"
trim_idle_sessions
tell_waits
exit 0
}

main "$@"
exit
