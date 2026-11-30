#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
COPY=$(mktemp -d)
trap 'rm -rf "$COPY"' EXIT
SURVIVED=0

mutant() {
  local label="$1" file="$2" from="$3" to="$4" caught
  rm -rf "$COPY/loop"
  cp -R "$REPO/loop" "$COPY/loop"
  python3 -I - "$COPY/$file" "$from" "$to" <<'PY' || { echo "BROKEN   $label: the text to change is not in $file"; SURVIVED=$((SURVIVED + 1)); return; }
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
sys.exit(1) if old not in text else open(path, "w").write(text.replace(old, new))
PY
  CONTRACT_STOP_AT_FIRST=1 bash "$COPY/loop/test/session-contract.sh" pty > "$COPY/out" 2>&1 && caught="" || caught=$(grep -m 1 FAIL "$COPY/out")
  if [ -n "$caught" ]; then echo "caught   $label  <- ${caught#FAIL }"; return; fi
  echo "SURVIVED $label"
  SURVIVED=$((SURVIVED + 1))
}

mutant "close stops every session" loop/terminal/session 'for id in $(records_in "$1"); do stop' 'for id in $(records); do stop'
mutant "close stops nothing" loop/terminal/session 'for id in $(records_in "$1"); do stop "$id"; done' 'for id in $(records_in "$1"); do forget "$id"; done'
mutant "close gives no time to clean up" loop/terminal/session 'kill -TERM "$pid"' 'kill -KILL "$pid"'
mutant "close forgets nothing" loop/terminal/session '  forget "$id"
}

cmd_close' '}

cmd_close'
mutant "alive is always yes" loop/bin/loop-orca '  [ -n "$times" ] || return 1' '  [ -n "$times" ] || { echo 1; return 0; }'
mutant "alive is always no" loop/terminal/status.py '    if newest is None:
        return 1' '    if True:
        return 1'
mutant "a record counts as a running session" loop/terminal/session 'runs() {' 'runs() { return 0; }
unused() {'
mutant "a reused process id counts" loop/terminal/session '  [ "$(started_at "$pid")" = "$(cat "$TABS/$1/started" 2>/dev/null)" ] && ' '  '
mutant "a zombie counts" loop/terminal/session '$1 !~ /^Z/' '1'
mutant "a second copy may open" loop/terminal/session "&& die \"'\$name' already runs\"" '&& true'
mutant "a folder matches by its start" loop/terminal/status.py 'row["folder"] == arguments[0]]' 'arguments[0].startswith(row["folder"])]'
mutant "every session is working" loop/terminal/status.py '"idle": "done", "waiting": "waiting"' '"idle": "working", "waiting": "working"'
mutant "waiting is read as done" loop/terminal/status.py '"waiting": "waiting"' '"waiting": "done"'
mutant "no answer reads as none" loop/terminal/status.py '            return 1
        if any' '            print("none")
            return 0
        if any'
mutant "the caller's environment leaks" loop/terminal/session '  env -i "${keep[@]}" "$@"' '  "$@"'
mutant "a mark goes to every tab" loop/terminal/session 'for id in $(records_in "$1"); do
    runs' 'for id in $(records); do
    runs'
mutant "a session outlives its tab" loop/test/contract/pty-terminal 'os.execv("/bin/bash", ["bash", script])' 'os.execv("/usr/bin/nohup", ["nohup", "/bin/bash", script])'
mutant "a launch with no screen succeeds" loop/terminal/session '|| { forget "$id"; die "$terminal could not open a tab in $folder: $handle"; }' '|| { forget "$id"; exit 0; }'
mutant "a switch to Orca hides open tabs" loop/bin/loop-orca 'uses_tabs() { [ "$TERMINAL" != orca ] ||' 'uses_tabs() { [ "$TERMINAL" != orca ] && '
mutant "an error is an empty board" loop/bin/loop-orca '  own=$("$TABS_OWNER" sessions) || exit 1' '  own=$("$TABS_OWNER" sessions)'
mutant "a half-open launch is forgotten" loop/terminal/session '[ -e '"'"'$dir/go'"'"' ] && break' 'break'
mutant "a session that stops at once is a launch" loop/terminal/session 'sleep 0.1; runs "$id" || return 1; done
  runs "$id" && return 0' 'sleep 0.1; done
  return 0'
mutant "dead tabs stay" loop/terminal/session '  close_tab "$id"
  forget "$id"
}

cmd_close' '  forget "$id"
}

cmd_close'
mutant "a lock holds for ever" loop/terminal/session 'kill -0 "$owner" 2>/dev/null || rm -f "$1"' ':'
mutant "the owner's shell settings are skipped" loop/terminal/session '-lic' '-c'
mutant "the update time stands still" loop/terminal/status.py 'told_change(row["pid"]) or seen_change(tabs, row["pid"], row["state"])' '1700000000000'
mutant "a stuck start is called working" loop/terminal/status.py '"waiting" if now() - launched' '"working" if now() - launched'

[ "$SURVIVED" -eq 0 ] && echo "every mutant was caught" || echo "$SURVIVED not caught"
[ "$SURVIVED" -eq 0 ]
