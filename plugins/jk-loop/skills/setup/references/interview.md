# Interview targets

Per phase: the target as `loop-doctor` names it, how to look the answer up, what to ask, and where the answer lands.

## machine

| Target | Look up | Ask | Lands in |
|---|---|---|---|
| `system` | `uname -s`, `uname -r` | nothing | |
| `git`, `python3`, `claude`, `glab` | the package manager in [platforms.md](platforms.md) | one yes for the list of installs, with the exact commands | the system |
| `jq`, `gh` | same | offer once | the system |
| `agy`, `codex` | `command -v` | Does the owner want a seat for a model outside Claude? Without `agy` a Claude Sonnet agent takes it. Login is theirs: run `agy` or `codex` once | the system |
| memory | `sysctl -n hw.memsize` or `free -g` | How many Workers at once? Recommend 2 up to 16 GB, 3 above | `LOOP_MAX_WORKERS` in `config.sh` |

A tool that is installed where the runner's `PATH` does not look (nvm, asdf, Linuxbrew, snap) goes into `LOOP_PATH="<dir>:<dir>"` in `config.sh`. The runner looks in `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, `/bin`. Test with `env -i HOME="$HOME" PATH="<LOOP_PATH>:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" claude --version`, and the same for `glab`, `python3` and `node`.

## install

| Target | What to do | Lands in |
|---|---|---|
| `scripts`, `skills`, `agents`, hook files | `scripts/install.sh --dry-run`, show what it would change, then `scripts/install.sh`. It links or copies only what is missing | `~/loop`, `~/.claude` |
| `skills` still missing after that | `install.sh` keeps an existing `jk-loop` folder, so copy each missing skill folder from `plugins/jk-loop/skills/` | `~/.claude/skills/jk-loop/skills/` |
| `hook-*` with no SessionStart entry | Show the entries below merged into the current file, ask for a yes | `~/.claude/settings.json` |
| `git-ignore` | Append `**/.claude/settings.local.json` to the file `loop-doctor` names, after a yes | git's global ignore file |
| `plugin-*` | `claude plugin marketplace add cursor/plugins` then `claude plugin install pstack@cursor-plugins`; `claude plugin marketplace add anthropics/claude-plugins-official` then `claude plugin install mattpocock-skills@claude-plugins-official`. One yes for the list. Offer the rest of `plugins.md` once | Claude Code |

`install.sh` also copies the owner's rules and `CLAUDE.md` when they are missing. Ask once whether to keep the language rules (`pstack-thai.md`, `explanation-style.md`) on this machine.

The marketplace copy of the plugin and the one in `~/.claude/skills/jk-loop` give every skill twice. Keep the second one, which holds the own values: after the restart, when `claude plugin list` shows `jk-loop@skills-dir`, offer to uninstall the first.

Each hook is one entry of `hooks.SessionStart`:

```json
{ "matcher": "^(startup|resume|clear)$", "hooks": [{ "type": "command", "command": "\"$HOME/.claude/hooks/wt-setup\" --hook" }] }
{ "matcher": "^startup$", "hooks": [{ "type": "command", "command": "\"$HOME/.claude/hooks/wt-prune\" --hook" }] }
{ "matcher": "^startup$", "hooks": [{ "type": "command", "command": "\"$HOME/.claude/hooks/trust-folders\" --hook" }] }
```

Say what each one does before the yes. `wt-setup` brings local-only files into a worktree. `wt-prune` removes worktrees whose branch was merged. `trust-folders` marks every git repo under `~/Home` as trusted, so code the owner does not know is cloned somewhere else. Keep every other hook in the file.

## accounts

| Target | What the owner runs | Note |
|---|---|---|
| `tracker` | Ask which MCP server is the tracker (`claude mcp list`) and write its name as `WORKSPACE_MCP` in `config.sh`. When it is missing: `claude mcp add --scope user --transport http <name> <url>`, then `/mcp` to log in | Prove it with one read call. User scope, so Worker sessions in other folders have it. The runner's triage reads `mcp__<name>__*`, so the name must equal `WORKSPACE_MCP` |
| `glab-<host>` | `glab auth login --hostname <host>` | Once per host. When the account is shared, say that the owner label is what tells the MRs apart |
| Playwright | `LOOP_PLAYWRIGHT` in `config.sh`: a checkout with Playwright and its Chromium installed (`npx playwright install chromium` there, after a yes), and one `LOOP_LOGIN_<site>` line per test site | Browser tests need it. Playwright MCP runs through `~/loop/bin/loop-mcp-browser`, registered at user scope as `playwright` (headless) and `playwright-window` |
| Claude in Chrome | The extension in Chrome, signed in to the same Claude account | Optional: only a CAPTCHA and production with the owner logged in. Offer once |
| test accounts | `~/loop/bin/loop-login add <site>` on macOS | the same command on Linux seals it with `systemd-creds`; on WSL the owner logs in by hand during a browser test |

## config

When the tracker does not answer, the `workspace` targets wait for the restart after `accounts`: do the others, and say what is left.

| Target | Look up | Ask | Lands in |
|---|---|---|---|
| `owner-label` | `git config user.name` | The owner label on each MR, `owner:<name>`. It is required: `loop-merge` refuses without it. `needs:human-verify` stays | `config.sh`, and the labels in `workspace.md` |
| `config` `RELEASE_REPO`, `RELEASE_SPACE_NOTE`, `OTHER_RELEASE_NOTE` | a repo with both `origin/staging` and `origin/master` | Is there a repo released every Wednesday from `staging` to `master`? The runner holds its Workers while the merge-back is pending. None: write `RELEASE_REPO=""`. Another cadence: say the runner only knows this one, write it empty, and put one line about it in `OTHER_RELEASE_NOTE` | `config.sh` |
| `config` `TASK_LINK_EXAMPLE` | a card's URL the owner pastes | Paste the link of one of your cards | `config.sh` |
| `config` days kept | the file | Keep the archive forever (`LOOP_ARCHIVE_DAYS=0`) or 30 days? | `config.sh` |
| `repos`, `repo-<key>` | `find ~/Home -maxdepth 4 -name .git -type d`, then `git remote get-url origin` and `git symbolic-ref refs/remotes/origin/HEAD` per repo | First the list: which of these does the Loop work on, and which are missing? Then per repo: key, base branch, `repo:` label. Clone only after a yes | `~/loop/repos`, one line each, absolute path without spaces |
| `LOOP_GLAB_REPO_<key>` | compare the SSH host of `origin` with `glab auth status` | Only when the API host differs from the SSH host or the repo is on a self-hosted GitLab: `<host>/<group>/<repo>` | `config.sh`, with each character of the key that is not a letter or digit as `_`. A self-hosted GitLab where the owner wants merges made locally, as on `gitlab.com`: `LOOP_LOCAL_MERGE_HOST="<host>"` |
| `local-files-<key>` | `git -C <repo> status --ignored --porcelain`, names only | Which ignored files does a worktree need? Links: `.env`, hooks, local docs. Copies: `.claude/settings.local.json`. A file that is missing from this machine (an `.env` above all) the owner brings over; never open it | `.worktreelinks` and `.worktreeinclude` in the main checkout, and both names plus `.claude/worktrees/` in its `.git/info/exclude` |
| `dev-<key>` | `package.json` scripts, `Makefile`, the repo's README | Which command starts the dev server? | `LOOP_DEV_<key>` in `config.sh` |
| `workspace` spaces | the tracker's `list_spaces` | Which spaces are the owner's, and per space which status is "Pick from", "Working", "MR open" and "After merge" | `workspace.md` |
| `workspace` the rest | that card, `glab auth status` | Task URL, mention format, labels, GitLab hosts and groups. The template also states quirks of one tracker (the id in a task URL, comments that cannot be edited, the `Triage` status, how a card is created, the `type:` labels): check each against this tracker's tools and drop what does not hold. Show the finished file before the write | `workspace.md` |
| `test-sites` | the dev server ports and the repos' README | Per site: host, access (`full`, `test-data`, `owner-login`), shared account, test target. Production is always `owner-login` | `~/loop/test-sites` |
| `skill-values` | the repo keys, space keys and the repos' rules | nothing, unless a rule is unknown | the four skills below |

`workspace.md` is written for a tracker whose MCP tools are named like those in `loop-run.sh` (`list_spaces`, `query_view`, `get_task`, `list_comments`, `update_task`, `add_comment`, `transition_task`, `start_work`, `finish_work`). Compare with the server's real tool list. A tracker with other names needs the runner and the skills changed: say so and stop this phase instead of inventing a mapping.

`skill-values`: the copies in `~/.claude/skills/jk-loop/skills/` hold example names. Edit these lines only, in the installed copy. The examples in `design` and `board` are illustrations and stay.

| Skill | Example | Becomes |
|---|---|---|
| `triage` | `web-app` in the merge-back rule and the `release:` line; `APP`, `PB` in the link example and the report counts | the release repo (drop the rule and the line when there is none) and the space keys |
| `work` | `APP-39`, `PB-217`, `web-app`, `project-b` in the arguments, branch names and push command | a key and a repo of the owner's, with that repo's branch convention and push command |
| `review` | `web-app OnPush …; project-b import rules …` | one or two rules of the owner's own repos |
| `e2e` | `project-b-web: port 3000` | a repo of the owner's and its local port |

When there is only one product, delete the half of the sentence that speaks of the second.

## terminal

Ask first, and only then look at the rest: in which terminal should the Loop open its sessions? Offer what this machine has: `claude-app` (the Code tab of the Claude desktop app), `orca` (desktop and phone, the default), `kitty` (macOS, Linux), `ghostty` (macOS), `foot` (Linux with Wayland). Say what each costs:

- `claude-app` shows every session in the app's sidebar. A script cannot open one there, so the Claude session that ran `/jk-loop:start` opens them and must stay in the app. The owner opens each repo's folder in the app once. The app has no deny list per session, so the hook `loop-app-guard` refuses the forbidden calls: after a yes, add it to `PreToolUse` in `~/.claude/settings.json` with the matcher `*` and the command `"$HOME/.claude/hooks/loop-app-guard"`.
- `orca` shows every session and its state in one sidebar and on the phone. The app must be installed.
- `kitty` opens one Loop window with a tab per session. The Loop starts its own kitty with remote control on a private socket; the owner's `kitty.conf` is not changed.
- `ghostty` opens one Loop window with a tab per session over AppleScript. macOS asks once whether the Loop may control Ghostty; the owner answers.
- `foot` has no tabs, so it is a window per session, and it cannot show a note on the window title.

In a terminal other than Orca a session lives only as long as its tab: closing the tab or quitting the terminal stops it and frees its memory (about 450 MB each). The next run opens a `working` task again in a new tab with `claude --resume`; `/jk-loop:start stop` keeps it closed. Without a screen nothing opens, and the run fails and says so.

| Target | Look up | What to do |
|---|---|---|
| `choice` | `~/loop/bin/loop-orca terminal` | For anything but Orca write `LOOP_TERMINAL="<name>"` in `config.sh`, after a yes. For Orca leave the line out. Switching later is this one line: sessions that are open stay visible and closable |
| `status` | `claude agents --json` | Update Claude Code when it gives no list |
| `cli` (Orca only) | `~/loop/bin/loop-orca path`, `$ORCA_CLI_COMMAND` | Install Orca per [platforms.md](platforms.md). When the CLI is elsewhere, write `LOOP_ORCA="<path>"` in `config.sh`. On Linux the bare name `orca` is a screen reader that starts speaking: use `orca-ide` or a full path |
| `app` (Orca only) | `<cli> status --json` | Ask the owner to open Orca |
| `workspace` (Orca only) | `<cli> repo list --json` | Ask which folder holds every Loop terminal (recommend `~/Home`). After a yes: `<cli> repo add --path <folder> --json`, with `--kind folder` when it is not a git repo. Another folder than `~/Home`: `LOOP_ORCA_WORKSPACE="<folder>"` in `config.sh` |

Sessions run with `--permission-mode bypassPermissions` behind the deny lists of `loop-run.sh`, so they ask for nothing. Tell the owner this in plain words and ask for a yes before the first run on this machine. Claude Code asks once by itself the first time: have the owner run `claude --permission-mode bypassPermissions` in a terminal, accept, and quit. A repo that Claude Code does not trust stops a session too: `~/.claude/hooks/trust-folders --dry-run` lists what it would trust; after a yes, copy `~/.claude.json` to `~/.claude/backups/` without opening it and run `trust-folders` without the flag.

## context

| Target | What to do | Lands in |
|---|---|---|
| `teams` | Offer `/team-context <team>`, its own interview. Triage uses it to name whom to ask | `~/.claude/teams/` |
| `repo-map` | Not `ok` until it has one section per line of `repos`, whatever `loop-doctor` says. Draft each from that repo's `AGENTS.md`, `CLAUDE.md`, README, `package.json`, `Makefile` and CI files: purpose, docs, branch and commit rules, verify command, guards. Write "not documented" where no file says. Show it, then write it | `~/Home/docs/repo-map.md` |
| archive and reflect | Ask whether finished designs go into a folder under git. Yes: make the folders and `ln -s` them to `~/loop/archive` and `~/loop/reflect`. No: plain folders | `~/loop` |

The skills read `~/Home/docs/repo-map.md` by that path. When the owner's repos live elsewhere, make `~/Home` a link to that folder.
