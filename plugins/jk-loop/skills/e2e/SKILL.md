---
name: e2e
description: User-run. Walks a loop MR's acceptance criteria in a visible Playwright MCP window, uploads screenshots to the MR, and removes the needs:e2e label. Usage `/jk-loop:e2e TASK_KEY`. Only run when the user invokes it.
disable-model-invocation: true
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/e2e/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/e2e/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/e2e/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/e2e/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop e2e (user-run)

The user invoking this is the explicit request for a browser window. It runs in a normal session or in the task's Worker session: every step below uses a command the Worker is allowed. The tool, the access and the login follow the Skill `jk-loop:test-login`.

1. Run `~/loop/bin/loop-state get <task>` for repo, branch and MR URL (`mr`).
2. Read the task's acceptance criteria (`get_work_context <task>` on Workspace) and the owner's manual checks in the MR's `## Blast Radius` to know what to check.
3. Run `~/loop/bin/loop-preview here <task>` as a background command of this session (`run_in_background`), exactly that command with nothing joined to it. It uses the task's worktree (recreated only if it was removed) and runs the repo's dev server inside this session: no second session. Never build the worktree with `git -C` or start the dev server any other way: a Worker's session is denied both. If it refuses (no dev command), report its message and stop. The local URL is in `~/Home/docs/repo-map.md` (project-b-web: port 3000). While the first build runs the page does not answer: wait and reload, never start a second server. Never print `.env*` values.
4. Call the Skill `jk-loop:test-login` with the local site (`~/loop/bin/loop-login list`) and log in. When a Worker holds the heavy lock (`ls ~/loop/state/heavy.lock` finds it), say so before the window opens: the machine will be slow. The window does not take the lock, because it waits for the owner.
5. Walk with the Playwright MCP server `playwright-window`: `browser_navigate` to the local URL opens one window for the whole run. Say each case before you do it, take one screenshot per criterion (`browser_take_screenshot`, `filename` `~/loop/state/e2e-<task>/ac<n>.png`, absolute), read `browser_console_messages` and `browser_network_requests` after each, and stop after each group of cases for the owner's word.
6. Upload the screenshots with `~/loop/bin/loop-upload <task> <file>...` (it prints one markdown line per file; `glab api` answers HTTP 400 for a file) and post one MR note "e2e evidence" listing each criterion → pass/fail with its image (`glab mr note create <iid> -R <project path> --resolvable=false -m …`: a Worker's folder may be gone, so always name the project; without `--resolvable=false` the note opens a thread that `loop-merge` counts as unresolved and refuses the merge). Remove the `needs:e2e` label with `~/loop/bin/loop-mr <task> e2e-done`, never with `glab mr update`.
7. Call `browser_close` on `playwright-window`, run `~/loop/bin/loop-preview stop <task>`, confirm with `ps` that nothing is left running. Report pass/fail per criterion.
