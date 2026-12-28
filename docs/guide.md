# Guide

The details behind the pictures in the [README](../README.md).

- [How the Loop works](#how-the-loop-works)
- [Install](#install)
- [What keeps it safe](#what-keeps-it-safe)
- [What is inside](#what-is-inside)
- [Questions](#questions)

## How the Loop works

The Loop takes the cards assigned to you and turns each one into a merge request. Agents do the design and the build. You act twice per card: you approve its design, and you merge its MR. With `LOOP_DESIGN_CHECK="agent"` a second agent approves the design, and you act once. `LOOP_DESIGN_CHECK_COMMAND` names a command that prints `agent` or `owner`, for example by the hour.

**Triage reads your cards.** `/jk-loop:start` runs one round of `loop-run.sh`. The round runs `jk-loop:triage` once, headless. Triage labels each card with a route (agent or person) and a risk, asks one question on a card that is unclear, and prints one line per card that says where it goes next.

**A card without a spec goes to a Designer.** `jk-loop:design` opens in its own terminal tab, in the repo's main checkout, and edits nothing there. It traces the code, lets two agents draft competing designs for `risk:high`, and writes a spec. At every risk a model from another vendor judges the design, and the Designer checks each finding against the code. You read the package with `/jk-loop:design-review`. Nothing is built until you approve it. With `LOOP_DESIGN_CHECK="agent"` in `~/loop/config.sh`, `jk-loop:design-check` reads it first, in its own session: it argues against the design, then approves it, sends it back, or hands it to you when the decision is yours.

**A card with an approved spec goes to a Worker.** `jk-loop:work` runs in its own git worktree and hands each kind of work to a named agent. `loop-verifier`, an agent that did not write the code, runs every acceptance criterion and records `PASS`, `PASS+NOTES` or `FAIL`. A `FAIL` goes back to the Worker. You merge with `/jk-loop:merge-approved`, which merges only a patch with a current pass.

**Every session ends by starting the next round.** A Designer or Worker calls `loop-next` when it ends, and `loop-next` runs the next round. Nothing runs on a timer. One `/jk-loop:start` keeps the Loop going until no card is left, or until you type `/jk-loop:start stop`.

Each session opens as a tab in [Orca](https://orca.dev), or where `LOOP_TERMINAL` says in `~/loop/config.sh`: `claude-app` (the Claude desktop app), `kitty`, `ghostty`, `foot` or `tmux`. In the Claude app the session that ran `/jk-loop:start` opens the others, and the hook `loop-app-guard` refuses what a Loop session may not do. You can watch any session and type into it.

### The commands you use

| To | Type |
| --- | --- |
| Run one round | `/jk-loop:start` |
| Run one card only | `/jk-loop:start <task>` |
| Pause or resume the chain | `/jk-loop:start stop`, then `/jk-loop:start resume` |
| See every card by stage | `/jk-loop:board` |
| Review a design | `/jk-loop:design-review <task>` |
| Test the waiting MRs one by one | `/jk-loop:verify-next` |
| Merge a verified MR | `/jk-loop:merge-approved <task>` |
| Explain a card from its record | `/jk-loop:explain <task>` |

## Install

You need macOS, Linux or WSL2, Claude Code, and git.

1. Clone the repo.

   ```bash
   git clone https://github.com/Jiranon-K/agent-skills.git ~/Home/agent-skills
   ```

2. Look at what the script will do, then run it.

   ```bash
   ~/Home/agent-skills/scripts/install.sh --dry-run
   ~/Home/agent-skills/scripts/install.sh
   ```

3. Open Claude Code and type `/jk-loop:setup`. It asks one question at a time: programs, plugins, hooks, your tracker, your repos, GitLab hosts and the terminal. It looks each answer up first, skips what is already done, and checks the result.

`/jk-loop:setup check` and `loop/bin/loop-doctor` only report what is still missing.

The script installs each file in one of two ways:

- **Linked.** Generic skills and the Loop scripts are symlinks into this repo, so `git pull` updates them.
- **Copied once.** A file that holds your own values is a template. The script copies it only when it is missing and never overwrites it. The `jk-loop` plugin is one of these. It lands in `~/.claude/skills/jk-loop`, where Claude Code loads it as `jk-loop@skills-dir`.

`--force` replaces existing generic skills only, and moves the old ones to `~/.claude/backups/`.

### The example values to replace

| Placeholder | Means |
| --- | --- |
| `gitlab.example.com`, `example-team` | Your GitLab host and group |
| `workspace.example.com`, `APP-*`, `PB-*`, `ABC-*` | Your tracker URL and space keys, in `~/loop/workspace.md` |
| `project-a` / `web-app`, `project-b` / `project-b-web`, `project-b-api` | Your workspace folders and repos |
| `owner:you`, `your.username`, `@you` | Your MR label and usernames |

## What keeps it safe

Sessions ask for no permission while they work. These limits hold instead:

- **A verdict covers one patch.** `loop-verdict` keys each verdict to the `git patch-id` of the branch. A new commit that changes the patch makes the verdict stale. A rebase that keeps the patch does not.
- **One script per risky action.** A Worker pushes only with `loop-push`, opens an MR only with `loop-mr`, and merges only through `loop-merge` inside `/jk-loop:merge-approved`.
- **An MR body that must be complete.** `loop-mr` sends nothing unless the description has Why, What changed, Scope, Blast Radius and Verification.
- **Deny lists.** `WORKER_DENY` and `DESIGNER_DENY` in `loop/bin/loop-run.sh` block force-push, merge, reset, reading `.env*`, and approving a spec.
- **Nobody approves their own design.** The Designer and the Worker cannot run `loop-spec approve`. You approve each spec, or a separate design-check session does when `LOOP_DESIGN_CHECK="agent"` is set or `LOOP_DESIGN_CHECK_COMMAND` prints `agent`.

> [!NOTE]
> The verifier runs inside the Worker's session. Its independence is a rule in the `jk-loop:work` skill, and the harness cannot enforce it.

Logs, state and summaries stay in `~/loop` on your machine and are never committed.

## What is inside

| Folder | Count | Holds |
| :--- | :--- | :--- |
| [skills/](../skills) | 6 | Skills in three buckets: productivity, design, personal |
| [plugins/jk-loop/](../plugins/jk-loop) | 18 | The `jk-loop` plugin: the Loop skills, called as `/jk-loop:<name>` |
| [claude/agents/](../claude/agents) | 14 | Subagents, one folder per category |
| [claude/rules/](../claude/rules) | 7 | Code style, testing, explanation style, worktree commands, and three pstack rules |
| [loop/](../loop) | 34 | The Loop runner, its scripts, and their tests |
| [scheduled/](../scheduled) | 1 | The `daily-standup` task |
| [plugins.md](../plugins.md) | 9 | Plugins to install with `claude plugin`. Their skills are not copied here |
| [docs/prompting-patterns.md](prompting-patterns.md) | 11 | Prompts to copy. Reference only, never loaded |

### All 34 Loop scripts

| Script | Owns |
| --- | --- |
| `loop-run.sh` | One round: clean up, triage, open Designers and Workers |
| `loop-next` | Starting the next round when a session ends |
| `loop-orca` | Opening, watching and closing every session, in Orca or where `LOOP_TERMINAL` says |
| `loop-app` | The sessions in the Claude app: requests that wait to be opened, their worktree, their state |
| `loop-state` | Each task's status, worktree path, session id, verdict and base branch |
| `loop-spec` | Design status, approval, and the decision log |
| `loop-ask` | One read-only question to a model from another vendor |
| `loop-heavy` | One heavy command at a time across Workers; logs wait and run seconds to `state/heavy.tsv`. `--once` reuses a recorded pass of the same command on the same committed files; `LOOP_RECORDS_<repo>` names record files that do not count. `LOOP_PYTEST_WORKERS_<repo>` in `config.sh` runs the pytest of that repo's `./init.sh` in parallel |
| `loop-e2e` | Lends the one e2e port to one browser run: serve, log in, run, stop; logs to `state/e2e.tsv` |
| `loop-timing` | Where a Worker spent its time, by phase, from its transcripts |
| `loop-push` | The only push a Worker can do |
| `loop-mr` | Opening and editing the MR |
| `loop-verdict` | Recording the verifier's verdict and checking that it is current |
| `loop-precheck` | Seconds of checks before a verifier starts: uncommitted work, conflict markers, new files over the length limit, named files that do not exist |
| `loop-watch` | Whether an MR is merge-ready: `READY`, `WAITING` or `BLOCKED` |
| `loop-queue` | The MRs that wait for your own test, and sending one back to its Worker when it fails |
| `loop-stalled` | Which tasks stand still, read-only |
| `loop-why` | Why each card is not moving, who acts and what to do, by fixed rules and with no model |
| `loop-merge` | The gates and the merge behind `/jk-loop:merge-approved` |
| `loop-merge-counter` | A git merge driver: when two branches change the same counter, it adds both changes |
| `loop-epic` | Finding or making the Epic branch of a card, and opening the MR that takes a finished Epic branch to the base |
| `loop-duty` | Telling the person on merge duty: sets them as the MR's reviewer and says when the MR needs the label `dev-ready` |
| `loop-sync-epic` | The MR that brings the base branch into an Epic branch before the next card; `--merge` waits for a green pipeline and merges it |
| `loop-sync-base` | Merges the base into a task's own branch so a Worker resolves its conflict, in merge-rota repos only; never pushes |
| `loop-waits` | Hours merged tasks waited per stage and space: design, build, merge, land |
| `loop-escape` | The share of passed MRs in which a person or a real system still found a defect: it finds the leads, you judge each MR |
| `loop-upload` | Uploading e2e screenshots, video and the trace to the MR, after `loop-scrub` |
| `loop-scrub` | Taking passwords and session tokens out of traces and logs |
| `loop-mcp-browser` | Starts Playwright MCP signed in to every saved test site, headless or as a window |
| `loop-login` | Test accounts in the macOS Keychain, pasted through the clipboard; on Linux sealed with `systemd-creds` |
| `loop-claim` | Offers an approved card to a second machine; a compare-and-swap ref in git lets one machine hold it, and the claim lapses by itself |
| `loop-remote` | Brings a helper machine's ticket states, screenshots and verifier transcripts to the main one; `attach` opens its sessions |
| `loop-preview` | The dev server of a task's branch |
| `loop-learn` | Rules proposed from your own corrections, each with evidence, a diff and a replay. Nothing is written before you approve it |
| `loop-doctor` | What this machine still needs before the Loop can run, read-only |
| `loop-env-example` | Adding key names to a tracked `.env.example` |
| `loop-clean` | Archiving finished tasks and removing their worktrees |

Run the tests with `scripts/test.sh`, all at once, or `scripts/test.sh loop-spec loop-merge` for some. GitHub runs the same script on every pull request.

### All 25 skills

| Bucket | Skill | What it does |
| --- | --- | --- |
| productivity | `team-context` | Interviews you and saves who is who per team |
| productivity | `deslop` | Removes AI-generated slop from the branch's diff |
| productivity | `account-move` | Moves your Claude setup to another account, with a clickable checklist and a prompt per step |
| productivity | `pick-card` | Shows the cards you can start now, with a button that copies the prompt of each for its cloud project |
| design | `ui-ux-pro-max` | Searches styles, palettes, fonts, and UX rules |
| personal | `ui-inspire` | Researches UI patterns, then designs an original UI |
| personal | `dev-challenge-generator` | Writes Frontend Mentor-style portfolio challenges |
| jk-loop plugin | `jk-loop:setup` | Interviews you to set the Loop up on a new macOS, Linux or WSL2 machine |
| jk-loop plugin | `jk-loop:start` | Starts a round or one task, and pauses or resumes the chain |
| jk-loop plugin | `jk-loop:triage`, `jk-loop:design`, `jk-loop:design-check`, `jk-loop:work`, `jk-loop:review` | The Coordinator, the Designer, the design gate, the Worker, and the Reviewer |
| jk-loop plugin | `jk-loop:design-review`, `jk-loop:verify-next`, `jk-loop:merge-approved`, `jk-loop:epic-mr`, `jk-loop:e2e` | Your gates: approve the design, merge the MR, send a finished Epic branch to the base, run browser e2e by hand |
| jk-loop plugin | `jk-loop:summary`, `jk-loop:board`, `jk-loop:explain` | Read-only views: what ran, every task by stage, one task explained from its record |
| jk-loop plugin | `jk-loop:sprint-test` | Tests the sprint's cards with headless Playwright, with a checklist and a result per card |
| jk-loop plugin | `jk-loop:test-login` | Tests a page in a browser with Playwright, logged in to a local, dev or staging site with a stored test account, without showing the password |
| jk-loop plugin | `jk-loop:reflect` | Proposes edits to the Loop skills from the week's sessions |

### All 14 agents

| Category | Agents |
| --- | --- |
| engineering | `frontend-dev` `backend-dev` `minimal-fix` `docs-writer` `codebase-guide` `code-reviewer` `git-helper` `auth-engineer` `loop-reviewer` `loop-verifier` |
| design | `ui-designer` |
| testing | `e2e-tester` `test-results-analyzer` |
| security | `security-reviewer` |

The Loop starts nine of them by name: `frontend-dev`, `backend-dev`, `minimal-fix`, `docs-writer`, `e2e-tester`, `codebase-guide`, `security-reviewer`, `loop-reviewer`, and `loop-verifier`.

Most agents are adapted from [msitarzewski/agency-agents](https://github.com/msitarzewski/agency-agents). See [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).

## Questions

### Can I take only the Loop skills?

Yes. Install the plugin from this repo's marketplace:

```
/plugin install jk-loop --marketplace Jiranon-K/agent-skills
```

The plugin carries the example values. The Loop still needs the scripts under `loop/`, which `scripts/install.sh` links into `~/loop/bin`.

### Which models does the Loop use?

The Designer, the Worker and triage run Sonnet at medium effort. Both sessions start with `CLAUDE_CODE_SUBAGENT_MODEL=sonnet` and `CLAUDE_CODE_SUBAGENT_EFFORT=high`, so a subagent that names no model or effort runs on Sonnet at high effort. A design-check session runs Sonnet at high effort. The design judge runs at every risk and comes from another vendor through `loop-ask`, with Claude Opus at medium effort as the second judge for `risk:high` and as the fallback below it. Change a session's model in `loop/bin/loop-run.sh`: the defaults in `open_session` for the Designer and the Worker, `SESSION_EFFORT` in `start_design_check` for the design check.

### Does anything run while I am away?

Only the chain you started. Nothing in the Loop runs on a timer. Each round starts because you typed `/jk-loop:start` or because a session ended and called `loop-next`. `/jk-loop:start stop` pauses the chain. Sessions already open keep working, and no new round starts until `/jk-loop:start resume`.

### Does it work on Windows?

Inside WSL2. `/jk-loop:setup` tells you how to get there when you run it on Windows itself.

### I want to work a ticket by hand, without the Loop

These are the steps I run in one session, in order. Step 4 is for big work only.

| # | Stage | Run |
| --- | --- | --- |
| 1 | Understand the ticket | `/pstack:teach <ticket>` |
| 2 | Stress-test the plan | `/mattpocock-skills:grilling` |
| 3 | Write the spec | `/mattpocock-skills:to-spec` |
| 4 | Split into tickets | `/mattpocock-skills:to-tickets` |
| 5 | Build from the spec | `/mattpocock-skills:implement-spec` |
| 6 | Review the diff | `/mattpocock-skills:code-review` |

### What else runs on a schedule?

`daily-standup`, at 17:47 Monday to Friday. It writes the standup for Discord one line per card. `card-digest.sh` gathers each card's evidence first (Loop designs and specs, commits on every branch, merged MRs, sessions that name the card), so a card is never lost among a day of sessions.
