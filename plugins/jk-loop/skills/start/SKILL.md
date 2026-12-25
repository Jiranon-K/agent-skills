---
name: start
description: Starts the Loop Engineering system on the owner's command. Runs one round of the runner (clean, triage, open Designers and Workers in terminal tabs), or one task only, then shows what waits for the owner. Also pauses and resumes the chain that starts the next round by itself. Nothing in the Loop starts on a timer. Usage `/jk-loop:start [TASK_KEY | stop | resume]`.
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/start/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/start/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/start/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/start/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop Start

The owner typing this is the request to run the Loop. Reply in Thai, concise. One plain shell command per call, with every path written out.

## `/jk-loop:start stop`

Run `touch ~/loop/state/paused`. Say that sessions already open keep working, and that no new round starts until `/jk-loop:start resume`. Stop here.

## `/jk-loop:start resume`

Run `rm -f ~/loop/state/paused`, then go on as `/jk-loop:start` with no argument.

## `/jk-loop:start` and `/jk-loop:start <task key>`

1. If `~/loop/state/paused` exists, say the Loop is paused and that this one round still runs; leave the file.
2. Run the runner and wait for it. It takes a few minutes: triage is one headless model call.
   - No argument: `~/loop/bin/loop-run.sh`
   - One task: `ONLY_TASK=<task key> ~/loop/bin/loop-run.sh`. It triages that task alone. A task with an approved spec gets a Worker, a finished design in `checking` gets a design-check session, and a task without a design gets a Designer.
3. Read what the round did: the sections of `~/loop/logs/<today>.md` written by this run (their `## HH:MM` is the time you started or later). A line with `FAILED` or `skipped` is shown to the owner as it is, with its reason.
4. Show what waits for the owner by following the `jk-loop:summary` skill (`~/.claude/skills/jk-loop/skills/summary/SKILL.md`): new summary sections, work in progress, designs that wait for review, tasks that need a grill.
5. Last lines:
   - `ดู session ทั้งหมดใน <terminal>`, with the name `~/loop/bin/loop-orca terminal` prints (`Orca` for `orca`), and, when a session was opened, its name (`loop <task>`, `design <task>` or `check <task>`).
   - `รอบถัดไปเริ่มเองเมื่อ session จบ หรือเมื่อ approve design` unless the Loop is paused.

## Rules

- Never run a second round while one is running: when the runner logs `skipped — previous run still active`, say so and stop.
- Never approve a design, merge, or post a comment from here. Those stay with `/jk-loop:design-review` and `/jk-loop:merge-approved`.
- When the runner says Orca did not start or the terminal cannot open a tab, say so and stop. Do not start sessions another way: a session the owner cannot see does not run.
