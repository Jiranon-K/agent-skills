---
name: verify-next
description: User-run. Walks the user through the Loop MRs that wait for them, one at a time - shows the test results and pictures the agents left, asks passed or not, merges on a pass, sends it back to its Worker on a fail, then takes the next. Usage `/jk-loop:verify-next [TASK_KEY]`. Only run when the user invokes it.
disable-model-invocation: true
---

# Verify next (user-run)

One card at a time, on this machine, also a card a helper machine built. The user decides on the results the agents left, and tests only what they ask to test. Reply in Thai, short.

The steps of other skills used here live in `~/.claude/skills/jk-loop/skills/<name>/SKILL.md`. The `Skill` tool refuses `e2e` and `merge-approved`: `Read` the file and follow it.

1. **The queue**: run `~/loop/bin/loop-queue list`, exactly that command. It prints the oldest wait first. Say how many wait and take the first, or the task the user named. Nothing waits: say so and stop. By `gate=`:
   - `READY`, `WAITING needs:e2e…` or `BLOCKED` on the verdict alone: take it. On a verdict block the results do not cover the newest code, so step 3 tests it again. Say before the test that a pass needs the user's own words on what they checked (`merge-approved`, `loop-verdict owner`).
   - Any other `WAITING` or `BLOCKED`: do not test it now. Keep its reason for the end and take the next.
   - A task in `ui-review` has no MR yet and is not in this queue. Name those (`~/loop/bin/loop-state list ui-review`) at the end.
2. **Introduce the card**: its name as a link, the MR, the machine that built it, what changed in one or two sentences, what the agents decided for the user (the `ตัดสินใจแทนคุณ` part of `~/.claude/skills/jk-loop/skills/explain/SKILL.md`, from the same sources), and what to look at, one line per acceptance criterion.
3. **Show the results**: read the first table of `## Verification` in the MR (`glab mr view`) and the verdict (`~/loop/state/verdict-<task>.md`, or the note on the MR). Show one table in Thai: criterion, result, where it ran, proof, with the pictures of the UI rows. Run nothing again. A row that says `not tested` stays `ไม่ได้ทดสอบ` with its reason and the one step that would show it. When the table and the verdict disagree, say so first.
   Test only in these cases: the verdict does not cover the newest code, the MR has no results table, or the user picks `ขอลองเอง` in step 4. Then:
   - `ui=yes`: follow `e2e` from its step 1 to 7. The user watches the window.
   - `ui=no`: open no window. Follow the Skill `jk-loop:test-login` for a backend API and run each criterion yourself on the MR's head, with the Bruno CLI against the task's local server, or with the repo's tests where no API shows it. `~/loop/bin/loop-preview <task>` makes the worktree at the newest pushed commit even when its server cannot start. Install the dependencies in that worktree when the branch needs its own (a Python `.venv` is never borrowed from the main checkout). Reuse the verifier's checks in `~/loop/state/verify-<task>/`: for a card of a helper, copy its scripts from the same folder there with `scp` (ssh target in `LOOP_HELPERS`), and read them before you run them. Show one table: criterion, what ran, result. What could not run is `ไม่ได้ทดสอบ` with the reason, never a pass.
4. **Ask** with `AskUserQuestion`: `<KEY> ผ่านไหม`, options `ผ่าน`, `ไม่ผ่าน`, `ขอลองเอง`, `ข้ามไปก่อน`. The user can type `หยุด` instead. For `ผ่าน`, say in its description where the MR goes: merged into its Epic branch, or handed to the merge rota (`~/loop/bin/loop-state target <task>`). Never answer for the user, and never read silence or a passed run as `ผ่าน`.
   - **ผ่าน**: this is the merge request for this one MR. Follow `merge-approved <task>` to its end. When it refuses, report the reason and go on to the next card.
   - **ไม่ผ่าน**: ask what is wrong unless the user already said it. Write `~/loop/state/failed-<task>.md`: the user's words first, then the criterion, the steps, what was expected and what was seen, in text only, because pictures do not travel to a helper. Run `~/loop/bin/loop-preview stop <task>`, then `~/loop/bin/loop-queue back <task> ~/loop/state/failed-<task>.md`. The Worker fixes it and the card returns to this queue. When it refuses, nothing changed: give the reason, and for a card with no session or no worktree offer to fix it here.
   - **ขอลองเอง**: do the test of step 3, then ask again.
   - **ข้ามไปก่อน**: run `~/loop/bin/loop-preview stop <task>` and change nothing.
   - **หยุด**: the same, then go to step 6.
5. **Next card**: check that no window or dev server of the last card runs, then go on at step 2 with the next line of the list. Do not run a card twice in one walk.
6. **End** with one list: each card as a link and what happened to it (merged, with the rota, back with its Worker, skipped, not testable and why).
