#!/usr/bin/env bash
# Install this repo into the Claude Code setup of a Mac, Linux or WSL machine. bash 3.2 compatible.
#
# Generic skills are symlinked, so `git pull` updates them. Everything that
# holds your own setup (claude/, loop/, scheduled/, plugins/jk-loop/) is a template:
# it is copied only when missing and never overwritten, so fill in its
# placeholders after the first install.
#
# Usage:
#   ./scripts/install.sh --dry-run   # show what would change
#   ./scripts/install.sh             # install; skip anything already in place
#   ./scripts/install.sh --force     # replace existing generic skills (moved to ~/.claude/backups/)
set -eu
cd "$(dirname "$0")/.."
REPO="$(pwd)"
BACKUP="$HOME/.claude/backups/agent-skills-$(date +%Y%m%d-%H%M%S)"

dry=0
force=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    --force)   force=1 ;;
    -h|--help) sed -n 2,12p "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

link() {
  local src="$REPO/$1" dest="$2"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "ok      $dest"
    return
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    if [ "$force" -eq 0 ]; then
      echo "skip    $dest (exists; use --force)"
      return
    fi
    echo "replace $dest"
    # Outside ~/.claude/skills: a backup left there would load as a duplicate skill.
    if [ "$dry" -eq 0 ]; then
      mkdir -p "$BACKUP$(dirname "$dest")"
      mv "$dest" "$BACKUP$dest"
    fi
  else
    echo "link    $dest"
  fi
  [ "$dry" -eq 1 ] && return
  mkdir -p "$(dirname "$dest")"
  ln -s "$src" "$dest"
}

copy_template() {
  local src="$REPO/$1" dest="$2"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    echo "keep    $dest"
    return
  fi
  echo "copy    $dest (template: fill in placeholders)"
  [ "$dry" -eq 1 ] && return
  mkdir -p "$(dirname "$dest")"
  cp -R "$src" "$dest"
}

for dir in skills/*/*/; do
  [ -f "$dir/SKILL.md" ] || continue
  link "${dir%/}" "$HOME/.claude/skills/$(basename "$dir")"
done

copy_template plugins/jk-loop "$HOME/.claude/skills/jk-loop"

for f in CLAUDE.md AGENTS.md statusline.sh; do
  copy_template "claude/$f" "$HOME/.claude/$f"
done
for f in claude/agents/*/*.md; do
  copy_template "$f" "$HOME/.claude/agents/$(basename "$f")"
done
for f in claude/rules/*.md; do
  copy_template "$f" "$HOME/.claude/rules/$(basename "$f")"
done

for dir in scheduled/*/; do
  copy_template "${dir%/}" "$HOME/.claude/scheduled-tasks/$(basename "$dir")"
done

link loop/bin/loop-run.sh "$HOME/loop/bin/loop-run.sh"
copy_template loop/config.example.sh "$HOME/loop/config.sh"
copy_template loop/repos.example "$HOME/loop/repos"
copy_template loop/epics.example "$HOME/loop/epics"
copy_template loop/test-sites.example "$HOME/loop/test-sites"
copy_template loop/workspace.example.md "$HOME/loop/workspace.md"
# loop-state holds no placeholders and is the protocol the runner and loop skills share: keep it current.
link loop/bin/loop-state "$HOME/loop/bin/loop-state"
# loop-heavy serializes heavy commands across parallel Workers.
link loop/bin/loop-heavy "$HOME/loop/bin/loop-heavy"
link loop/bin/loop-timing "$HOME/loop/bin/loop-timing"
link loop/bin/loop-e2e "$HOME/loop/bin/loop-e2e"
# loop-push is the only way a Worker pushes: current feature branch, no refspec, no force.
link loop/bin/loop-push "$HOME/loop/bin/loop-push"
link loop/bin/loop-mr "$HOME/loop/bin/loop-mr"
link loop/bin/loop-precheck "$HOME/loop/bin/loop-precheck"
link loop/bin/loop-merge "$HOME/loop/bin/loop-merge"
link loop/bin/loop-duty "$HOME/loop/bin/loop-duty"
link loop/bin/loop-epic "$HOME/loop/bin/loop-epic"
link loop/bin/loop-sync-epic "$HOME/loop/bin/loop-sync-epic"
link loop/bin/loop-sync-base "$HOME/loop/bin/loop-sync-base"
link loop/bin/loop-waits "$HOME/loop/bin/loop-waits"
link loop/bin/loop-escape "$HOME/loop/bin/loop-escape"
link loop/bin/loop-merge-counter "$HOME/loop/bin/loop-merge-counter"
link loop/bin/loop-verdict "$HOME/loop/bin/loop-verdict"
link loop/bin/loop-watch "$HOME/loop/bin/loop-watch"
link loop/bin/loop-queue "$HOME/loop/bin/loop-queue"
link loop/bin/loop-stalled "$HOME/loop/bin/loop-stalled"
link loop/bin/loop-why "$HOME/loop/bin/loop-why"
link loop/bin/loop-upload "$HOME/loop/bin/loop-upload"
link loop/bin/loop-login "$HOME/loop/bin/loop-login"
link loop/bin/loop-mcp-browser "$HOME/loop/bin/loop-mcp-browser"
link loop/bin/loop-scrub "$HOME/loop/bin/loop-scrub"
link loop/bin/loop-preview "$HOME/loop/bin/loop-preview"
# loop-next: a Worker starts the next run when its task ends.
link loop/bin/loop-next "$HOME/loop/bin/loop-next"
link loop/bin/loop-app "$HOME/loop/bin/loop-app"
link loop/terminal/app-guard "$HOME/.claude/hooks/loop-app-guard"
link loop/bin/loop-spec "$HOME/loop/bin/loop-spec"
link loop/bin/loop-ask "$HOME/loop/bin/loop-ask"
link loop/bin/loop-clean "$HOME/loop/bin/loop-clean"
link loop/bin/loop-env-example "$HOME/loop/bin/loop-env-example"
link loop/bin/loop-orca "$HOME/loop/bin/loop-orca"
# loop-claim and loop-remote share approved cards with a second machine; without LOOP_CLAIM_REMOTE they do nothing.
link loop/bin/loop-claim "$HOME/loop/bin/loop-claim"
link loop/bin/loop-remote "$HOME/loop/bin/loop-remote"
link loop/bin/loop-doctor "$HOME/loop/bin/loop-doctor"
link loop/bin/loop-learn "$HOME/loop/bin/loop-learn"

# SessionStart hook and loop-run.sh call it; it reads each repo's own .worktreelinks.
link scripts/wt-setup "$HOME/.claude/hooks/wt-setup"
# SessionStart hook: removes worktrees whose branch was merged (never main/master/staging/develop).
link scripts/wt-prune "$HOME/.claude/hooks/wt-prune"
link scripts/trust-folders "$HOME/.claude/hooks/trust-folders"

add_mcp() {
  local name="$1"
  shift
  if claude mcp get "$name" >/dev/null 2>&1; then
    echo "ok      mcp $name"
    return
  fi
  [ "$dry" -eq 1 ] && { echo "would   claude mcp add -s user $name"; return; }
  claude mcp add -s user "$name" -- "$HOME/loop/bin/loop-mcp-browser" serve "$@" && echo "added   mcp $name"
}
add_mcp playwright
add_mcp playwright-window --window

if command -v bru >/dev/null 2>&1; then
  echo "ok      bru"
elif [ "$dry" -eq 1 ]; then
  echo "would   npm install -g @usebruno/cli"
else
  npm install -g @usebruno/cli && echo "added   bru"
fi


[ "$dry" -eq 1 ] && echo "(dry run: nothing changed)"
exit 0
