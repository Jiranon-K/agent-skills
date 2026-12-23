TABS="$LOOP_DIR/state/terminals"

titles_work() { true; }
can_close_tab() { true; }
can_kill_terminal() { true; }
can_hide_gui() { false; }
dead_tabs() { echo 0; }
refuse_to_run() { false; }
reuse_pid() {
  local meta
  for meta in "$TABS"/*/pid; do printf '%s' "$1" > "$meta"; done
}
recorded() { cat "$TABS"/*/meta 2>/dev/null | cut -f1 | grep -cxF -- "$1"; }

ghostty_do() { timeout 25 osascript -e "tell application \"Ghostty\" to $1" 2>/dev/null; }
orca_cli() { "${LOOP_ORCA:-/Applications/Orca.app/Contents/Resources/bin/orca}" "$@"; }

case "$BACKEND" in
  pty)
    shows() { grep -qF -- "$1" "$TABS/pty/$2.title" 2>/dev/null; }
    dead_tabs() {
      local shown count=0
      for shown in "$TABS"/pty/*.shown; do [ -e "$shown" ] && ! running "$(basename "$shown" .shown)" && count=$((count + 1)); done
      echo "$count"
    }
    close_tab() { touch "$TABS/pty/$1.close"; }
    kill_terminal() { kill -9 "$(cat "$TABS/pty/server")"; }
    quit_terminal() { kill_terminal; }
    can_hide_gui() { true; }
    hide_gui() { touch "$TABS/pty/no-gui"; }
    show_gui() { rm -f "$TABS/pty/no-gui"; }
    decoy() { sleep 300 > /dev/null 2>&1 & echo $! > "$TMP/decoy.pid"; }
    ;;
  kitty)
    kitten_() { kitten @ --to "unix:$TABS/kitty" "$@"; }
    kitty_pid() { pgrep -f "listen-on unix:$TABS/kitty" | head -n 1; }
    shows() { kitten_ ls | python3 -I -c 'import json, sys
tabs = [t for o in json.load(sys.stdin) for t in o["tabs"]]
sys.exit(0 if any(sys.argv[1] in t["title"] and any(w["pid"] == int(sys.argv[2]) for w in t["windows"]) for t in tabs) else 1)' "$1" "$2"; }
    close_tab() { kitten_ close-window --match "pid:$1"; }
    kill_terminal() { kill -9 "$(kitty_pid)"; }
    quit_terminal() { kill_terminal; }
    can_hide_gui() { [ "$(uname -s)" = Linux ]; }
    hide_gui() { kill_terminal; HIDDEN="${WAYLAND_DISPLAY:-}"; unset WAYLAND_DISPLAY DISPLAY; }
    show_gui() { export WAYLAND_DISPLAY="$HIDDEN"; }
    decoy() { kitten_ launch --type=tab --keep-focus bash -c "echo \$\$ > '$TMP/decoy.pid'; sleep 300" > /dev/null; sleep 1; }
    ;;
  ghostty)
    refuse_to_run() { pgrep -f "Ghostty.app/Contents/MacOS/ghostty" > /dev/null; }
    dead_tabs() { ghostty_do "count (every terminal whose pid is 0)"; }
    shows() { ghostty_do "get name of every terminal" | grep -qF -- "$1"; }
    close_tab() { ghostty_do "close (first terminal whose id is \"$(cat "$(dirname "$(grep -lx "$1" "$TABS"/*/pid)")/handle")\")"; }
    kill_terminal() { kill -9 "$(pgrep -f 'Ghostty.app/Contents/MacOS/ghostty' | head -n 1)"; sleep 1; }
    quit_terminal() { ghostty_do quit; }
    decoy() {
      ghostty_do "new window" > /dev/null; sleep 2
      ghostty_do "get pid of focused terminal of selected tab of front window" > "$TMP/decoy.pid"
    }
    ;;
  foot)
    titles_work() { false; }
    foot_of() { ps -o ppid= -p "$1" | tr -d ' '; }
    close_tab() { kill "$(foot_of "$1")"; }
    kill_terminal() { for name in "$A" "$B"; do kill -9 "$(foot_of "$(pid_of "$name")")"; done; }
    quit_terminal() { true; }
    can_hide_gui() { true; }
    hide_gui() { HIDDEN="$WAYLAND_DISPLAY"; unset WAYLAND_DISPLAY; }
    show_gui() { export WAYLAND_DISPLAY="$HIDDEN"; }
    decoy() { foot bash -c "echo \$\$ > '$TMP/decoy.pid'; sleep 300" > /dev/null 2>&1 & sleep 2; }
    ;;
  tmux)
    tmux_do() { tmux -u -S "$TABS/tmux" "$@"; }
    window_of() { tmux_do list-panes -a -F '#{pane_pid} #{window_id}' | awk -v pid="$1" '$1 == pid { print $2 }'; }
    shows() { tmux_do list-windows -a -F '#{window_name}' | grep -qF -- "$1"; }
    close_tab() { tmux_do kill-window -t "$(window_of "$1")"; }
    kill_terminal() { kill -9 "$(tmux_do display-message -p '#{pid}')"; }
    quit_terminal() { tmux_do kill-server; }
    decoy() { tmux_do new-window -d -t loop: bash -c "echo \$\$ > '$TMP/decoy.pid'; sleep 300"; sleep 1; }
    ;;
  orca)
    unset LOOP_TERMINAL
    can_kill_terminal() { false; }
    shows() { orca_cli terminal list --json | grep -qF -- "$1"; }
    close_tab() {
      local pane
      pane=$(awk -F '\t' -v name="$B" '$3 == name { pane = $2 } END { print pane }' "$LOOP_DIR/state/orca-terminals.tsv")
      orca_cli terminal close --tab --json --terminal "$(orca_cli terminal list --json | python3 -I -c 'import json, sys
print(next(t["handle"] for t in json.load(sys.stdin)["result"]["terminals"] if t.get("tabId", "") + ":" + t.get("leafId", "") == sys.argv[1]))' "$pane")" > /dev/null
    }
    quit_terminal() {
      local folder
      for folder in a b c; do "$DOOR" close "$SPACE/$folder"; done
      orca_cli terminal close --tab --json --terminal "$(python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1]))["result"]["terminal"]["handle"])' "$TMP/decoy.json")"
    }
    decoy() {
      orca_cli terminal create --worktree "path:$HOME/Home" --title decoy --command "bash -c 'echo \$\$ > $TMP/decoy.pid; exec sleep 300'" --json > "$TMP/decoy.json"
      sleep 4
    }
    ;;
esac
