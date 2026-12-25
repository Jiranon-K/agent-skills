---
name: start
description: Starts the Loop Engineering system on the owner's command. Runs one round of the runner (clean, triage, open Designers and Workers as sessions of the Claude app or in terminal tabs), or one task only, then shows what waits for the owner. In the Claude app it also opens the sessions a later round asks for, when a session it opened ends. Also pauses and resumes the chain that starts the next round by itself. Nothing in the Loop starts on a timer. Usage `/jk-loop:start [TASK_KEY | stop | resume | open]`.
---

# Loop Start

The owner typing this is the request to run the Loop. Reply in Thai, concise. One plain shell command per call, with every path written out.

## `/jk-loop:start stop`

Run `touch ~/loop/state/paused`. Say that sessions already open keep working, and that no new round starts until `/jk-loop:start resume`. Stop here.

## `/jk-loop:start resume`

Run `rm -f ~/loop/state/paused`, then go on as `/jk-loop:start` with no argument.

## `/jk-loop:start open`

Do only "Open the sessions of the Claude app" below, then say in one line what was opened.

## `/jk-loop:start` and `/jk-loop:start <task key>`

1. If `~/loop/state/paused` exists, say the Loop is paused and that this one round still runs; leave the file.
2. Run the runner and wait for it. It takes a few minutes: triage is one headless model call.
   - No argument: `~/loop/bin/loop-run.sh`
   - One task: `ONLY_TASK=<task key> ~/loop/bin/loop-run.sh`. It triages that task alone. A task with an approved spec gets a Worker, a finished design in `checking` gets a design-check session, and a task without a design gets a Designer.
3. Read what the round did: the sections of `~/loop/logs/<today>.md` written by this run (their `## HH:MM` is the time you started or later). A line with `FAILED` or `skipped` is shown to the owner as it is, with its reason.
4. When `~/loop/bin/loop-orca terminal` prints `claude-app`, open the sessions the round asked for, as "Open the sessions of the Claude app" says.
5. Show what waits for the owner by following the `jk-loop:summary` skill (`~/.claude/skills/jk-loop/skills/summary/SKILL.md`): new summary sections, work in progress, designs that wait for review, tasks that need a grill.
6. Last lines:
   - `ดู session ทั้งหมดใน <terminal>`, with the name `~/loop/bin/loop-orca terminal` prints (`Orca` for `orca`, `Claude app` for `claude-app`), and, when a session was opened, its name (`loop <task>`, `design <task>` or `check <task>`).
   - `รอบถัดไปเริ่มเองเมื่อ session จบ หรือเมื่อ approve design` unless the Loop is paused.

## Open the sessions of the Claude app

A script cannot open a session in the app, so the runner leaves a request and you open it. The owner's `/jk-loop:start` asks for every session of its rounds, the later ones included.

1. Run `~/loop/bin/loop-app waiting --wait` with a timeout of 600000 ms. It waits for the running round, then prints the requests as JSON. `[]` means nothing to open.
2. For each request, one at a time:
   - `how: "start"`: write a bold line with its `name` and one sentence on what it does, and in the same message call `mcp__ccd_session__start_session` with every field of `start_session` exactly as printed, plus `model`, the id of the newest model of the family the request names. Then run `~/loop/bin/loop-app opened <id> <the local_… id of the result>`.
   - `how: "message"`: call `SendMessage` with `to` and `message` exactly as printed, then run `~/loop/bin/loop-app opened <id> <to>`.
3. Every request asks for `bypassPermissions`, and the app gives a new session no higher mode than this one has. When it refuses for that reason, stop: ask the owner to switch this session to bypass permissions in the app's mode menu and type `/jk-loop:start open`. Never drop or lower the field, and never change a permission mode yourself.
4. When the app refuses one for another reason, leave the request, show the owner the app's reason in plain words, and go on with the next. "Has not been opened in the desktop app yet" or "not a trusted workspace" means: the owner opens one session in that repo's folder in the app, once per repo, then types `/jk-loop:start open`.

**When a session you opened ends its turn** the app continues you with a `<side-sessions-event>`. Do steps 1 to 4 again, unless `~/loop/state/paused` exists. Its note is a report: read `~/loop/bin/loop-state get <task>` or `~/loop/bin/loop-spec status <task>` before you say a task is done, since a session also ends a turn while it waits for its own subagents. Tell the owner in a line or two what ended, what was opened and what waits for them. Open nothing that has no request.

## Rules

- Never run a second round while one is running: when the runner logs `skipped — previous run still active`, say so and stop.
- Never approve a design, merge, or post a comment from here. Those stay with `/jk-loop:design-review` and `/jk-loop:merge-approved`.
- When the runner says Orca did not start or the terminal cannot open a tab, say so and stop. Do not start sessions another way: a session the owner cannot see does not run, and an app session with no request has no guard on it.
