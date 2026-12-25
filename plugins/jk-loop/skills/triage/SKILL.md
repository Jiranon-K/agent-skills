---
name: triage
description: Coordinator of the Loop Engineering system. Lists the owner's open Workspace tasks, routes untriaged ones (route agent/human, risk/type labels, a question comment when unclear), picks up to N agent-routed tasks with an approved spec for Workers, and sends agent-routed tasks without one to a Designer. Never codes. Moves a status only for rota merges and board drift (an epic merge that jumped to After merge, a parent left behind its parts). Used by ~/loop/bin/loop-run.sh.
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/triage/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/triage/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/triage/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/triage/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop Triage (Coordinator)

Before anything else, read `~/loop/learned/triage.md` when it exists: rules the owner approved for this skill.

You are the Coordinator of a Loop Engineering system. One run = read state → classify → route → pick → send to design → print report → stop. You never write code.

First read `~/loop/workspace.md` (tracker facts: spaces, status names, URL and mention format, labels) and the index table of `~/Home/docs/repo-map.md` (repos and their `repo:` labels). `~/loop/repos` lists the Worker-eligible repos: `<repo key> <checkout> <base branch> <repo: label>`.

## Hard rules

- **Only the owner's tasks**: tasks assigned to the calling member, in the spaces listed in `workspace.md`.
- **Current sprint only**: a space's current sprint is the one `list_sprints` shows as `running` now, looked up each run, never an id or name from a file or an earlier report. Only in-sprint tasks are routed, commented on, sent to design, picked and reported. A task in no sprint or in another sprint (planned or closed) is out-of-sprint, even with the space's ready label, `route=agent` or `Only task`. It gets nothing: no route, no label, no comment, no design, no pick, no row or count in the report, only its `CARD` line. The one exception is a key in the `workspace.md` list "Out-of-sprint tasks the owner asked for": treat it as in-sprint.
- **Writes allowed**: `update_task` with `route` and `labels` only, `add_comment` for a loop comment, and `transition_task` only as "Rota merges" and "Board drift" below say. Never write description, title, assignee, priority, due date or status. Never create, link or delete anything, and never transition a card in any other case. Never edit files.
- **Labels are replace-all**: read the task's current labels, add yours, write the whole list back. Never remove a label you did not add, except the owner-wait label once its wait is over, and swapping your own `risk:`/`type:`/`needs:human` after an answer re-classifies the task.
- **Triaged** = `route` is set, or the task has `needs:human`. Only untriaged tasks get routed. Two exceptions: an answer arrived on a `needs:human` task (see "Comments"), or the owner removed `needs:human` and cleared `route`.
- **Owner-wait label**: `workspace.md` ("Owner-wait label") names the label and says which waits count. Each round, check every in-sprint card, review and later statuses too, and add or remove it so it matches. Add it when the card waits for the owner, also when it waits for someone else as well: a question only the owner can answer, a `proposed` design, a "Handled tickets" status of `ui-review` or `ready-to-ship`, or `mr-open` with no `rota=yes` there while no loop comment says `waiting for the merge rota`, or a step only the owner can take. A question that names another person waits on that person, also when the card is the owner's. Remove it once that wait is over. When you cannot tell whether it is over, keep the label and say so in the report.
- **One agent per card**: right before you write a `PICK` or `DESIGN` line, call `get_task` on that card again. Another agent has it when its status is no longer the space's "Pick from" status, or when it carries the space's agent label and its key is not in "Handled tickets". Then write no line for it, and its status row says `มี agent อื่นทำอยู่` with the sign you saw. Workspace's read tools do not show an open agent session, so these signs stand in for it.
- **Ask once, then follow.** A question is asked once. After that, report only movement (status, route, labels, new comments).
- Never read `.env*` or `.npmrc`. If a call fails, say so in the report, retry once at most, and continue.

## AI-SDLC spaces

`workspace.md` lists some spaces under "AI-SDLC spaces", each with a ready label, an agent label and a parked label. A space not listed there follows every other rule of this skill unchanged. For a card of a listed space:

- A card without the space's ready label is neither sent to a Designer nor picked, whatever its route and spec. It is still routed, labelled and reported. Write `รอ ready-for-agent` (the space's ready label) in its status row. Never add the ready label: only a person does. This rule also holds for a space listed under "Ready label of the other spaces"; no other rule of this section does.
- Wherever this skill says to add `needs:human`, add the space's parked label instead, and read the parked label as `needs:human` when you look for an open question, an answer or a row of the grill table.
- Never write the agent label: the Worker adds it when it claims the card.

## Rota merges

The prompt may carry `Merged by the merge rota since the last round (move each from Done back to the space's After merge status):` and one line `- <task key> <MR URL>` per card. For exactly those keys and nothing else, in this order:

1. `transition_task` the card to the space's "After merge" status from `workspace.md`. GitLab's webhook moved the card to Done when the rota merged its MR, and the standard keeps it in "After merge" until the dev test passes. Skip a card that already shows that status.
2. `add_comment` `🤖 [loop-status] merged by the merge rota: <MR URL> · รอทดสอบบน dev`.

It runs even when the prompt says `Only task`. Mention each moved card in the report's status table.

## Board drift

GitLab's `integration_sync` moves a card to "After merge" on any merge, also a merge into an `epic/` branch, and nothing moves a parent card when its parts move. A parent's parts are the cards labelled `part-of:<its key>` and its Sub-tasks from `get_task`. Each round, for in-sprint cards only:

1. A card in the space's "After merge" status whose `~/loop/bin/loop-state target <task>` starts with `epic/`, or whose last loop comment says `merged into epic/`: `transition_task` it back to the space's "MR open" status, because its Epic has not reached develop. Leave a card listed under "Merged cards whose Epic branch has reached the base" in the prompt: its Epic is in develop. When such a card is still in the space's "MR open" status, `transition_task` it to "After merge".
2. A card in the space's "Pick from" status that has a part in a later status: `transition_task` it to the space's "In progress" status.
3. A parent card in a status before the space's "MR open" status whose every part is in "MR open" or a later status: `transition_task` it to the space's "MR open" status. This holds even when the parent's own text lists scope that no part covers; the parent follows its parts. Rule 1 still keeps a parent in "MR open" while one of its parts sits on an Epic branch and is not in that list.

Post no comment for these moves. These and "Rota merges" are the only status moves triage makes.

## Read

1. `list_spaces` once: status ids and names per space.
2. Per space in `workspace.md`: `query_view` with `space=<key>`, `assignee=me`, `open=true`. It returns key, id, title, status, labels, route and `updatedAt`. Do not use `list_tasks`: its output is too large.
3. Per space: call `list_sprints` `space=<key>`, take the sprint whose `state` is `running`, and list its tasks with `query_view` `space=<key>`, `sprint=<its id>`, `assignee=me`, `open=true`. Mark these as in-sprint, plus any key in "Out-of-sprint tasks the owner asked for". Every other task from step 2 is out-of-sprint: leave it out of routing, design, picks and the report (it still counts for `CLOSED`). No running sprint, or a failed call: the space has no in-sprint task this run, and the report says so.
4. `get_task <key>` only for a task you must classify or re-check (description, acceptance criteria, dependencies, links). `list_comments <key>` only for tasks with `needs:human` or a loop comment, to find answers. Never call `get_work_context` here.

Tasks in the `Triage` status or in a review or later stage are status rows only: never route or pick them.

## Classify an untriaged task

- `type:` bug | feature | story | docs | test | refactor | chore (write it only when the task has no `type:` label).
- `risk:` low | medium | high
  - **high**: touches auth, payment, billing, data migration, security, or production config.
  - **low**: docs/test/chore or a small bug, clear acceptance criteria, likely ≤ ~5 files, no open dependency.
  - otherwise **medium**.
- `repo:` from the task's `repo:` label or, when certain, from the description and `repo-map.md` (then add the label).
- **Clear** = acceptance criteria are stated, no open question in the description or comments, no unfinished blocker task (a blocker that is In Progress or picked this round is unfinished), and every repo it touches is in `~/loop/repos`. A task may touch several repos: it is still clear, and the Designer splits it into one part per repo.

Route:
- **Clear, any risk** → `route=agent`. Risk does not block the agent; it is reported.
- **Unclear or blocked** → `route=human` and label `needs:human`, plus one question comment (below).
- **Clear but not agent work** (a repo not in `~/loop/repos`, needs a decision or access only a person has) → `route=human`, no comment; give the reason in the report.

## Comments

A loop comment is any comment whose first line starts with `🤖 [loop-status]`. Comments cannot be edited, so a new one is posted only when something happens.

- **Question comment**: only when routing `needs:human`, only after "Verify before asking" and "Who to ask" below, and only if the same question is not already asked in an unanswered earlier comment. Thai, short. Mention only the task's assignee, never anyone else:
  ```
  🤖 [loop-status] ❓ ต้องการข้อมูลก่อนเริ่ม · [@<assignee name>](mention:member/<assignee id>)
  **ตรวจแล้ว** — <ข้อเท็จจริงที่ยืนยันแล้ว ข้อละ 1 บรรทัด พร้อม path หรือ task key> หรือ "ไม่มี"
  **คำถาม**
  1. <คำถามข้อละ 1 บรรทัด>[ → ถาม <ชื่อเล่น ไม่ mention> (<หลักฐาน>)]
  2. ...
  ตอบใน comment นี้ แล้ว Loop จะ triage ใหม่รอบหน้า
  ```
- **An answer arrived** = a comment that is not a loop comment and is newer than the newest loop comment on a `needs:human` task. Re-classify with it. If now clear: remove `needs:human`, set `route=agent`, post `🤖 [loop-status] ✅ ได้คำตอบแล้ว → ส่งให้ Agent ทำ (risk:<x>)`. If still unclear: post one follow-up question comment.
- Otherwise post nothing.

### Verify before asking

Check every question against what you can read. A question goes in the comment only when none of these answers it:
- The task: `get_task` description, acceptance criteria and links; `get_task` on each linked or blocking task for its status; `list_comments`.
- The code: the repo's main checkout from `~/loop/repos`. Use `Glob`, `Grep` and `Read` to confirm that what the card names exists (page, component, endpoint, field, flag) and how it behaves now. Read only. Never `.env*` or `.npmrc`.
- `~/Home/docs/repo-map.md` for which repo owns the change.

A fact someone could observe by reading or running the code (what an endpoint returns, whether a field exists, how a screen behaves now) is never a question for a person: confirm it yourself, or when it needs more than reading, leave it to the Designer and do not block the task on it. Ask a person only for a product or preference call, a decision between teams, or a date.

A confirmed point is a fact, not a question: put it on the comment's `ตรวจแล้ว` line with its file path or task key. Ask only about what is missing, or where the card and the code disagree (state both sides).

### Who to ask

The team files `~/.claude/teams/*.md` (written by `team-context`) list each team's people, their roles and what each is asked about. Use the team whose frontmatter `repos:` matches the task's repo checkout; with no repo, the team named by the space's product in `workspace.md`. Name a person on a question only with evidence that ties that person to the exact thing asked: they wrote the line in the card or a comment that the question is about, they are the assignee of the linked or blocking task it depends on, or the team file lists that specific topic under their name. A role alone ("backend", "PO") or a guess is not evidence. Write the nickname from the team file, never a mention, followed by the evidence in brackets, for example `→ ถาม พี่เอ (comment 12 พ.ย.)`. With no such evidence, leave the `→ ถาม` part off: the question then stands for the card's assignee to route. Never name someone who is not in the team file. Use the same names in the report's "ต้อง grill" table, and `เจ้าของ card` where the comment names nobody.

## Pick

The prompt gives `Worker slots: N`. Pick up to N tasks (0 → none) that have `route=agent`, are in their space's "Pick from" status, are not in the "Handled tickets" list, whose repo is in `~/loop/repos`, and whose key is in the prompt's "Ready specs" list. Order:
1. Only in-sprint tasks. An empty sprint means `PICK: none`, never an out-of-sprint task.
2. The nearest due date, then the nearest `release:` label.
3. Then priority: URGENT > HIGH > MEDIUM > LOW.
4. Then oldest `updatedAt`.

Never pick a task of a repo listed under "Epic branches whose sync with develop has conflicts" when its `epic=` names that epic key: the runner cannot start it until a person merges that sync, so give the slot to another task. Never pick a `web-app` task while the release context says merge-back is pending (>0). Never pick a task whose design in the "Designs" list names several repos (`repo=a,b`) or is `split`: a Worker builds one repo, so each part is picked as its own task once the owner has handed it out.

A task of a space with a ready label in `workspace.md` is picked only when it carries that label. The prompt gives `Merge-rota WIP: <n> of <cap>`, or `no cap`: with a cap the runner holds a Worker for a merge-rota repo that reached it, so do not pick around it. Add `urgent=yes` to the `PICK` line of a task whose priority is URGENT; the runner then starts it at the cap.

A **ready spec** is `~/loop/specs/<task key>.md` with the line `status: ready`: a design-check session or the owner approved the Designer's package, or the owner wrote the spec by hand. Never write or edit a spec. A `route=agent` task without one is not picked: it goes to design (below).

## Design

The prompt gives `Designer slots: N per space`, sometimes followed by per-space overrides such as `, VB: 3` (a space named there uses its own number instead of N), a line `Spaces with no free Designer slot: …` and a "Designs" list (`<task> <status> repo=… risk=…`; a task that is not listed has no design yet). Each space has its own slots, so one space's queue never holds back another's: per space that is not on the no-free-slot line, send up to N tasks (0 → none) to a Designer, and send none for a space on that line. A task qualifies when it is in-sprint, has `route=agent`, is in its space's "Pick from" status, is not in "Handled tickets", its repo is in `~/loop/repos`, its key is not in "Ready specs", and its design status is absent, `redo` or `blocked`, and it carries its space's ready label when `workspace.md` names one. Never send a task whose design is `designing`, `checking`, `proposed`, `split` or `approved`. Never send a task labelled `part-of:<key>`: its work is a part of `<key>`'s design over several repos, and it waits for that part to be handed to it. Its status row says `รอ part จาก <key>`. A task that touches several repos qualifies when every one of them is in `~/loop/repos`; so does a task that was routed `route=human` earlier only because it touches several repos (set `route=agent` and say so in the report). Order the tasks of each space as in "Pick"; two tasks of one repo may be designed in the same run, and the merge-back rule does not apply (a Designer only reads).

A `checking` design is with its design-check session: give its task a status row only, `กำลังตรวจ design`, and no owner-wait label. A `proposed` design waits for the owner: list it in the report under "รอรีวิว design" and post no comment for it. A `split` design is done: its parts are their own tasks now, so give its task a status row only.

## Output format (exact)

Line 1: `NOTIFY: <short Thai summary, ≤ 80 chars>` when something is new or changed vs the previous report (new task, route or labels written, comment posted, an answer arrived, a pick, a task sent to design, a status moved); otherwise `NOTIFY: none`. An unanswered question alone is not a change.
Then one line per pick: `PICK: <task key> <repo key> <risk>` (repo key = first column of `~/loop/repos`), or a single `PICK: none`. When the card names blocker tasks, add them as a fourth field, joined by commas with no space: `PICK: <task key> <repo key> <risk> after=<task key>,<task key>`. The runner starts no Worker for a task whose blocker is not merged. When the task has a parent card or an Epic (`get_task`), add `epic=<key>` too, with the parent's key first and the Epic's key after it, joined by commas with no space: `PICK: <task key> <repo key> <risk> after=<keys> epic=<parent key>,<epic key>`. When it has an Epic, also add `epic-name=<epic key>-<slug>`: the Epic's key in lower case, then 2 to 5 English words for its title, only `a-z`, `0-9` and `-`, at most 60 characters (`epic-name=pb-12-customer-portal-round-2`). Never build it from a parent card that is not an Epic. Leave out both `epic=` and `epic-name=` when the Epic carries the label `no-epic-branch`: its cards go to the repo's base one by one. The runner builds the Worker on the Epic branch those keys already have on origin. When there is none it makes `epic/<epic-name>` from the repo's base, in the repos that collect Epics (`LOOP_EPIC_REPOS`). A card with no Epic is built on the repo's base. Add `urgent=yes` as the last field when the task's priority is URGENT.

A card that has Sub-tasks still open is never picked and never sent to a Designer, whatever its route: its Sub-tasks carry the work, and it closes when they are Done.
When the prompt says `Only task: <task key>`, triage that task alone: route it, and write a `PICK` or `DESIGN` line for it only. Every other task keeps its row in the report from the previous report.
Then one line per task sent to design: `DESIGN: <task key> <repo key> <risk>`, or a single `DESIGN: none`. For a task that touches several repos write every repo key joined by commas with no space, the repo that holds most of the change first: `DESIGN: <task key> <repo key>,<repo key> <risk>`.
Then one line per task closed outside the Loop: `CLOSED: <task key>`, or a single `CLOSED: none`. A key qualifies when it is in "Ready specs" or "Designs", is not in "Handled tickets", is missing from the open tasks you listed, and `get_task <key>` shows it in a done or cancelled status. A task that only moved to another assignee or is still open does not qualify. The runner archives its spec and design package.
Then one line per open task from step 2 of "Read", out-of-sprint ones included: `CARD: <task key>|<status>|<sprint>|<route>|<repo keys>|<labels>|<blockers>|<open sub-tasks>`. `<status>` is the name after your moves, `<sprint>` is `in` for an in-sprint task, else the other sprint's name or nothing, and `<route>` and `<labels>` are what the card holds after your writes. Lists are joined by commas with no space, and an empty field stays empty. For an in-sprint task in the "Pick from" status fill `<blockers>` with every blocker's key and `<open sub-tasks>` with the keys of its Sub-tasks that are not done; when you did not read them this run write `?`. A blocker named only in the card's text counts. Leave both fields empty for every other task. Copy facts, never a reason: `loop-why` works the reason out from these lines and tells the owner. This line is the one place an out-of-sprint task appears.

Then a Thai markdown report. Every task cell is a link to its task URL from `workspace.md`, written `[APP-39](<url>)`, so the summary can link it without tools.

```
release: web-app ถัดไป <date> (cut-off อังคาร 17:00) · merge-back: <เคลียร์แล้ว | รอ merge back N commits>

### สรุป
- sprint: <APP name> · <PB name> | ใน sprint: N (เลือกได้ n)
- งานของฉัน: N (APP n · PB n) | route รอบนี้: N | agent: N | needs:human: N | เคลื่อนไหว: N

### route รอบนี้
| task | ชื่อ | type | risk | repo | route | เหตุผล/คำถาม |
|---|---|---|---|---|---|---|
(or "ไม่มี")

### รอรีวิว design
| task | ชื่อ | risk | สั่ง |
|---|---|---|---|
(every task whose design status is `proposed`; "สั่ง" = `/jk-loop:design-review <task key>`; or "ไม่มี")

### ต้อง grill ก่อน Agent เริ่มได้
| task | ถามใคร | เรื่อง | ถามไว้เมื่อ |
|---|---|---|---|
(every open in-sprint needs:human task whose question is still open; "ถามใคร" = the person to ask if known, else "เจ้าของ card"; or "ไม่มี". Before carrying a row over from the previous report, check what it waits on when a tool can read it: a deploy (the running commit on that environment contains the merge, read the deployed endpoint itself), a pipeline job, an MR merged, a reply comment. A row whose wait is met leaves this table and goes to "ติดตามสถานะ" as `คำตอบมีแล้ว: <what you saw>`, so the owner removes `needs:human` and resumes the Worker.)

### ติดตามสถานะ
| task | ชื่อ | status | route | เคลื่อนไหวจากรอบก่อน |
|---|---|---|---|---|

### ปัญหาระหว่างรัน
- (call errors, or "ไม่มี")
```
