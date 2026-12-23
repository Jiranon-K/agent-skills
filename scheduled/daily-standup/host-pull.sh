#!/bin/bash
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

HERE="$(cd "$(dirname "$0")" && pwd)"
HOSTS_FILE="${STANDUP_HOSTS_FILE:-$HERE/hosts}"
HOSTS_DIR="${STANDUP_OUT_DIR:-$HOME/Documents/work/standups}/hosts"
SSH_BIN="${STANDUP_SSH:-ssh}"
SSH_OPTIONS="-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=3"
KEEP_DAYS=14
REMOTE='export STANDUP_REPO_ROOTS="${STANDUP_REPO_ROOTS:-$HOME/Home}"
scripts="$HOME/.claude/scheduled-tasks/daily-standup"
"$scripts/session-digest.sh" --sweep && mkdir -p "$HOME/Documents/work/standups/sessions" && "$scripts/card-digest.sh"'

usage() {
  cat >&2 <<'USAGE'
host-pull brings the standup evidence of the other machines to this one, over SSH.

  host-pull.sh                        pull every machine in the hosts file
  host-pull.sh --if-older <minutes>   pull only the machines whose last pull is older
  host-pull.sh --since <name> <since> the time a report must start from for that machine
  host-pull.sh --covered <since>      after a finished report: remember what it covered

The hosts file holds "<name> <ssh target>" per line. Exit 1 when a machine did not answer.
USAGE
  exit 2
}

machines() { [ -f "$HOSTS_FILE" ] && awk '!/^#/ && NF >= 2 { print $1, $2 }' "$HOSTS_FILE"; }
days_ago() { date -v-"$1"d "+%Y-%m-%d 00:00" 2>/dev/null || date -d "$1 days ago" "+%Y-%m-%d 00:00"; }
is_fresh() { [ -f "$1" ] && [ -z "$(find "$1" -maxdepth 0 -mmin +"$2")" ]; }

pull() {
  local name="$1" target="$2" dir="$HOSTS_DIR/$1" started
  mkdir -p "$dir/sessions"
  started="$(date "+%Y-%m-%d %H:%M")"
  if "$SSH_BIN" $SSH_OPTIONS "$target" "$REMOTE \"$(days_ago "$KEEP_DAYS")\" --events" < /dev/null > "$dir/events.new.$$" 2> "$dir/error" \
    && rsync -a -e "$SSH_BIN $SSH_OPTIONS" --exclude '.seen' --exclude '.tmp.*' "$target:Documents/work/standups/sessions/" "$dir/sessions/" 2>> "$dir/error"; then
    mv "$dir/events.new.$$" "$dir/events.tsv"
    echo "$started" > "$dir/pulled"
    rm -f "$dir/error"
    return 0
  fi
  rm -f "$dir/events.new.$$"
  echo "host-pull: $name gave no evidence: $(tail -n 1 "$dir/error" 2>/dev/null)" >&2
  return 1
}

pull_all() {
  local limit="$1" name target status=0
  while read -r name target; do
    [ -n "$limit" ] && is_fresh "$HOSTS_DIR/$name/pulled" "$limit" && continue
    pull "$name" "$target" || status=1
  done < <(machines)
  return "$status"
}

since_of() {
  local covered="$HOSTS_DIR/$1/covered" since="$2" day begun until start
  if [ -f "$covered" ]; then
    IFS=$'\t' read -r day begun until < "$covered"
    start="$until"
    [ "$day" = "$(date +%Y-%m-%d)" ] && start="$begun"
    [[ "$start" < "$since" ]] && since="$start"
  fi
  echo "$since"
}

mark_covered() {
  local name dir begun
  while read -r name _; do
    dir="$HOSTS_DIR/$name"
    [ -f "$dir/pulled" ] || continue
    begun="$(since_of "$name" "$1")"
    printf '%s\t%s\t%s\n' "$(date +%Y-%m-%d)" "$begun" "$(cat "$dir/pulled")" > "$dir/covered"
  done < <(machines)
}

case "${1:-}" in
  "") pull_all "" ;;
  --if-older) [ $# -eq 2 ] || usage; pull_all "$2" ;;
  --since) [ $# -eq 3 ] || usage; since_of "$2" "$3" ;;
  --covered) [ $# -eq 2 ] || usage; mark_covered "$2" ;;
  *) usage ;;
esac
