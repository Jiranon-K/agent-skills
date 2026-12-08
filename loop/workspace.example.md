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
- Base branch: merged by the merge rota (rounds 11:00 and 16:00), never by the Loop.
- Cap: 3 open MRs into the base per person.

## Current sprint (the Loop works only on it)

The Loop works only on tasks in the space's current sprint. A task outside it is not routed, commented on, designed, picked or reported, unless its key is listed under "Out-of-sprint tasks the owner asked for" below. Running a loop skill on a task by hand (`/jk-loop:design <task>`, `/jk-loop:work <task>`) is also the owner asking.

| Space | Sprint id | Name | Ends |
|---|---|---|---|
| APP | `<sprint id>` | 1.2.0 · 25 Nov | the release date in the name |
| PB | `<sprint id>` | 2026-W46 | Sunday of that ISO week |

Read a sprint's tasks with `query_view` `space=<key>`, `sprint=<id>`, `assignee=me`, `open=true`. Always use the listed sprint; never switch on your own. When its end has passed (APP names carry the release date, PB names are ISO weeks), keep using it and add one line to the report: `sprint <name> จบแล้ว — อัปเดต ~/loop/workspace.md` (name the next sprint and its id if an open task carries one).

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

## GitLab

- project-a repos: `gitlab.com`, group `project-a`. glab's account there is shared, so every loop MR carries `owner:you`.
- project-b repos: `gitlab.example.com`, group `example-team` (pass `-R gitlab.example.com/example-team/<repo>`).
- Loop MR labels: `owner:you,needs:human-verify` (plus `needs:e2e` for UI changes). Loop MRs open ready, never as Drafts.

## Repos

`~/Home/docs/repo-map.md` (yours to write: one section per repo) holds each repo's purpose, docs, branch and commit rules, verify commands and guards. `~/loop/repos` maps the Loop's repo key to its checkout, base branch and `repo:` label.
