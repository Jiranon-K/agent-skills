#!/bin/bash
set -u
cd "$(dirname "$0")/../.."
REPO="$(pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" LOOP_DIR="$TMP/home/loop" LOOP_ORCA="$TMP/home/.local/bin/orca-ide" LOOP_KERNEL="Linux 6.8.0-generic"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL ORCA_CLI_COMMAND LOOP_ORCA_WORKSPACE LOOP_SOURCE
BIN="$HOME/.local/bin"
CLAUDE="$HOME/.claude"
export PATH="$BIN:$PATH"
DOCTOR="$REPO/loop/bin/loop-doctor"

PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
eq()   { [ "$2" = "$3" ] && ok || fail "$1: expected '$3', got '$2'"; }
has()  { case "$2" in *"$3"*) ok ;; *) fail "$1: '$3' not in: $2" ;; esac; }
lacks() { case "$2" in *"$3"*) fail "$1: '$3' found in: $2" ;; *) ok ;; esac; }
code() { "$@" >/dev/null 2>&1; echo $?; }
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }
replace() { sed "$2" "$1" > "$1.new" && mv "$1.new" "$1"; }

mkdir -p "$BIN" "$LOOP_DIR" "$CLAUDE"
fake claude 'exit 0'
fake glab '[ "$4" = git.acme.test ]'
fake orca-ide 'case "$1" in
  status) echo "{\"ok\": true, \"result\": {\"runtime\": {\"reachable\": true}}}" ;;
  repo) echo "{\"ok\": true, \"result\": {\"repos\": [{\"path\": \"$HOME/Home\"}]}}" ;;
esac'

eq "a wrong phase" "$(code "$DOCTOR" everything)" 2
eq "an empty machine needs work" "$(code "$DOCTOR")" 1
out=$("$DOCTOR")
has "no scripts yet" "$out" "need install scripts: missing: loop-app loop-ask"
has "no config yet" "$out" "need config config: no $LOOP_DIR/config.sh"
eq "nothing was written" "$(find "$LOOP_DIR" -type f | wc -l | tr -d ' ')" 0

has "Linux" "$("$DOCTOR" machine)" "ok   machine system: linux"
has "WSL" "$(LOOP_KERNEL="Linux 5.15.0-microsoft-standard-WSL2" "$DOCTOR" machine)" "ok   machine system: wsl"
has "macOS" "$(LOOP_KERNEL="Darwin 25.0" "$DOCTOR" machine)" "ok   machine system: mac"
has "Windows itself" "$(LOOP_KERNEL="MINGW64_NT-10.0 3.4" "$DOCTOR" machine)" "need machine system: this is Windows itself"

"$REPO/scripts/install.sh" > /dev/null
out=$("$DOCTOR" install)
has "install.sh links the scripts" "$out" "ok   install scripts"
has "install.sh copies the skills" "$out" "ok   install skills"
has "install.sh copies the agents" "$out" "ok   install agents"
has "a hook without its settings entry" "$out" "opt  install hook-wt-setup"
has "settings.local.json is not ignored" "$out" "need install git-ignore"
has "pstack is needed" "$out" "need install plugin-pstack"
out=$("$DOCTOR" config)
has "the owner label" "$(LOOP_MR_LABELS= "$DOCTOR" config)" "ok   config owner-label"
has "template config" "$out" "need config config:"
has "template workspace" "$out" "need config workspace:"
has "template repos" "$out" "need config repos:"
has "template sites are optional" "$out" "opt  config test-sites:"
has "template skills" "$out" "need config skill-values: example values in: triage work review e2e"

git init -q --bare "$TMP/origin.git"
git init -q "$HOME/Home/shop"
git -C "$HOME/Home/shop" commit -q --allow-empty -m init
git -C "$HOME/Home/shop" branch -M develop
git -C "$HOME/Home/shop" remote add origin "$TMP/origin.git"
git -C "$HOME/Home/shop" push -q origin develop
git -C "$HOME/Home/shop" remote set-url origin ssh://git@git.acme.test:2222/acme/shop.git
printf '%s\n' "# <repo key> /Users/you/example" "shop $HOME/Home/shop develop repo:shop" > "$LOOP_DIR/repos"
printf '%s\n' 'WORKSPACE_MCP="acme-tracker"' 'RELEASE_REPO=""' 'LOOP_MR_LABELS="owner:ann,needs:human-verify"' 'LOOP_DEV_shop="SECRET=hunter2 npm run dev"' > "$LOOP_DIR/config.sh"
echo "# Tracker" > "$LOOP_DIR/workspace.md"
echo "shop-local localhost:3000 full" > "$LOOP_DIR/test-sites"
for skill in triage work review e2e; do replace "$CLAUDE/skills/jk-loop/skills/$skill/SKILL.md" 's/project-[ab]/acme/g; s/APP-39/SHOP-1/g; s/PB-217/SHOP-2/g; s/<APP name>/<SHOP name>/g'; done
mkdir -p "$CLAUDE/plugins/cache/cursor-plugins/pstack/1.0.0" "$CLAUDE/teams" "$HOME/Home/docs"
echo '{"hooks": {"SessionStart": ["~/.claude/hooks/wt-setup", "~/.claude/hooks/wt-prune", "~/.claude/hooks/trust-folders"]}}' > "$CLAUDE/settings.json"
echo '{"mcpServers": {"acme-tracker": {}}}' > "$HOME/.claude.json"
mkdir -p "$HOME/.config/git"
echo "**/.claude/settings.local.json" > "$HOME/.config/git/ignore"
touch "$CLAUDE/teams/acme.md" "$HOME/Home/docs/repo-map.md"

out=$("$DOCTOR")
eq "a machine that is set up" "$?" 0
lacks "nothing needed" "$out" "need "
lacks "no config value is printed" "$out" "hunter2"
has "the repo" "$out" "ok   config repo-shop: $HOME/Home/shop on develop"
has "the SSH host of the repo" "$out" "ok   accounts glab-git.acme.test: logged in"
has "a repo with no list of local files" "$out" "opt  config local-files-shop"
has "the tracker" "$out" "ok   accounts tracker"
has "the Orca workspace" "$out" "ok   orca workspace: $HOME/Home"

echo 'LOOP_GLAB_REPO_shop="gitlab.acme.test/acme/shop"' >> "$LOOP_DIR/config.sh"
has "LOOP_GLAB_REPO names the API host" "$("$DOCTOR" accounts)" "need accounts glab-gitlab.acme.test"
mkdir -p "$TMP/extra"
printf "#!/bin/bash\n" > "$TMP/extra/agy"
chmod +x "$TMP/extra/agy"
has "a tool off the runner's PATH" "$(PATH="$TMP/extra:$PATH" "$DOCTOR" machine)" "opt  machine agy: not on the runner's PATH"
echo "LOOP_PATH=$TMP/extra" >> "$LOOP_DIR/config.sh"
has "LOOP_PATH adds a folder" "$("$DOCTOR" machine)" "ok   machine agy: $TMP/extra/agy"
echo 'LOOP_MR_LABELS="needs:human-verify"' >> "$LOOP_DIR/config.sh"
has "no owner label" "$("$DOCTOR" config)" "need config owner-label"
echo 'RELEASE_REPO="gone"' >> "$LOOP_DIR/config.sh"
has "an unknown release repo" "$("$DOCTOR" config)" "need config release-repo: 'gone'"
echo "gone $HOME/Home/gone main repo:gone" >> "$LOOP_DIR/repos"
has "a repo with no checkout" "$("$DOCTOR" config)" "need config repo-gone: no git checkout"
echo '{}' > "$HOME/.claude.json"
echo '{"claudeAiMcpEverConnected": ["claude.ai Acme"]}' > "$HOME/.claude.json"
has "a tracker that is a claude.ai connector" "$(sed 's/^WORKSPACE_MCP=.*/WORKSPACE_MCP="claude_ai_Acme"/' "$LOOP_DIR/config.sh" > "$LOOP_DIR/config.new"; cp "$LOOP_DIR/config.sh" "$LOOP_DIR/config.old"; mv "$LOOP_DIR/config.new" "$LOOP_DIR/config.sh"; "$DOCTOR" accounts; mv "$LOOP_DIR/config.old" "$LOOP_DIR/config.sh")" "ok   accounts tracker: MCP server claude_ai_Acme"
echo '{}' > "$HOME/.claude.json"
has "a tracker that is not added" "$("$DOCTOR" accounts)" "need accounts tracker: no MCP server 'acme-tracker'"
has "a workspace Orca does not know" "$(LOOP_ORCA_WORKSPACE="$HOME/other" "$DOCTOR" orca)" "need orca workspace: Orca has no project"

has "Orca is the terminal when nothing is set" "$("$DOCTOR" terminal)" "ok   terminal choice: orca"
has "the Orca checks run with it" "$("$DOCTOR" terminal)" "ok   orca workspace"
has "a terminal that cannot open a tab" "$(LOOP_TERMINAL=foot PATH="$BIN:/usr/bin:/bin" "$DOCTOR" terminal)" "need terminal choice: foot cannot open a tab"
lacks "Orca is not needed with another terminal" "$(LOOP_TERMINAL=foot "$DOCTOR" terminal)" "orca"
has "an unknown terminal" "$(LOOP_TERMINAL=xterm "$DOCTOR" terminal)" "need terminal choice: no terminal 'xterm'"
has "a script of the folder is no terminal" "$(LOOP_TERMINAL=session "$DOCTOR" terminal)" "need terminal choice: no terminal 'session'"
has "a claude that cannot list its sessions" "$(LOOP_TERMINAL=pty LOOP_TERMINAL_ADAPTERS="$REPO/loop/test/contract" "$DOCTOR" terminal)" "need terminal status"
echo 'LOOP_TERMINAL="pty"' >> "$LOOP_DIR/config.sh"
fake claude 'echo "[]"'
out=$(LOOP_TERMINAL_ADAPTERS="$REPO/loop/test/contract" "$DOCTOR" terminal)
has "one line in config.sh chooses the terminal" "$out" "ok   terminal choice: pty"
has "claude lists its sessions" "$out" "ok   terminal status"

unset LOOP_ORCA
orca_path() { "$LOOP_DIR/bin/loop-orca" path; }
echo 'LOOP_ORCA="/from/config"' >> "$LOOP_DIR/config.sh"
echo 'LOOP_ORCA_WORKSPACE="/work"' >> "$LOOP_DIR/config.sh"
eq "loop-orca reads config.sh" "$(orca_path)" "/from/config"$'\t'"/work"
eq "the environment wins over config.sh" "$(LOOP_ORCA=/from/env LOOP_ORCA_WORKSPACE=/env orca_path)" "/from/env"$'\t'"/env"
rm "$LOOP_DIR/config.sh"
if [ ! -x /Applications/Orca.app/Contents/Resources/bin/orca ]; then
  eq "Linux never falls back to the screen reader" "$(orca_path)" "orca-ide"$'\t'"$HOME/Home"
  eq "Orca names its own CLI" "$(ORCA_CLI_COMMAND=/wsl/orca orca_path)" "/wsl/orca"$'\t'"$HOME/Home"
fi

echo "pass $PASS fail $FAIL"
[ "$FAIL" -eq 0 ]
