<p align="center">
  <img src="docs/assets/hero.webp" alt="agent-skills, Loop Engineering. Six muscular manga heroes, three women and three men, crowd above the title in heavy black ink: a dispatcher with ticket cards, an architect, an inspector with a magnifying glass, a captain swinging a stone seal, a builder with a giant wrench and a scientist with a test tube." width="100%">
</p>

<p align="center">
  My Claude Code setup in one repo: skills, global rules, subagents,<br>
  and <b>Loop Engineering</b>, which takes a ticket to a merge request that another agent has verified.
</p>

<p align="center">
  <a href="#install"><img src="docs/assets/button-install.webp" alt="Install" width="300"></a>
  <a href="#how-the-loop-works"><img src="docs/assets/button-loop.webp" alt="See the Loop" width="300"></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS%20%7C%20Linux%20%7C%20WSL2-1f1e1b?style=flat-square" alt="macOS, Linux or WSL2">
  <a href="https://claude.com/claude-code"><img src="https://img.shields.io/badge/Claude%20Code-setup-c15f3c?style=flat-square" alt="Claude Code setup"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-6f6b62?style=flat-square" alt="MIT license"></a>
</p>

> [!IMPORTANT]
> Every host, team, ticket key and username in this repo is an example value. `/jk-loop:setup` replaces them with yours after you install.

## Meet the crew

Six roles take a card down the line. Five are agents. The sixth is you.

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-triage.webp" alt="Dispatcher" width="100%"><br>
      <b>Dispatcher</b><br>
      <code>jk-loop:triage</code><br>
      <sub>Reads your cards, labels each with a route and a risk, and asks one question when a card is unclear.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-design.webp" alt="Architect" width="100%"><br>
      <b>Architect</b><br>
      <code>jk-loop:design</code><br>
      <sub>Traces the code and writes the spec. Edits nothing in the repo.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-check.webp" alt="Inspector" width="100%"><br>
      <b>Inspector</b><br>
      <code>jk-loop:design-check</code><br>
      <sub>Did not write the design. Argues against it, then approves it, sends it back, or hands it to you.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-work.webp" alt="Builder" width="100%"><br>
      <b>Builder</b><br>
      <code>jk-loop:work</code><br>
      <sub>Builds in its own git worktree, tests, and opens the MR.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-verify.webp" alt="Scientist" width="100%"><br>
      <b>Scientist</b><br>
      <code>loop-verifier</code><br>
      <sub>Did not write the code. Runs every acceptance criterion and records PASS or FAIL.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/assets/step-merge.webp" alt="Captain" width="100%"><br>
      <b>Captain: that is you</b><br>
      <code>/jk-loop:merge-approved</code><br>
      <sub>Tests the MR and stamps it. Nothing merges without the captain.</sub>
    </td>
  </tr>
</table>

The Inspector works when `LOOP_DESIGN_CHECK="agent"` is set. Without it, you approve each design yourself.

<a name="how-the-loop-works"></a>

<h2><img src="docs/assets/heading-loop.webp" alt="How the Loop works" width="100%"></h2>

The Loop takes the cards assigned to you and turns each one into a merge request. Agents do the design and the build. You act twice per card: you approve its design, and you merge its MR. With `LOOP_DESIGN_CHECK="agent"` a second agent approves the design, and you act once. Each picture below adds one part to the one before it.

<p align="center"><img src="docs/assets/flow-1.webp" alt="Step 1. /jk-loop:start runs jk-loop:triage, which routes each card." width="100%"></p>

**Triage reads your cards.** `/jk-loop:start` runs one round of `loop-run.sh`. The round runs `jk-loop:triage` once, headless. Triage labels each card with a route (agent or person) and a risk, asks one question on a card that is unclear, and prints one line per card that says where it goes next.

<p align="center"><img src="docs/assets/flow-2.webp" alt="Step 2. A card without a spec goes to jk-loop:design, which sends a package to /jk-loop:design-review, where you approve the design." width="100%"></p>

**A card without a spec goes to a Designer.** `jk-loop:design` opens in its own terminal tab, in the repo's main checkout, and edits nothing there. It traces the code, lets two agents draft competing designs for `risk:high`, and writes a spec. At every risk a model from another vendor judges the design, and the Designer checks each finding against the code. You read the package with `/jk-loop:design-review`. Nothing is built until you approve it. With `LOOP_DESIGN_CHECK="agent"` in `~/loop/config.sh`, `jk-loop:design-check` reads it first, in its own session: it argues against the design, then approves it, sends it back, or hands it to you when the decision is yours.

<p align="center"><img src="docs/assets/flow-3.webp" alt="Step 3. A card with an approved spec goes to jk-loop:work, which opens the MR. loop-verifier gives PASS or FAIL per criterion. A FAIL goes back to jk-loop:work. A pass goes to /jk-loop:merge-approved, where you merge." width="100%"></p>

**A card with an approved spec goes to a Worker.** `jk-loop:work` runs in its own git worktree and hands each kind of work to a named agent. `loop-verifier`, an agent that did not write the code, runs every acceptance criterion and records `PASS`, `PASS+NOTES` or `FAIL`. A `FAIL` goes back to the Worker. You merge with `/jk-loop:merge-approved`, which merges only a patch with a current pass.

<p align="center"><img src="docs/assets/flow-4.webp" alt="Step 4. Every Designer and Worker calls loop-next when it ends, and loop-next starts the next round." width="100%"></p>

**Every session ends by starting the next round.** A Designer or Worker calls `loop-next` when it ends, and `loop-next` runs the next round. Nothing runs on a timer. One `/jk-loop:start` keeps the Loop going until no card is left, or until you type `/jk-loop:start stop`.

Each session opens as a tab in [Orca](https://orca.dev), or in the terminal `LOOP_TERMINAL` names in `~/loop/config.sh` (`kitty`, `ghostty`, `foot` or `tmux`). You can watch any session and type into it.

<details>
<summary><b>The commands you use</b></summary>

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

</details>

<a name="install"></a>

<h2><img src="docs/assets/heading-install.webp" alt="Install" width="100%"></h2>

You need macOS, Linux or WSL2, Claude Code, and git.

1. Clone the repo.

   ```bash
   git clone git@github.com:Jiranon-K/agent-skills.git ~/Home/agent-skills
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

<details>
<summary><b>The example values to replace</b></summary>

| Placeholder | Means |
| --- | --- |
| `gitlab.example.com`, `example-team` | Your GitLab host and group |
| `workspace.example.com`, `APP-*`, `PB-*`, `ABC-*` | Your tracker URL and space keys, in `~/loop/workspace.md` |
| `project-a` / `web-app`, `project-b` / `project-b-web`, `project-b-api` | Your workspace folders and repos |
| `owner:you`, `your.username`, `@you` | Your MR label and usernames |

</details>

<a name="what-keeps-it-safe"></a>

<h2><img src="docs/assets/heading-gates.webp" alt="What keeps it safe" width="100%"></h2>

Sessions ask for no permission while they work. These limits hold instead:

- **A verdict covers one patch.** `loop-verdict` keys each verdict to the `git patch-id` of the branch. A new commit that changes the patch makes the verdict stale. A rebase that keeps the patch does not.
- **One script per risky action.** A Worker pushes only with `loop-push`, opens an MR only with `loop-mr`, and merges only through `loop-merge` inside `/jk-loop:merge-approved`.
- **An MR body that must be complete.** `loop-mr` sends nothing unless the description has Why, What changed, Scope, Blast Radius and Verification.
- **Deny lists.** `WORKER_DENY` and `DESIGNER_DENY` in `loop/bin/loop-run.sh` block force-push, merge, reset, reading `.env*`, and approving a spec.
- **Nobody approves their own design.** The Designer and the Worker cannot run `loop-spec approve`. You approve each spec, or a separate design-check session does when `LOOP_DESIGN_CHECK="agent"` is set.

> [!NOTE]
> The verifier runs inside the Worker's session. Its independence is a rule in the `jk-loop:work` skill, and the harness cannot enforce it.

Logs, state and summaries stay in `~/loop` on your machine and are never committed.

<a name="what-is-inside"></a>

<h2><img src="docs/assets/heading-inside.webp" alt="What is inside" width="100%"></h2>

| Folder | Count | Holds |
| :--- | :--- | :--- |
| [skills/](skills) | 5 | Skills in three buckets: productivity, design, personal |
| [plugins/jk-loop/](plugins/jk-loop) | 18 | The `jk-loop` plugin: the Loop skills, called as `/jk-loop:<name>` |
| [claude/agents/](claude/agents) | 14 | Subagents, one folder per category |
| [claude/rules/](claude/rules) | 7 | Code style, testing, explanation style, worktree commands, and three pstack rules |
| [loop/](loop) | 34 | The Loop runner, its scripts, and their tests |
| [scheduled/](scheduled) | 1 | The `daily-standup` task |
| [plugins.md](plugins.md) | 9 | Plugins to install with `claude plugin`. Their skills are not copied here |
| [docs/prompting-patterns.md](docs/prompting-patterns.md) | 11 | Prompts to copy. Reference only, never loaded |

<details>
<summary><b>All 34 Loop scripts</b></summary>

| Script | Owns |
| --- | --- |
| `loop-run.sh` | One round: clean up, triage, open Designers and Workers |
| `loop-next` | Starting the next round when a session ends |
| `loop-orca` | Opening, watching and closing every session, in Orca or in the terminal `LOOP_TERMINAL` names |
| `loop-state` | Each task's status, worktree path, session id, verdict and base branch |
| `loop-spec` | Design status, approval, and the decision log |
| `loop-ask` | One read-only question to a model from another vendor |
| `loop-heavy` | One heavy command at a time across Workers; logs wait and run seconds to `state/heavy.tsv`. `--once` reuses a recorded pass of the same command on the same committed files |
| `loop-e2e` | Lends the one e2e port to one browser run: serve, log in, run, stop; logs to `state/e2e.tsv` |
| `loop-timing` | Where a Worker spent its time, by phase, from its transcripts |
| `loop-push` | The only push a Worker can do |
| `loop-mr` | Opening and editing the MR |
| `loop-verdict` | Recording the verifier's verdict and checking that it is current |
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

Run the tests with `for t in loop/test/*.test.sh; do bash "$t"; done`.

</details>

<details>
<summary><b>All 23 skills</b></summary>

| Bucket | Skill | What it does |
| --- | --- | --- |
| productivity | `team-context` | Interviews you and saves who is who per team |
| productivity | `deslop` | Removes AI-generated slop from the branch's diff |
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

</details>

<details>
<summary><b>All 14 agents</b></summary>

| Category | Agents |
| --- | --- |
| engineering | `frontend-dev` `backend-dev` `minimal-fix` `docs-writer` `codebase-guide` `code-reviewer` `git-helper` `auth-engineer` `loop-reviewer` `loop-verifier` |
| design | `ui-designer` |
| testing | `e2e-tester` `test-results-analyzer` |
| security | `security-reviewer` |

The Loop starts nine of them by name: `frontend-dev`, `backend-dev`, `minimal-fix`, `docs-writer`, `e2e-tester`, `codebase-guide`, `security-reviewer`, `loop-reviewer`, and `loop-verifier`.

Most agents are adapted from [msitarzewski/agency-agents](https://github.com/msitarzewski/agency-agents). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

</details>

<a name="questions"></a>

<h2><img src="docs/assets/heading-faq.webp" alt="Questions" width="100%"></h2>

<details>
<summary><b>Can I take only the Loop skills?</b></summary>

Yes. Install the plugin from this repo's marketplace:

```
/plugin install jk-loop --marketplace Jiranon-K/agent-skills
```

The plugin carries the example values. The Loop still needs the scripts under `loop/`, which `scripts/install.sh` links into `~/loop/bin`.

</details>

<details>
<summary><b>Which models does the Loop use?</b></summary>

The Designer, the Worker and triage run Sonnet at medium effort. Both sessions start with `CLAUDE_CODE_SUBAGENT_MODEL=sonnet` and `CLAUDE_CODE_SUBAGENT_EFFORT=high`, so a subagent that names no model or effort runs on Sonnet at high effort. A design-check session runs Sonnet at high effort. The design judge runs at every risk and comes from another vendor through `loop-ask`, with Claude Sonnet as the second judge for `risk:high` and as the fallback below it. Change a session's model in `loop/bin/loop-run.sh`: the defaults in `open_session` for the Designer and the Worker, `SESSION_EFFORT` in `start_design_check` for the design check.

</details>

<details>
<summary><b>Does anything run while I am away?</b></summary>

Only the chain you started. Nothing in the Loop runs on a timer. Each round starts because you typed `/jk-loop:start` or because a session ended and called `loop-next`. `/jk-loop:start stop` pauses the chain. Sessions already open keep working, and no new round starts until `/jk-loop:start resume`.

</details>

<details>
<summary><b>Does it work on Windows?</b></summary>

Inside WSL2. `/jk-loop:setup` tells you how to get there when you run it on Windows itself.

</details>

<details>
<summary><b>I want to work a ticket by hand, without the Loop</b></summary>

These are the steps I run in one session, in order. Step 4 is for big work only.

| # | Stage | Run |
| --- | --- | --- |
| 1 | Understand the ticket | `/pstack:teach <ticket>` |
| 2 | Stress-test the plan | `/mattpocock-skills:grilling` |
| 3 | Write the spec | `/mattpocock-skills:to-spec` |
| 4 | Split into tickets | `/mattpocock-skills:to-tickets` |
| 5 | Build from the spec | `/mattpocock-skills:implement-spec` |
| 6 | Review the diff | `/mattpocock-skills:code-review` |

</details>

<details>
<summary><b>How are the images made?</b></summary>

The mascots and signboards are generated with the image tool of the Codex CLI. [docs/assets/cast.webp](docs/assets/cast.webp) is the character sheet, passed as the reference image so the six stay the same in every picture. They are drawn on flat green, and `scripts/readme-cutout.py` makes that transparent. [docs/assets/mascots.md](docs/assets/mascots.md) holds the prompts.

`python3 scripts/readme-art.py --fonts <folder>` draws the four flow diagrams in code, so every command name is spelled right, and sets the crew on top. The folder holds two open fonts, `Bangers-Regular.ttf` and `JetBrainsMono-ExtraBold.ttf`. It needs Pillow. [docs/assets/design-philosophy.md](docs/assets/design-philosophy.md) describes the style.

</details>

<details>
<summary><b>What else runs on a schedule?</b></summary>

`daily-standup`, at 17:47 Monday to Friday. It writes the standup for Discord one line per card. `card-digest.sh` gathers each card's evidence first (Loop designs and specs, commits on every branch, merged MRs, sessions that name the card), so a card is never lost among a day of sessions.

</details>

---

<p align="center"><sub>MIT license. Agents and rules are adapted from MIT-licensed sources. See the <a href="THIRD_PARTY_NOTICES.md">notices</a>.</sub></p>
