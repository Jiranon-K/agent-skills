---
name: setup
description: Sets up the Loop Engineering system on a new machine (macOS, Linux, or Windows through WSL2) as an interview, one question at a time, or checks and completes a machine that is half set up. Use when the Loop is installed on a new machine, when `loop-doctor` reports a `need` line, or when the owner changes tracker, repos or GitLab host. Usage `/jk-loop:setup [check | PHASE]`.
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/setup/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/setup/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/setup/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/setup/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop Setup

An interview with the owner that takes a machine from a fresh clone of `agent-skills` to a Loop that can run. Talk in Thai, in plain words; keep commands, paths and key names as they are. Files you write are in English.

`loop-doctor` is the agenda. It prints one line per target, `ok`, `need` or `opt`, and never a value. The interview exists to turn every `need` into `ok` and to offer each `opt` once.

- `/jk-loop:setup check`: step 1 only, then the closing report. Nothing is asked and nothing changes.
- `/jk-loop:setup <phase>`: only that phase (`machine`, `install`, `accounts`, `config`, `terminal`, `context`).
- `/jk-loop:setup`: every phase in that order.

## The interview

- **One question per message**, with `AskUserQuestion` when the answer is a choice. Say where you are: `[config 4/6]`.
- **Look it up, then ask.** Find the candidates first (git remotes, `glab`, the tracker's MCP tools, `loop-orca terminal`) and ask the owner to confirm. An open question is the last resort.
- **A target that is `ok` is read back, not asked.** One line per phase: what is there, and "ยังใช้อยู่ไหม". Change it only when the owner says so.
- **`skip`** leaves a target as it is and records it for the report. **`done`** ends the interview; what is filled so far stays.
- **One answer lands in one file**, the one `references/interview.md` names. Edit that line and leave the rest of the file byte for byte. Read a file before you change it.
- **Never guess an id.** A sprint id, member id or host that no lookup returned stays a question.

## Consent

Writing under `~/loop` and `~/.claude/skills/jk-loop` is what the owner asked for by typing this command. Everything else needs its own yes, with the exact command or diff shown first:

- installing a program or a Claude Code plugin, or anything with `sudo`;
- `~/.claude/settings.json`, `~/.claude.json`, shell rc files and git config. Copy the file to `~/.claude/backups/` before the edit;
- files inside the owner's repos and under `~/Home`, `.git/info/exclude` among them;
- cloning a repo, or adding a project to Orca;
- opening a window of the terminal the owner chose.

Never replace a file the owner already filled in. `install.sh` runs without `--force`.

## Secrets

Passwords, tokens and keys never go through the chat, into a file you write, or onto a command line. The owner types them: `glab auth login` and `claude mcp add` in their own terminal (in the prompt, `! <command>`), test accounts in the windows of `loop-login add`. Never read `.env*`, `.npmrc`, or the credential values in `~/.claude.json`; `loop-doctor` says whether a login exists. When the owner pastes a secret anyway, do not repeat it, and ask them to revoke it.

A dev command that needs a secret reads it from the repo's own env file. A secret does not go into `config.sh`.

## Steps

### 1. Scan

Run `uname -s`. On Windows itself (`MINGW`, `MSYS`, `CYGWIN`, or no `uname`) read the Windows part of [references/platforms.md](references/platforms.md), tell the owner how to get into WSL2, and stop: the Loop runs there.

Run `~/loop/bin/loop-doctor`, or `<clone>/loop/bin/loop-doctor` when it is not linked yet. With no clone, ask where it goes (recommend `~/Home/agent-skills`) and clone it.

Show the owner one line per phase (`machine 8 ok · 1 need`), then every `need` line in plain words, how many questions are left, and that `skip` and `done` work at any time. Done when the owner says to start.

### 2. Interview each phase

Take the phases in order. For each one read its section in [references/interview.md](references/interview.md), which names per target the lookup, the question and the file. On Linux or WSL read [references/platforms.md](references/platforms.md) once, before `machine`.

A phase is done when `loop-doctor <phase>` prints no `need` line, or each one that remains was skipped by the owner. Run it and show the result before the next phase. `accounts` comes before `config` because the tracker and GitLab answer the questions of `config`; run `loop-doctor accounts` again after `config`, when the repos name their GitLab hosts.

### 3. Prove it

`loop-doctor` with no `need` line says the parts are there. These say they work, so run each one:

1. `~/loop/bin/loop-state repo <key>` for every repo prints its checkout and base branch.
2. One read of the tracker over MCP: `list_sprints` on a space of `workspace.md` comes back with its running sprint.
3. The terminal the owner chose opens a session, and closing the tab stops it. Make the folder `~/loop/state/setup-probe` with a `run.sh` in it that runs `touch ~/loop/state/setup-probe/done; exec sleep 120`. Run `~/loop/bin/loop-orca launch "setup probe" ~/loop/state/setup-probe ~/loop/state/setup-probe/run.sh` and check `done` appears within 20 seconds and the owner sees the tab. With a terminal other than Orca, ask the owner to close the tab by hand, then `~/loop/bin/loop-orca alive ~/loop/state/setup-probe` must fail. Last, `~/loop/bin/loop-orca close ~/loop/state/setup-probe` and remove the folder.
4. `TRIAGE_ONLY=1 ~/loop/bin/loop-run.sh`, **only after a yes of its own**. It routes cards and may post one question comment on a card of the owner's. Say so in the question. Read the result from `~/loop/logs/<today>.md`; done is a `triage` section without `FAILED`.

A check that fails is fixed at its cause in the phase that owns it, then run again. After two tries, report it as failed with the output.

### 4. Close

The report, in Thai:

- one line per phase: what is ready, and what was skipped with what that costs;
- the proofs above, each `ผ่าน`, `ไม่ผ่าน` or `ไม่ได้รัน` with the reason;
- what only the owner can do, as commands to copy;
- the next command: `/jk-loop:start <task>` on one small card while they watch, then `/jk-loop:start`.

Say `พร้อมใช้` only when `loop-doctor` exits 0 and proofs 1 to 3 passed.

## Rules

- Never start a Worker or a Designer, approve a design, merge, or post to the tracker or GitLab from here.
- Real values stay on the machine. Nothing under `~/loop` or `~/.claude` goes back into the `agent-skills` clone, which is public.
- New skills, agents, hooks and MCP servers load only when Claude Code restarts. So `install` and `accounts` end with "restart, then type `/jk-loop:setup` again" when they added one. The next run starts at the first `need`, so nothing is asked twice.
