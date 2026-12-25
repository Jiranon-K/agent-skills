---
name: verify-next
description: User-run. Walks the user through the Loop MRs that wait for their own test, one at a time - opens the e2e, asks passed or not, merges on a pass, sends it back to its Worker on a fail, then takes the next. Usage `/jk-loop:verify-next [TASK_KEY]`. Only run when the user invokes it.
disable-model-invocation: true
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/verify-next/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/verify-next/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/verify-next/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/verify-next/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Verify next (user-run)

One card at a time, on this machine, also a card a helper machine built. The user's own test decides. Reply in Thai, short.

The steps of other skills used here live in `~/.claude/skills/jk-loop/skills/<name>/SKILL.md`. The `Skill` tool refuses `e2e` and `merge-approved`: `Read` the file and follow it.

1. **The queue**: run `~/loop/bin/loop-queue list`, exactly that command. It prints the oldest wait first. Say how many wait and take the first, or the task the user named. Nothing waits: say so and stop. By `gate=`:
   - `READY`, `WAITING needs:e2e…` or `BLOCKED` on the verdict alone: test it. On a verdict block, say before the test that a pass needs the user's own words on what they checked (`merge-approved`, `loop-verdict owner`).
   - Any other `WAITING` or `BLOCKED`: do not test it now. Keep its reason for the end and take the next.
   - A task in `ui-review` has no MR yet and is not in this queue. Name those (`~/loop/bin/loop-state list ui-review`) at the end.
2. **Introduce the card**: its name as a link, the MR, the machine that built it, what changed in one or two sentences, what the agents decided for the user (the `ตัดสินใจแทนคุณ` part of `~/.claude/skills/jk-loop/skills/explain/SKILL.md`, from the same sources), and what to look at, one line per acceptance criterion.
3. **Test it**:
   - `ui=yes`: follow `e2e` from its step 1 to 7. The user watches the window.
   - `ui=no`: open no window. Follow the Skill `jk-loop:test-login` for a backend API and run each criterion yourself on the MR's head, with the Bruno CLI against the task's local server, or with the repo's tests where no API shows it. `~/loop/bin/loop-preview <task>` makes the worktree at the newest pushed commit even when its server cannot start. Install the dependencies in that worktree when the branch needs its own (a Python `.venv` is never borrowed from the main checkout). Reuse the verifier's checks in `~/loop/state/verify-<task>/`: for a card of a helper, copy its scripts from the same folder there with `scp` (ssh target in `LOOP_HELPERS`), and read them before you run them. Show one table: criterion, what ran, result. What could not run is `ไม่ได้ทดสอบ` with the reason, never a pass.
4. **Ask** with `AskUserQuestion`: `<KEY> ผ่านไหม`, options `ผ่าน`, `ไม่ผ่าน`, `ข้ามไปก่อน`, `หยุดแค่นี้`. For `ผ่าน`, say in its description where the MR goes: merged into its Epic branch, or handed to the merge rota (`~/loop/bin/loop-state target <task>`). Never answer for the user, and never read silence or a passed run as `ผ่าน`.
   - **ผ่าน**: this is the merge request for this one MR. Follow `merge-approved <task>` to its end. When it refuses, report the reason and go on to the next card.
   - **ไม่ผ่าน**: ask what is wrong unless the user already said it. Write `~/loop/state/failed-<task>.md`: the user's words first, then the criterion, the steps, what was expected and what was seen, in text only, because pictures do not travel to a helper. Run `~/loop/bin/loop-preview stop <task>`, then `~/loop/bin/loop-queue back <task> ~/loop/state/failed-<task>.md`. The Worker fixes it and the card returns to this queue. When it refuses, nothing changed: give the reason, and for a card with no session or no worktree offer to fix it here.
   - **ข้ามไปก่อน**: run `~/loop/bin/loop-preview stop <task>` and change nothing.
   - **หยุดแค่นี้**: the same, then go to step 6.
5. **Next card**: check that no window or dev server of the last card runs, then go on at step 2 with the next line of the list. Do not run a card twice in one walk.
6. **End** with one list: each card as a link and what happened to it (merged, with the rota, back with its Worker, skipped, not testable and why).
