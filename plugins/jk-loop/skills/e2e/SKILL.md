---
name: e2e
description: User-run. Walks a loop MR's acceptance criteria in a visible Playwright window, uploads screenshots and the trace to the MR, and removes the needs:e2e label. Usage `/jk-loop:e2e <task key>`. Only run when the user invokes it.
disable-model-invocation: true
---

# Loop e2e (user-run)

The user invoking this is the explicit request for a browser window. It runs in a normal session or in the task's Worker session: every step below uses a command the Worker is allowed. The tool, the access and the login follow the Skill `jk-loop:test-login`.

1. Run `~/loop/bin/loop-state get <task>` for repo, branch and MR URL (`mr`).
2. Read the task's acceptance criteria (`get_work_context <task>` on Workspace) and the handoff comment's "ขั้นตอนต่อไป" to know what to check.
3. Run `~/loop/bin/loop-preview here <task>` as a background command of this session (`run_in_background`), exactly that command with nothing joined to it. It uses the task's worktree (recreated only if it was removed) and runs the repo's dev server inside this session: no second session. Never build the worktree with `git -C` or start the dev server any other way: a Worker's session is denied both. If it refuses (no dev command), report its message and stop. The local URL is in `~/Home/docs/repo-map.md` (project-b-web: port 3000). While the first build runs the page does not answer: wait and reload, never start a second server. Never print `.env*` values.
4. Call the Skill `jk-loop:test-login` with the local site (`~/loop/bin/loop-login list`) and log in. A repo with its own auth setup logs in through it, and its window is the specs run headed (without the repo's headless switch, not through `loop-heavy`) in place of step 5's `loop-browser` window: each test opens its own browser context, with trace and video on for the tests and off for the setup. When a Worker holds the heavy lock (`ls ~/loop/state/heavy.lock` finds it), say so before the window opens: the machine will be slow. Run the branch's own specs for this change first, headless, through `~/loop/bin/loop-heavy`. The window does not take the lock, because it waits for the owner.
5. `~/loop/bin/loop-browser <task> open <site> <path> --window`, then `tracing-start`. One window for the whole run. Say each case before you do it, take one screenshot per criterion (`screenshot --filename=ac<n>.png`, saved in `~/loop/state/e2e-<task>/`), check `console error` and `requests` after each, and stop after each group of cases for the owner's word. End with `tracing-stop` and `loop-browser <task> trace-zip`.
6. Upload the screenshots and `trace.zip` with `~/loop/bin/loop-upload <task> <file>...` (it prints one markdown line per file; `glab api` answers HTTP 400 for a file) and post one MR note "e2e evidence" listing each criterion → pass/fail with its image (`glab mr note create <iid> -R <project path> --resolvable=false -m …`: a Worker's folder may be gone, so always name the project; without `--resolvable=false` the note opens a thread that `loop-merge` counts as unresolved and refuses the merge). Remove the `needs:e2e` label with `~/loop/bin/loop-mr <task> e2e-done`, never with `glab mr update`.
7. Run `~/loop/bin/loop-browser <task> close` and `~/loop/bin/loop-preview stop <task>`, confirm with `ps` that nothing is left running. Report pass/fail per criterion.
