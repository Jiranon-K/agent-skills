---
name: board
description: Shows where every Loop Engineering task stands right now, in every space and whatever its sprint, with its stage (in the sprint but not in the Loop yet, needs a grill, designing, design waits for the owner, waits for a Worker, Worker running, blocked, MR open and waits for verify, merged), as one table grouped by topic in the Claude app or left-to-right box art by stage in a terminal, then the promotion readiness of each Epic branch into the base. Flags sources that disagree. Read-only. Usage `/jk-loop:board`.
---

# Loop Board

One picture of the Loop now: every task it has touched, in the stage it is in, and what the owner must do next. Reply in Thai, per `~/.claude/rules/explanation-style.md`. Run inline; no subagents.

**Read-only.** Writes nothing: no files, no Artifact, no Workspace, GitLab, `loop-state`, `loop-spec` or `jk-loop:summary` marker. The only Workspace calls are the read-only `list_sprints` and `query_view`, `get_task` where step 1 asks for it, and `get_space_doc` for the merge duty names of stage 8b; card links use the key. The only git calls are `git fetch` of the base and Epic branches and read-only `git rev-list` and `git cherry`; the board never opens an MR into the base.

**Every task in work, whatever its sprint.** The board shows an open task (its Workspace status is not complete) when any of these holds:

- it is in its space's current sprint, or its key is in the `workspace.md` list "Out-of-sprint tasks the owner asked for";
- it is assigned to the owner and its status is the space's "Working" or "MR open" status in `workspace.md`;
- `loop-state` holds it, or `loop-spec` holds it with a status other than `none`;
- it has a cloud record (step 1).

A task in a planned sprint, or in none, is on the board like any other. Every other task is left out: no card, no mismatch line, no count. When a space in `workspace.md` ends with no task on the board, say so in the chat text, so that an empty space is never a silent gap.

## 1. Read the sources

Run these in one message:

- `~/loop/bin/loop-state list` → `<task> status=… repo=… [branch=…] [base=…] [mr=…] [ui=…]`
- The repos of the merge rota: the line `LOOP_ROTA_REPOS=` of `~/loop/config.sh` (run `grep '^LOOP_ROTA_REPOS=' ~/loop/config.sh`; read nothing else from that file). The sections "AI-SDLC spaces" and "Ready label of the other spaces" of `~/loop/workspace.md`: each listed space and its ready label.
- The cloud records, where `~/Home/setup/bin/board-snapshot` exists: `git -C ~/Home fetch -q origin "+refs/heads/*:refs/remotes/origin/*"`, then `~/Home/setup/bin/board-snapshot cloud /dev/stdout` → per task `record` (`working`, `handoff`, `blocked`, `done`), `committed`, `state` (the `loop-state` of the cloud session, or null), `spec` and `mr`. A `record` of `part` is a sub-task card with no record of its own: `state` and `spec` are its own, the rest is in its parent's record. A failed call is a mismatch line (`อ่าน record ของ cloud ไม่ได้: <error>`), never an empty result. Run `get_task` for each of these tasks that the Workspace query below does not return, and drop it when its status is complete.
- `~/loop/bin/loop-spec list` → `<task> <design status> repo=… risk=…`. It does not name a task that got its spec as a slice or part of another task's design, so after the keys on the board are known, run `~/loop/bin/loop-spec status <task>` for each key it does not name and keep the answer (`approved` from a handed-out slice or part, `none` otherwise).
- The table under `### ต้อง grill ก่อน Agent เริ่มได้` in `~/loop/state/last-triage.md` (its task cells are links already; keep them). "ไม่มี" means none.
- `~/loop/bin/loop-orca sessions` → `result.agents`, the live sessions; a session's `title` starts with `<role> <task>` (`loop` = Worker, `design` = Designer, `check` = design check), followed by ` · <note>` once its status changed, and `state` is `working`, `waiting`, `blocked` or `done`. Match a session by that start of its title: in Orca every session shares one `worktreeId`, and in another terminal there is none.
- The task URL base, the "Spaces" table and the list "Out-of-sprint tasks the owner asked for" in `~/loop/workspace.md`. Link a card as `<base>/tasks/<KEY>`.
- Per space in that table, every space each time: `query_view` `space=<key>`, `assignee=me`, `open=true`, `view_type=table`, `group=none`, with no `sprint`. Keep each task's `status`, `route`, `labels` and `sprint`. `list_sprints` `space=<key>` names the current sprint, the one whose `state` is `running`. A failed call means tasks may be missing: say which space in one line above the board.

Then, for each `loop-state` task with `mr=`, in one message: from `https://<host>/<path>/-/merge_requests/<n>` run `glab mr view <n> -R <host>/<path> -F json` and keep `state`, `draft`, `labels`, `title`. A failed call is a mismatch line (`อ่าน MR ไม่ได้: <error>`), never a guess.

A task on the board whose status is "MR open" and that has no `mr` in `loop-state` or in its cloud record: run `get_task` and take the MR from its `links` of kind `pr`. Not from `pull_requests`: there the host of a gitlab.com MR can be wrong. Read it with `glab mr view` like the others; its labels and state place it in stage 8, 8b or 9.

In the same message, run `get_task <task>` for each stage 5 candidate (a task whose `loop-spec` status is `approved` and that has no `loop-state` entry). Keep its `subTasks` and its `dependencies.blockers`. A failed call is a mismatch line (`อ่าน card ไม่ได้: <error>`), and the task stays in stage 5 with no note.

## 2. Put each task in one stage

Drop every task that the rule "Every task in work" leaves out before placing it. One source decides each stage. A task appears once, in the first stage that matches, in this order:

| # | stage | owner acts | source and rule |
|---|---|---|---|
| 0 | ใน sprint ยังไม่เข้า loop | | an open task of the current sprint, or one in a "Working" or "MR open" status, that matches no stage below and is not a `split` design |
| 1 | ต้อง grill | | a row of the triage grill table |
| 2 | Designer กำลังทำ | | `loop-spec` `designing` or `redo` |
| 2b | กำลังตรวจ design | | `loop-spec` `checking` |
| 3 | design ติด | | `loop-spec` `blocked` |
| 4 | รอ owner review design | ★ | `loop-spec` `proposed`; next `/jk-loop:design-review <task>` |
| 5 | รอ Worker | | `loop-spec` `approved`, no `loop-state` entry, and no sub-task cards; see below |
| 6 | Worker กำลังทำ | | `loop-state` `working` |
| 7 | blocked | | `loop-state` `blocked` |
| 7b | รอ review UX/UI (ยังไม่เปิด MR) | ★ | `loop-state` `ui-review`; next: preview `~/loop/bin/loop-preview <task>`, then say `UI ผ่าน เปิด MR` in its Worker session (`loop <task>`) |
| 8 | เปิด MR แล้ว รอ verify | ★ | `loop-state` `mr-open` or `ready-to-ship`, and not stage 8b; see below |
| 8b | รอเวร merge | | `loop-state` `mr-open` whose MR the owner has verified; see below. Never a column: it has its own table |
| 9 | merge แล้ว รอ archive | | `loop-state` `merged` |

**A task in the cloud** (a cloud record and no `loop-state` entry here) uses its record in place of `loop-state`: its `state` when it has one, with `mr` of the record when `state` has none. An `mr` in the record means stage 8, or 9 once GitLab says it is merged. With neither, `working` is stage 6 when `spec` is `approved` and stage 2 when it is not, `handoff` and `blocked` are stage 7 with the note `handoff` or `blocked`, and `done` with no MR goes by its Workspace status: stage 6 while In Progress, otherwise stage 0. Write `(cloud)` after its repo and give it `session cloud, อัปเดต <committed as DD/MM HH:MM>`. Its next command in stage 8 is the same as for a card of this machine.

Where a task is in both `loop-spec` and `loop-state`, `loop-state` decides (stages 6 to 9, 7b included, win over 2 to 5). `split` designs are not shown. A stage 0 task's `note` says why the Loop has not taken it, from its route and status: `ยังไม่มี ready-for-agent` (the space's ready label) when the task's space has one and the card lacks it, `route human`, `ยังไม่ triage` (no route), `อยู่ Triage`, `route agent แต่อยู่ <status>` when its status is not the space's "Pick from" status in `workspace.md`, `รอ part จาก <key>` when it carries the label `part-of:<key>`, `route agent รอรอบ cloud` when `~/loop/machine.sh` sets `LOOP_MAX_DESIGNERS_<SPACE>` to 0, or `route agent รอ Designer slot`. It has no `next`.

A card with sub-task cards (`subTasks` not empty) is a parent whose work its parts carry: it is not shown in any stage, like a `split` design.

Stage 5 from `get_task`:
- A blocker is unfinished when its `loop-state` status is set and is not `merged`, or, with no `loop-state` entry, when its Workspace status is not complete; this is the rule the runner uses before it starts a Worker. For each unfinished blocker the card gets the note `รอ <blocker> merge`. When that blocker sits in a ★ stage, the card's `next` is the blocker's own next command (for example `/jk-loop:merge-approved <blocker>`), so the owner sees which step unblocks it. The card itself is not counted in `★ รอคุณ <n>`: its blocker already is.

Stage 8 sub-state, in the card's `note`, from the MR:
- `ready-to-ship` → `repo นี้ห้าม agent push: owner push เอง` and next is `git -C <main checkout> push -u origin <branch>` (checkout from `loop-state repo <repo>`), then `~/loop/bin/loop-mr <task>`.
- label `needs:e2e` → `รอ e2e` and next `/jk-loop:e2e <task>`.
- otherwise label `needs:human-verify` → `รอ human verify` and next `/jk-loop:merge-approved <task>`.
- no label `needs:human-verify` and `loop-state` has no `rota=yes` → `อนุมัติแล้ว ติดด่าน`, with the reason `~/loop/bin/loop-watch <task>` prints, and next is what that reason asks for: the owner ran `/jk-loop:merge-approved` and a gate refused.
- no label `needs:human-verify`, `loop-state` has `rota=yes`, the repo is in `LOOP_ROTA_REPOS` and the MR's target branch is the repo's base (`loop-state repo <repo>`) → stage 8b, never stage 8: the owner has verified it and the merge rota merges it. An MR that is already `merged` while `loop-state` is still `mr-open` is not in stage 8 or 8b: it goes to stage 9 and gets its mismatch line. A rota repo's MR with the label is still ★ with next `/jk-loop:merge-approved <task>`.

A session never decides a stage. A live session whose `name` names the task becomes the card's `session`: `<role> <state>` (`worker done`), opened from its tab (the sidebar of the Claude app or Orca, or the Loop window of the terminal that `~/loop/bin/loop-orca terminal` names). With `claude-app`, a session with `opened` false is only a request: write `รอเปิด` and the next command `/jk-loop:start open`.

## 3. Find disagreements

A task in the cloud has no terminal and no verdict here: leave out the lines about sessions and `loop-verdict` for it, and add one when its record says `working` but was committed more than 4 hours ago (`cloud เงียบเกิน 4 ชั่วโมง`).

Add one mismatch line per case, saying what each source says and the command to look. Do not fix anything.

- MR `state` is `merged` or `closed` but `loop-state` is not `merged`.
- `loop-state` `merged` but the MR is `opened`.
- `mr-open` MR where `~/loop/bin/loop-verdict <task> check` does not print `current PASS` or `current PASS+NOTES`.
- A `loop` Worker terminal is `working` for a task whose `loop-state` is not `working`, or `loop-state` is `working` with no live Worker terminal.
- `loop-spec` `designing` with no live `design` terminal for the task, or `checking` for more than 10 minutes with no live `check` terminal.
- A grill-table task that is also in `loop-state` or `loop-spec` as `approved`.
- `loop-state` `base=` differs from the MR's `target_branch` (for example `base=develop` but the MR merged into an `epic/` branch).

## 3b. Epic promotion

For each Epic branch that is the `base=` of a `loop-state` task or a line `<epic key> <epic branch>` of `~/loop/epics` (the key is the start of the branch name: `epic/pb-26-…` is `PB-26`), and that has a task on the board, find out whether the Epic branch is ready to merge into the base. Skip the section when no Epic qualifies.

- **Bill of materials**: the Epic's cards are the `loop-state` tasks with `base=<epic branch>`, plus the tasks labelled `part-of:<epic key>` or `part-of:<a key labelled part-of:<epic key>>`. Its repos are those cards' repos plus the `repo:` labels of the Epic card. Keep each card's Workspace status and, from step 1, its `loop-state` status and MR state.
- **Integration drift**, per repo, in one message: `git -C <main checkout> fetch origin <base> <epic branch>`, then `git -C <main checkout> cherry origin/<base> origin/<epic branch>` and count the `+` lines (commits not yet in the base), and `git -C <main checkout> rev-list --count origin/<epic branch>..origin/<base>` (commits the base has that the Epic lacks). A squash merge leaves `+` lines behind, so where a repo has any, run `glab mr list -R <host>/<path> --source-branch <epic branch> --target-branch <base> --merged -F json`: when a merged MR's `sha` is the head of `origin/<epic branch>`, the drift is 0. A repo with no Epic branch on origin shows `ไม่มี branch`. A failed call is a mismatch line, never a guess.
- **Promotion readiness**, one of:
  - `ready`: every card is in the space's "After merge" status or `loop-state` `merged`, no MR into the Epic branch is open, and at least one repo has drift above 0. Next: `/jk-loop:epic-mr <epic key>` opens the MR `<epic branch> → <base>` in the repos that need one, and the merge rota merges it, never the owner.
  - `blocked`: some card is not finished. List the **critical path**: the unfinished cards, backend parts before the website parts that need them, then by stage from step 2 (the furthest along first).
  - `เข้าแล้ว`: every repo that has the Epic branch has drift 0 and no card is unfinished. Leave the Epic off the board: no box and no line.

## 4. Reply in the chat

### Which form

- **In the Claude app** (the tool `mcp__visualize__show_widget` is in the session): one table grouped by topic, per "Widget" below. No box art.
- **In a terminal**: the box art below.

Stages, order, notes, next commands and mismatch rules are the same in both.

### Widget

The owner chose this form on 2026-12-28. Call `mcp__visualize__read_me` (module `interactive`) once. Read `references/table.html` next to this file, replace the example values of `TASK`, `TOPICS`, `MERGED`, `EPICS` and `MISMATCHES`, and pass the result to `show_widget`. Change nothing else in it: no tiles, no stage sections, no cards.

- **Topics**: group the tasks by what they are about, not by stage, repo or product. Tasks of one Epic or one parent card go together, then tasks on the same screen or feature. A topic name is a few plain Thai words; add the parent's key when there is one (`Developer mode: เลือกว่าใครเห็นฟีเจอร์ไหน (APP-32)`). Aim for 3 to 7 topics. Topics with a ★ task come first, and ★ tasks come first inside a topic.
- **Every task of stages 0 to 8b is one row**, from every space. Count the rows against the tasks placed in step 2 before you draw: the two numbers are equal.
- **แก้อะไร**: what changes for the user, in one short Thai line. Not the card's title.
- **MR**: every MR of the task, linked, with its real host. An empty list shows `ยังไม่มี`.
- **ที่มา**: `Cloud` for a task with a cloud record, `ในเครื่อง` for one in `loop-state` or `loop-spec` here, `ในเครื่อง + Cloud` for both, `-` for neither.
- **สถานะ** (`status`, `tone`): ★ stages are `you`: `รอคุณรีวิว design` (4), `รอคุณดู UI` (7b), `รอคุณ verify` (8). Stages 1, 3 and 7 are `stuck`: `ต้อง grill`, `design ติด`, `ติดอยู่`. Stages 2, 2b, 5 and 6 are `run`: `กำลังออกแบบ`, `กำลังตรวจ design`, `รอ Worker`, `กำลังทำ`. The others have no tone: `ยังไม่เข้า Loop` (0), `รอเวร merge` (8b).
- **note**: one short line, only when something is in the way or somebody else must act: a conflict, a failed pipeline, `กด review-gate`, who it waits for, for 8b the reviewer and the handover date, for 0 the reason from step 2. For a UI task that waits for e2e, `รอ e2e`.
- **Below the table**: `MERGED` holds the keys of stage 9. `EPICS` holds the `ready` and `blocked` Epics of step 3b (`tone` `stuck` when blocked) with branch, drift per repo, then the critical path or the next command. `MISMATCHES` holds step 3, each with the command to look.

The chat text under the widget is one or two lines: how many tasks wait for the owner, any space with no task, and the mismatch count when there are any. It does not repeat the table.

### Box art

The board is the reply. Stages with tasks only, as columns read left to right in stage order, so the flow from not-yet-in-the-Loop to merged runs across the screen. At most 3 columns per row; a fourth non-empty stage starts a new row of columns below. Each column is 34 cells wide; pad by display width (Thai vowel and tone marks take no cell). One task is one block of lines in its column with no blank line between tasks: the key and repo on the first line, then base (`base <branch>`), MR and note, next and session as lines indented by two spaces, skipping lines with no value. The base line shows the branch the task was cut from and merges into: the repo's base or an `epic/` branch; a task with no `base=` shows none. Shorten a long topic or title to fit, never widen the column.

A `★` stage marks its header. When any ★ stage has tasks, the first line of the reply, above the board, is `★ รอคุณ <n> task`. A stage 8b task is not counted in `<n>`.

```
★ รอคุณ 2 task
┌ Worker กำลังทำ (1) ──────────────┐┌ ★ เปิด MR รอ verify (2) ─────────┐┌ merge แล้ว (1) ──────────────────┐
│ APP-20  api                      ││ APP-12  web                      ││ APP-9   web  !510                │
│   session worker working         ││   !519  รอ e2e                   ││                                  │
│                                  ││   /jk-loop:e2e APP-12            ││                                  │
│                                  ││ APP-14  web                      ││                                  │
│                                  ││   !517  human verify             ││                                  │
│                                  ││   /jk-loop:merge-approved APP-14 ││                                  │
└──────────────────────────────────┘└──────────────────────────────────┘└──────────────────────────────────┘
```

Column labels may be shortened to fit (`เปิด MR รอ verify`, `merge แล้ว`). For a grill task the first line is the key and `ถาม <who>`, the second the topic. A merged task is one line: key, repo, MR number.

Below the board, when stage 8b has tasks, the heading `รอเวร merge (<n>)` and one Markdown table outside the code block, one row per task, oldest handover first:

| card | MR | repo | reviewer | ส่งเข้าเวรเมื่อ | ติดอะไร |
|---|---|---|---|---|---|

- card: the key and a short title, as a card link. MR: `!<n>`, linked.
- reviewer: the nickname from the merge duty doc named in `workspace.md` (read it with `get_space_doc`), `ยังไม่มี` when the MR has none.
- ส่งเข้าเวรเมื่อ: the date of the latest MR note that starts with `Ready for the merge rota:`.
- ติดอะไร: from the MR, a conflict, a failed pipeline or a `review-gate` job that still waits for our side; `-` when nothing holds it.

Below that, one more box per `ready` or `blocked` Epic from step 3b, 106 cells wide: the header names the Epic key, its branch and readiness; one line per repo with its drift (`+<n> ยังไม่เข้า <base>`, `ตามหลัง <m>`); then for `blocked` the critical path cards, one per line with repo and stage, or for `ready` the repos that need an MR and that the merge rota merges it.

```
┌ Epic APP-5  epic/app-5-search  blocked ────────────────────────────────────────────────────────────────┐
│ api   +0 ยังไม่เข้า develop  ตามหลัง 3                                                                 │
│ web   +12 ยังไม่เข้า develop  ตามหลัง 7                                                                │
│ ต้องปิดก่อน: APP-31 api (Worker กำลังทำ) → APP-32 web (รอ Worker)                                      │
└────────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

Keys stay plain inside the box art, since a code block shows links raw. Below the boards, `⚠ ไม่ตรงกัน` lines when there are any, with each task key as a card link. Nothing else: no summary that repeats the board.
