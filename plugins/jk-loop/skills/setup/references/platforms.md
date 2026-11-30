# Platforms

| Part | macOS | Linux | Windows (WSL2) |
|---|---|---|---|
| Runner and scripts | yes | yes | yes, inside WSL |
| Orca | desktop app | desktop app or `serve` | see below |
| kitty | contract test passed (0.49) | contract test passed under headless sway (0.32) | not tried |
| Ghostty | contract test passed (1.4) | no: it has no AppleScript there | no |
| foot | no | contract test passed under headless sway (1.16); a real desktop not tried | not tried |
| Notifications | Notification Center | `notify-send` when installed | none; read `/jk-loop:summary` |
| Test accounts (`loop-login`) | Keychain | the owner logs in by hand | the owner logs in by hand |
| Browser tests (Claude in Chrome) | yes | yes, with a desktop | Chrome must reach the dev server in WSL; `localhost` is forwarded by default |

The scripts and their tests run on macOS and Ubuntu. A real Orca on Linux and on WSL has not been tried with the Loop yet: proof 3 of the skill decides, not this table.

## macOS

```bash
brew install git glab gh jq python
curl -fsSL https://claude.ai/install.sh | bash
```

Orca (only when the owner chose it): the app from onorca.dev in `/Applications`. `loop-orca` finds its CLI inside the app.

## Linux

```bash
sudo apt-get install -y git python3 jq curl xxd procps lsof libnotify-bin
curl -fsSL https://claude.ai/install.sh | bash
```

Use the distribution's own package manager and names when it is not Debian or Ubuntu. `glab` and `gh`: the distribution's package when it has a current one, else the release page of each project.

Orca: the Linux build from onorca.dev. Its CLI is `orca-ide`. `/usr/bin/orca` is the GNOME screen reader and starts speech, so never run it, not even for `--help`. On a machine without a desktop, `orca-ide serve` keeps a runtime open; the owner decides how it stays running and pairs the phone. `serve` listens on the network: show `orca-ide serve --help` and let the owner pick `--bind`.

## Windows

The Loop is bash, `git worktree` and symlinks, so it lives inside WSL2. In PowerShell as administrator the owner runs:

```powershell
wsl --install -d Ubuntu
```

After the restart, everything else happens in the Ubuntu shell:

- Clone `agent-skills` and every repo into the Linux home (`~/Home`), never under `/mnt/c`, where git is slow and symlinks and file modes break.
- Follow the Linux part, and install Claude Code inside WSL. A `claude`, `git` or `glab` that resolves to `/mnt/c/...` is the Windows one: install the Linux one, and put its folder first in `LOOP_PATH`.
- Orca has two options. Ask which one. **The Windows app**, with the WSL folder opened in it: run this setup from a terminal Orca opened in that folder, read `$ORCA_CLI_COMMAND` there, and write it as `LOOP_ORCA` in `config.sh`. **The Linux build inside WSL**, through WSLg. Either way proof 3 must pass with a folder under `~/Home`.
- `LOOP_ORCA` is one command name or path. When `$ORCA_CLI_COMMAND` holds arguments too, put it in an executable script and name that script.
- Git on Windows may have set `core.autocrlf`; inside WSL check `git config core.autocrlf` is not `true`.
