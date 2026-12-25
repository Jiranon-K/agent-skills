# Loop tracker config (template: copy to ~/loop/workspace.md and fill in)

Every loop skill reads this file for tracker facts. The skills keep the logic; this file keeps the values.

## Tracker

- Tracker: your Workspace tracker, MCP server `workspace` (tools `mcp__workspace__*`).
- Task URL: `https://workspace.example.com/tasks/<task id>` (the cuid `id`, not the key).
- Mention: `[@<name>](mention:member/<member id>)`. Take name and id from the task's `assignee`; never hardcode them.
- Comments posted through MCP carry the owner's own name, so a loop comment is told apart only by its first line starting with `🤖 [loop-status]`.
- Comments cannot be edited through MCP yet (bug reported). Post a new loop comment only when something happens; never post the same state twice.

## Spaces

Status names per step. Look the ids up with `list_spaces` by name.

| Space | Product | Pick from | Working | MR open | After merge |
|---|---|---|---|---|---|
| APP | project-a | Ready | In Progress | In Review | Verifying |
| PB | project-b | Todo | In Progress | In Review | On Dev |

Tasks in the `Triage` status are not ready: never route or pick them.

## AI-SDLC spaces

Spaces whose cards follow the team's AI-SDLC standard. Skills read this section; a space not listed here behaves as before.

### PB

- Ready label: `ready-for-agent`. Only a person adds it; the Loop never does.
- Agent label: `agent-queue`. The Loop adds it to a card it works.
- Parked label: `agent-parked`. The Loop adds it where it would add `needs:human`.
- Base branch: merged by the merge rota, never by the Loop. In the repos of `LOOP_QUEUE_REPOS` a person on duty approves the MR and a queue merges it, at any time. In the others the duty merges in rounds, 11:00 and 16:00.
- Merge duty: the doc `<doc id>` in the space lists who is on duty per day and each person's GitLab account.
- Cap: 3 open MRs into the base per person.
- Cards go straight to the base: each card is one small MR into the base that can land alone. An Epic branch is used only for an epic listed in `~/loop/epics`, which the owner keeps for work that cannot be hidden.
- Unfinished work that a user could see sits behind a config flag, on in dev and staging, off in production. The design names the flag, or says why none is needed. A change no flag can hide (billing, a schema change that is not additive, a changed API contract) is named under the design's questions for the owner, who decides on an Epic branch.

## Ready label of the other spaces

A space here follows no other AI-SDLC rule. The Loop designs and picks only cards that carry its ready label.

### APP

- Ready label: `ready-for-agent`. Only a person adds it; the Loop never does.

## Current sprint first

The Loop works on the space's current sprint first. Only when no card there can be picked or designed, it takes cards outside the sprint that carry the space's ready label and meet every other rule. Such a card stays in the sprint it is in. To keep the Loop inside the sprint, delete these three sentences. A card outside the sprint without the ready label is not routed, commented on, designed, picked or reported, unless its key is listed under "Out-of-sprint tasks the owner asked for" below. Running a loop skill on a task by hand (`/jk-loop:design <task>`, `/jk-loop:work <task>`) is also the owner asking.

The current sprint of a space is the one `list_sprints` `space=<key>` shows with `state` `running`. Look it up each run and never write its id or name here, so the Loop moves to the next sprint when the team starts it. Read its tasks with `query_view` `space=<key>`, `sprint=<its id>`, `assignee=me`, `open=true`. A space with no running sprint has only the ready cards outside it.

### Out-of-sprint tasks the owner asked for

One task key per line. Only the owner adds a key here, and removes it when the task is done.

- none

## Creating and listing tasks

- `create_task` needs `status_id`, unless `triage` is true. With no space, the status must be a global one.
- `parent_task_id` (in `create_task` or `update_task`) must be an Epic in the same space.
- A sub-task card of a normal task is made with `create_task` and `parent_task` (key or id): a full task with its own key, in the parent's space, Epic and sprint, with no story points, one level only. Use it for anything that needs a key, such as a repo's part for `loop-spec part`. `add_subtask` makes only a checklist step inside the card, with no key.
- `list_tasks` takes `done` as `recent`, `hide` or `all`.

## Labels the loop writes

- `risk:low|medium|high`, and `type:<x>` only when the task has no `type:` label yet (APP uses `type:story`, `type:bug`, `type:feature`, `type:chore`, `type:docs`, `type:test`).
- `repo:<GitLab repo name>` when the task has none and the repo is certain (see `~/Home/docs/repo-map.md`).
- `needs:human` when a question blocks the work.
- In a space listed under "AI-SDLC spaces", `needs:human` is replaced by that space's parked label, and the Loop adds its agent label to a card it works. It never writes its ready label.
- Never write `release:`, `area:`, `cos:` or customer labels.

## Owner-wait label

`needs:you` marks a card the Loop stopped on because only the owner can move it. Every loop skill adds it when the wait starts and removes it when the wait is over. It goes next to `needs:human` or the parked label, never in place of them.

- It counts: a question only the owner can answer, a design that is `proposed`, UI waiting for "UI ผ่าน เปิด MR", an MR waiting for the owner's verify or merge, a step only the owner can take (such as opening an issue).
- It does not count: a card that waits on anyone else (the PO, a teammate, another team, another agent on the card, the merge rota). A card that waits on both the owner and someone else gets it, because the owner has a step to take now.

## GitLab

- project-a repos: `gitlab.com`, group `project-a`. glab's account there is shared, so every loop MR carries `owner:you`.
- project-b repos: `gitlab.example.com`, group `example-team` (pass `-R gitlab.example.com/example-team/<repo>`).
- Loop MR labels: `owner:you,needs:human-verify` (plus `needs:e2e` for UI changes). Loop MRs open ready, never as Drafts.

## Repos

`~/Home/docs/repo-map.md` (yours to write: one section per repo) holds each repo's purpose, docs, branch and commit rules, verify commands and guards. `~/loop/repos` maps the Loop's repo key to its checkout, base branch and `repo:` label.
