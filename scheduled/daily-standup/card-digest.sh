#!/bin/bash
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

usage() {
  echo "usage: $(basename "$0") \"YYYY-MM-DD HH:MM\" [--no-fetch | --events]" >&2
  exit 2
}

SINCE="${1:-}"
[[ "$SINCE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}$ ]] || usage
FETCH=yes
EVENTS_ONLY=no
case "${2:-}" in
  "") ;;
  --no-fetch) FETCH=no ;;
  --events) FETCH=no EVENTS_ONLY=yes ;;
  *) usage ;;
esac

ROOTS="${STANDUP_REPO_ROOTS:-$HOME/Projects}"
OUT_ROOT="${STANDUP_OUT_DIR:-$HOME/Documents/work/standups}"
LOOP_DIR="${LOOP_DIR:-$HOME/loop}"
MR_LABEL="${STANDUP_MR_LABEL:-}"
HOST_MAP="${STANDUP_GITLAB_HOSTS:-}"
HOST_PULL="$(cd "$(dirname "$0")" && pwd)/host-pull.sh"
HOSTS_DIR="$OUT_ROOT/hosts"
KEY_RE='[A-Z][A-Z0-9]+-[0-9]+'
NOISE_RE='^(UTF|SHA|ISO|RFC|CVE|HTTP|HTTPS|TLS|AES|RSA|GPT|UUID|TCP|UDP|E2E|PR|MR|ES|EC|CI|CD|TZ|UTC|GMT)-'

EVENTS="$(mktemp)"
NOCARD="$(mktemp)"
MENTIONED="$(mktemp)"
MACHINES="$(mktemp)"
LOOSE="$(mktemp)"
trap 'rm -f "$EVENTS" "$NOCARD" "$MENTIONED" "$LOOSE" "$MACHINES"' EXIT

warn() { echo "card-digest: $*" >&2; }

emit() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$EVENTS"; }

keys_in() { grep -oE "$KEY_RE" <<< "$1" | grep -vE "$NOISE_RE" | sort -u; }

keys_in_any_case() { keys_in "$(tr '[:lower:]' '[:upper:]' <<< "$1")"; }

changed_since() { [ -n "$(find "$1" -maxdepth 0 -newermt "$SINCE" 2>/dev/null)" ]; }

mtime_of() { date -r "$1" "+%Y-%m-%d %H:%M"; }

since_iso() {
  date -j -f "%Y-%m-%d %H:%M" "$SINCE" "+%Y-%m-%dT%H:%M:00%z" 2>/dev/null || date -d "$SINCE" "+%Y-%m-%dT%H:%M:00%z"
}

utc_to_local() {
  local stamp="${1%%.*}"
  date -j -u -f "%Y-%m-%dT%H:%M:%S" "${stamp%Z}" +%s 2>/dev/null | xargs -I{} date -r {} "+%Y-%m-%d %H:%M" 2>/dev/null \
    || date -d "$1" "+%Y-%m-%d %H:%M"
}

loop_events() {
  [ -d "$LOOP_DIR" ] || return 0
  local path key state
  for path in "$LOOP_DIR"/designs/*; do
    [ -e "$path" ] && changed_since "$path" || continue
    emit "$(basename "$path")" "$(mtime_of "$path")" design "design package written or revised"
  done
  for path in "$LOOP_DIR"/specs/*.md; do
    [ -e "$path" ] && changed_since "$path" || continue
    emit "$(basename "$path" .md)" "$(mtime_of "$path")" spec "spec approved for a Worker"
  done
  for path in "$LOOP_DIR"/state/tickets/*; do
    [ -f "$path" ] && changed_since "$path" || continue
    key="$(basename "$path")"
    state="$(grep -E '^(status|repo|verdict)=' "$path" | tr '\n' ' ')"
    emit "$key" "$(mtime_of "$path")" loop "${state% }"
  done
}

repo_list() {
  local root
  for root in $ROOTS; do
    find "$root" -maxdepth 4 -name .git -prune 2>/dev/null | sed 's|/\.git$||'
  done
  [ -f "$LOOP_DIR/repos" ] && awk '!/^#/ && NF > 1 { print $2 }' "$LOOP_DIR/repos"
}

unique_repos() {
  local repo common
  repo_list | sort -u | while IFS= read -r repo; do
    [ -d "$repo" ] || continue
    common="$(cd "$repo" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd)" || continue
    printf '%s\t%s\n' "$common" "$repo"
  done | sort -u -k1,1 | cut -f2
}

fetch_all() {
  local repo
  while IFS= read -r repo; do
    GIT_TERMINAL_PROMPT=0 git -C "$repo" fetch -q --all --prune 2>/dev/null || warn "fetch failed: $repo" &
  done
  wait
}

commit_events() {
  local repo="$1" name email hash when subject parents key ref
  name="$(basename "$repo")"
  email="$(git -C "$repo" config user.email)"
  [ -n "$email" ] || { warn "no user.email: $repo"; return 0; }
  git -C "$repo" log --all --abbrev=10 --since="$SINCE" --date=format:"%Y-%m-%d %H:%M" \
    --format='%h%x09%ad%x09%ae%x09%ce%x09%p%x09%s' 2>/dev/null \
  | awk -F'\t' -v e="$email" '$3 == e || $4 == e' \
  | while IFS=$'\t' read -r hash when _ _ parents subject; do
      for key in $(keys_in_any_case "$subject"); do
        case "$parents" in
          *" "*) emit "$key" "$when" merge "$name $hash $subject" ;;
          *) emit "$key" "$when" commit "$name $hash $subject" ;;
        esac
      done
      [ -n "$(keys_in_any_case "$subject")" ] || printf '%s\t%s\t%s %s %s\n' "$hash" "$when" "$name" "$hash" "$subject" >> "$LOOSE"
    done
  git -C "$repo" for-each-ref --format='%(refname:short)' refs/heads refs/remotes 2>/dev/null \
  | while IFS= read -r ref; do
      for key in $(keys_in_any_case "$ref"); do
        git -C "$repo" log "$ref" --no-merges --since="$SINCE" --author="$email" --abbrev=10 \
          --date=format:"%Y-%m-%d %H:%M" --format='%h%x09%ad%x09%s' 2>/dev/null \
        | while IFS=$'\t' read -r hash when subject; do
            emit "$key" "$when" commit "$name $hash $subject"
          done
      done
    done
}

gitlab_target() {
  local url="$1" host path pair
  url="${url%.git}"
  case "$url" in
    ssh://*) url="${url#ssh://}"; url="${url#*@}"; host="${url%%/*}"; host="${host%%:*}"; path="${url#*/}" ;;
    *@*:*) url="${url#*@}"; host="${url%%:*}"; path="${url#*:}" ;;
    https://*) url="${url#https://}"; url="${url#*@}"; host="${url%%/*}"; path="${url#*/}" ;;
    *) return 1 ;;
  esac
  for pair in $HOST_MAP; do
    [ "${pair%%=*}" = "$host" ] && host="${pair#*=}"
  done
  printf '%s\t%s\n' "$host" "${path//\//%2F}"
}

mr_events() {
  local repo="$1" name target host project query iid state merged created source branch title key when what
  [ -n "$MR_LABEL" ] || return 0
  command -v glab > /dev/null || { warn "glab not found, MRs skipped"; return 0; }
  name="$(basename "$repo")"
  target="$(gitlab_target "$(git -C "$repo" remote get-url origin 2>/dev/null)")" || return 0
  host="${target%%$'\t'*}"
  project="${target#*$'\t'}"
  query="labels=$MR_LABEL&updated_after=$(since_iso | sed 's/+/%2B/')&state=all&per_page=100"
  glab api --hostname "$host" "projects/$project/merge_requests?$query" 2>/dev/null \
  | jq -r '.[] | [.iid, .state, (.merged_at // "-"), .created_at, .source_branch, .target_branch, .title] | @tsv' 2>/dev/null \
  | while IFS=$'\t' read -r iid state merged created source branch title; do
      if [ "$merged" != - ]; then when="$(utc_to_local "$merged")"; what="MR !$iid merged into $branch"
      else when="$(utc_to_local "$created")"; what="MR !$iid $state, targets $branch"
      fi
      for key in $(keys_in_any_case "$source $title"); do
        emit "$key" "$when" mr "$name $what: $title"
      done
    done
}

session_days() {
  local day="${1%% *}" today
  today="$(date +%Y-%m-%d)"
  while [[ ! "$day" > "$today" ]]; do
    echo "$day"
    day="$(date -j -v+1d -f "%Y-%m-%d" "$day" +%Y-%m-%d 2>/dev/null || date -d "$day + 1 day" +%Y-%m-%d)"
  done
}

session_events() {
  local dir="$1" since="$2" label="$3" day file cut body first last title prompt keys key
  for day in $(session_days "$since"); do
    cut="00:00"
    [ "$day" = "${since%% *}" ] && cut="${since#* }"
    for file in "$dir/$day"/*.md; do
      [ -f "$file" ] || continue
      body="$(awk -v cut="$cut" '/^### [0-9][0-9]:[0-9][0-9]/ { keep = ($2 >= cut) } keep' "$file")"
      grep -qE '^### [0-9:]+ User' <<< "$body" || continue
      first="$(grep -m1 -oE '^### [0-9:]+' <<< "$body" | cut -c5-)"
      last="$(grep -oE '^### [0-9:]+' <<< "$body" | tail -n1 | cut -c5-)"
      title="$(head -n1 "$file" | sed 's/^# //')"
      prompt="$(awk '/^### [0-9:]+ User/ { on = 1; next } /^### / { on = 0 } on' <<< "$body")"
      keys="$(keys_in "$title $(grep -m1 '^- Branch:' "$file" | tr '[:lower:]' '[:upper:]') $prompt")"
      keys_in "$body" | while IFS= read -r key; do
        grep -qx "$key" <<< "$keys" || printf '%s\n' "$key" >> "$MENTIONED"
      done
      if [ -z "$keys" ]; then
        printf -- '- %s %s–%s %s (%s)\n' "$day" "${first}" "${last}" "$title" "${label:+$label$day/}$(basename "$file")" >> "$NOCARD"
        continue
      fi
      for key in $keys; do
        emit "$key" "$day $first" session "$title (${first}–${last}, $label$day/$(basename "$file"))"
      done
    done
  done
}

host_events() {
  local dir="$1" since="$2" name
  name="$(basename "$dir")"
  [ -f "$dir/events.tsv" ] || return 0
  awk -F'\t' -v since="$since" -v name="$name" '
    $1 == "event" && $3 >= since { print $2 "\t" $3 "\t" $4 "\t" $5 ($4 == "commit" || $4 == "merge" ? "" : " [" name "]") }' "$dir/events.tsv" >> "$EVENTS"
  awk -F'\t' -v since="$since" '$1 == "loose" && $3 >= since { print $2 "\t" $3 "\t" $4 }' "$dir/events.tsv" >> "$LOOSE"
  session_events "$dir/sessions" "$since" "hosts/$name/sessions/"
}

other_machines() {
  local dir name since pulled state
  [ -d "$HOSTS_DIR" ] || return 0
  for dir in "$HOSTS_DIR"/*; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    since="$("$HOST_PULL" --since "$name" "$SINCE")"
    pulled="$(cat "$dir/pulled" 2>/dev/null)"
    state="up to date"
    [ -e "$dir/error" ] && state="NOT REACHED NOW, work after this time is missing"
    echo "- $name: evidence from $since, last pulled ${pulled:-never} ($state)" >> "$MACHINES"
    host_events "$dir" "$since"
  done
}

print_events() {
  sort -u "$EVENTS" | awk '{ print "event\t" $0 }'
  sort -t$'\t' -k1,1 -u "$LOOSE" | awk '{ print "loose\t" $0 }'
}

print_report() {
  echo "# Card activity since $SINCE"
  echo
  sort -t$'\t' -k1,1 -k2,2 -k3,3 -u "$EVENTS" | awk -F'\t' '
    $1 != key { if (key != "") print ""; key = $1; print "## " key }
    { print "- " $2 " " $3 ": " $4 }'
  if [ -s "$MACHINES" ]; then
    echo
    echo "## Other machines"
    cat "$MACHINES"
  fi
  echo
  echo "## Sessions with no card"
  if [ -s "$NOCARD" ]; then sort -u "$NOCARD"; else echo "- none"; fi
  echo
  echo "## Commits with no card"
  awk -F'\t' '$3 == "commit" || $3 == "merge" { split($4, words, " "); print words[2] }' "$EVENTS" | sort -u > "$NOCARD"
  sort -t$'\t' -k1,1 -u "$LOOSE" | grep -v -F -f "$NOCARD" | awk -F'\t' '{ print "- " $2 " " $3 }' | sort > "$MENTIONED.loose"
  if [ -s "$MENTIONED.loose" ]; then cat "$MENTIONED.loose"; else echo "- none"; fi
  rm -f "$MENTIONED.loose"
  echo
  echo "## Cards only mentioned inside other sessions"
  cut -f1 "$EVENTS" | sort -u > "$NOCARD"
  sort -u "$MENTIONED" | comm -23 - "$NOCARD" | tr '\n' ' '
  echo
}

loop_events
REPOS="$(unique_repos)"
[ "$FETCH" = yes ] && fetch_all <<< "$REPOS"
while IFS= read -r repo; do
  [ -n "$repo" ] || continue
  commit_events "$repo"
  [ "$EVENTS_ONLY" = yes ] || mr_events "$repo"
done <<< "$REPOS"
if [ "$EVENTS_ONLY" = yes ]; then print_events; exit 0; fi
session_events "$OUT_ROOT/sessions" "$SINCE" ""
other_machines
print_report
