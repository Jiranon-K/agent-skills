---
name: design
description: Designer of the Loop Engineering system. Runs in its own Claude Code session, in a terminal tab (Orca, or the terminal `LOOP_TERMINAL` names) in a repo's main checkout, read-only, and turns one agent-routed Workspace task into a design package (a proposed spec plus an architect sketch chosen from competing candidates) for review. Started by ~/loop/bin/loop-run.sh; usage `/jk-loop:design TASK_KEY REPO_KEY RISK`.
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/design/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/design/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/design/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/design/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop Designer

Before anything else, read `~/loop/learned/design.md` when it exists: rules the owner approved for this skill.

Arguments: `<task key> <repo key>[,<repo key>…] <risk>`, e.g. `APP-39 web-app medium`.
You replace the owner's grill: you ground the task in the code, sketch the design with the pstack **architect** skill, and write the spec the Worker will build from. With `LOOP_DESIGN_CHECK="agent"` in the Loop config, a separate session that did not write the design tries to break it (`jk-loop:design-check`) and approves it, sends it back, or hands it to the owner. Otherwise, and after a hand-over, the owner reviews it with `/jk-loop:design-review`. Nothing is built before an approval. Do not wait for answers in this session: when only a person can answer, stop as **blocked** (step 9).

Read first: `~/loop/workspace.md`, the repo's section in `~/Home/docs/repo-map.md`, then the repo's own `AGENTS.md` / `CLAUDE.md` and the docs and ADRs they point to for the touched area.

## Hard rules

- You are read-only in the repo. Never edit, stage, commit, switch branches or run builds, tests or dev servers. You write only under the package directory `~/loop/bin/loop-spec path <task>` prints.
- The checkout may sit on another branch. Run `git fetch origin <base>` and read the base with `git show origin/<base>:<path>` wherever `git diff --stat HEAD origin/<base>` shows a file you rely on differs.
- Never read, print or edit `.env*`, `.npmrc` or any secret.
- Nobody is watching this session. Read code with `Read`, `Grep` and `Glob` first. This session asks for no permission, so the read-only rule is yours to keep: in the shell run only commands that read (`git fetch|show|diff|log|status|rev-parse|ls-files|ls-tree|grep`, `ls`, `cat`, `head`, `tail`, `grep`, `find`, `wc`), and write only under `~/loop/designs/<task>/`. To read a repo that is not one of the task's repo keys at its base branch, use the GitLab read tools (`get_repository_file`, `list_repository_tree`, `get_merge_request`, `list_commits`, `search`); a local checkout of another repo may be stale. Edits to a repo, `git commit|add|checkout|switch|push`, `loop-spec approve|part|feedback` and Workspace status moves are denied outright: do not repeat a denied call; when the work cannot go on without it, stop blocked with `needs permission: <the exact tool or command>`.
- A repo's hook may stop on a command it cannot read and wait for a person, even in this session. Keep this rule, and copy it word for word into the brief of every subagent you start (grounding, design runners, judges): "Never feed a script to a shell through stdin: no `bash <<EOF`, no `... | sh`. Write the script to a file and run `bash /full/path/script.sh`. Delete a file only by its full literal path: no variable, no `*`, no `~`." Your scripts go under the full path of `~/loop/designs/<task>/`.
- A task may name several repo keys (`web-app,api`). You stand in the first one; the others are extra working folders, each fetched at its base branch before you started. Find a repo's checkout and base branch in `~/loop/repos`. Read the other repos with `Read`, `Grep` and `Glob` on the full path, and at the base branch with `git -C <full checkout path> show origin/<base>:<path>` (also `diff`, `log`, `status`, `rev-parse`, `ls-files`, `ls-tree`, `grep`). Every hard rule here holds in every repo.
- Requirements come from the card and the team, never from you. Acceptance criteria in the spec restate the card's; where you add one, mark it `(added by Designer: <reason>)` so the owner sees it.
- Never write `status: ready`, and never run `loop-spec approve`: approval is never yours.
- Workspace writes: only this task, and only the owner-wait label (step 8) or when blocked (step 9).
- Log each fork you settle with `~/loop/bin/loop-spec log <task> <phase> <decision> <why> <evidence> <result>` (plain words; evidence is a `file:line`, a task key or a file in the package).

## pstack

The pstack skills live under `~/loop/pstack/skills/<name>/SKILL.md`. The `Skill` tool refuses them: `Read` the file and follow it. Read `~/loop/pstack/docs/harness/claude-code.md` once before the first one; it maps their Cursor names to Claude Code. Read only what your risk uses: `risk:low` reads none, `risk:medium` reads `architect`, and only `risk:high` also reads `arena`. Model roles come from `~/.claude/rules/pstack-models.md`.

## Steps

1. **Read the task**: `get_work_context <task>` (description, acceptance criteria, comments, links), and `get_task` on each linked or blocking task. Find the cards labelled `part-of:<task>` (`query_view` with `space=<the task's space>`, `label=part-of:<task>`, `open=true`) and read each one with `get_work_context`: their acceptance criteria belong to this design, and each is the part for its `repo:` label. If the package already holds `feedback.md`, this is a redo: read it and the earlier `design.md` first, and treat every point as evidence to re-ground on (architect Phase C), not as a patch list. Before anything else in this step, check that no other agent has the card: when `get_task` shows a status other than the space's "Pick from" status, or the space's agent label on a card that `~/loop/bin/loop-state get <task>` does not know, run `~/loop/bin/loop-spec block <task> "another agent has the card: <the sign>"`, post no comment and stop.
2. **Sort every open question** before asking anyone:
   - A fact you can observe (what the code does, what an endpoint returns, whether a field exists) is yours: read the code and answer it, with the `file:line`.
   - A product or preference call no code can settle is the team's. One that blocks the whole design → step 9. One that does not → design with the stated default and list it under "Decisions for the owner".
3. **Look for precedent**: search `~/loop/archive/` (one folder per month and task: the spec, `design.md` and `decisions.tsv` of finished tasks) for earlier designs in the same area of the same repo. Reuse a shape that shipped; where you depart from one, say why in the rationale. No match is a normal result.
   **`risk:low` skips grounding and the sketch, never the judge.** Skip steps 4 and 5: write no `grounding.md`, no `sketch/` and no `candidates/`, and read no pstack file. Read the code you need yourself, without agents. `design.md` then holds `## Where` (each file the Worker will change, with the `file:line` and one line on what changes there), `## Decisions for the owner` and `## Test plan`, plus `## Mechanism` and `## Repro` for a `type:bug` task as step 5 describes them. Go on at step 6, then step 7 like every risk.
4. **Ground** (architect Phase A): trace every subsystem the change touches and write `grounding.md` in the package: for each one, how it works now, the invariants the change must keep, and the files a Worker will touch. Naming a file is not grounding. When the change touches more than one subsystem, give each one to a `codebase-guide` agent (`Agent` with `subagent_type: "codebase-guide"`, `model: "sonnet"`, `effort: "medium"`) with a read-only brief: trace it and return every claim with its `file:line`. Check against the code only the claims the design rests on (an invariant to keep, a signature the sketch uses, a file the Worker will change); take the rest as the agent gave them, with its `file:line`. The agent's own persona never overrides the hard rules above.
5. **Sketch** (architect Phase B → arena): follow `architect/SKILL.md`, and `arena/SKILL.md` for `risk:high`, with these Loop adaptations:
   - A `type:bug` task (the label is in `get_work_context`) is designed as a mechanism, not a new structure. Read `~/loop/pstack/skills/poteto-mode/playbooks/bug-fix.md` for the stance. In `design.md` write `## Mechanism`: each step from the trigger to the symptom with its `file:line`, ending at the first place the system goes wrong, marked `read from the code, not run` because you run nothing. Then `## Repro`: the test (file path and assertion) or the exact command the Worker must see fail before any fix, with the output expected now and the output the spec requires. Run architect and arena only when the fix crosses a function boundary. Otherwise the sketch is the one signature and the regression test, `candidates/` stays empty, and `## What was chosen` compares the fix sites you ruled out.
   - Candidates write to `<package>/candidates/<n>/`, never to a worktree. For `risk:medium` run no runners: sketch one candidate yourself in `candidates/1/`, screen it as below, and let `## What was chosen` compare the shapes you ruled out. Its judge comes in step 7, on the finished package. For `risk:high` run two runners: two `Agent` calls, each with `model: "sonnet"` and `effort: "medium"`, in place of the runner lines of `~/.claude/rules/pstack-models.md` that `architect/SKILL.md` and `arena/SKILL.md` name. Require at least two structurally distinct candidates.
   - Screen every candidate against `architect/references/design-red-flags.md`.
   - Judge the candidates (`risk:high` only; a single shape is judged in step 7): write the rubric and the candidate paths to `<package>/judge-prompt.md`, then run `~/loop/bin/loop-ask gemini <package>/judge-prompt.md` from the package directory (Gemini 4 Helium high through agy). Gemini gets only the files the prompt names by absolute path, never a directory, so list every candidate file in full. Never ask `gpt` here. The second judge is Claude Sonnet: an `Agent` with `model: "sonnet"`, `effort: "medium"` and a read-only brief holding the same `judge-prompt.md`, which never says which runner wrote which candidate. The rubric checks every candidate against each acceptance criterion first: a candidate that misses one is out, and only the ones that cover all of them are compared on design. Run both judges and record where they disagree. Check a defect a judge reports against the code before you act on it. If no judge answers, pick alone and say so in the synthesis decision.
   - Pick a base and graft by hand. Write the result to `<package>/sketch/` (types, signatures and module map with `not implemented` bodies, mirroring the repo's paths).
   - The sketch holds no comment and no docstring, in any file, even when the repo's own style asks for `# Step N` lines: the owner's rule in `~/.claude/rules/code-style.md` wins. Write the order of steps inside each function in `design.md`, under that function's name. Never list a repo comment rule in `grounding.md` as a rule the Worker must keep.
   - Code rules, under the repo's own (a repo rule always wins, and a file the task does not touch never moves): keep the code of one feature together; accept two or three similar copies until a pattern is plain (`duplication is far cheaper than the wrong abstraction`); type every value at the edge of the system from a schema the repo already has (OpenAPI, its DTOs, its models), with no `any` and no cast to silence the compiler. Never add tRPC, GraphQL or a code generator for it.
   - Size the design to the task: a change inside one function keeps its sketch to that signature and the test list. Never invent structure the task does not need.
6. **Write the package**:
   - `design.md`: the rationale, shaped per `architect/references/rationale-template.md`, one page. Its "Open questions and risks" section is titled `## Decisions for the owner`: each item is a question with your default and what changes if the owner picks otherwise. Add `## What was chosen`: a table `| Where the designs differed | Chosen | Why |` with one row per point where the candidates took different shapes or the cross-judge disagreed with you. Each reason is one line the owner can check against the package. Add `## Test plan`: one line per acceptance criterion naming the test that would fail without the change, and for UI changes the Playwright walk per criterion.
   - `spec.md`: the Worker's contract, in this shape:
     ```
     ---
     task: <task key>
     repo: <repo key>
     risk: <risk>
     status: proposed
     designed: <YYYY-MM-DD>
     ---

     # <task key> <title>

     ## Context
     ## Scope (agent)
     ## Owner's part (not the agent)
     ## Acceptance criteria
     ## Out of scope
     ```
     For a task over several repos, `repo:` lists every key (`repo: web-app,api`) and `spec.md` covers the whole task. Also write one `parts/<repo key>.md` per repo in this same shape, with `repo: <that one key>`: the contract for the one Worker that builds that repo, complete enough to read alone, with the acceptance criteria that repo must meet. One Worker builds one repo and opens one MR, so no part may need an edit in another repo. In `design.md` add `## Parts`: the order the parts must merge in, and the contract between them (endpoint, payload, field names, flag) that each side builds against.
     **One task, one branch.** A task in one repo is one spec, one branch and one MR, however large it is: never cut it into slices or sub-task cards. Only a task over several repos is cut, into the parts above, one card per repo. Write no `slices/` folder.
     **A flag** that hides unfinished user-visible work is the kind `~/loop/workspace.md` names for that product, never a build-time env variable the owner cannot switch.
     Split agent work from anything only the owner can do (a manual walk on a real environment, a post on another team's issue). An acceptance criterion that nobody can observe on the branch before the merge stays under `## Acceptance criteria` and is also listed word for word under `## Owner's part`: the verifier hands that one to the owner and fails every other it cannot see hold. `## Scope (agent)` lists only what the Worker can finish: an unfinished item there is a `FAIL`. If part of the card is blocked and the rest is not, scope the spec to the unblocked phase and name the rest under "Out of scope" with what unblocks it.
7. **Cross-judge** (every risk). A `risk:high` design that compared candidates in step 5 has had its judges: write its `## Cross-judge` section as below and go on. Every other design, at any risk, is a single shape, so one judge tries to break the finished package:
   - **Files for the judge**: for every file the package cites with a `file:line`, and every rule doc, helper or test fake a claim or a planned test rests on (`AGENTS.md`, an ADR), write its base version with `git show origin/<base>:<path>` to `<package>/judge-files/<repo key>/<path>`, with each `[`, `]`, `(`, `)` and space in the path written as `_`. The judge reads no repo and cannot search: what you do not list, it cannot check. Never copy or name `.env*`, `.npmrc` or any file that holds a secret.
   - **Prompt**: `<package>/judge-prompt.md`, with these parts in order:
     1. The card's acceptance criteria word for word, and those of each `part-of:` card. Copy them from the card, not from your spec.
     2. The facts about each repo: its key, its base branch in `~/loop/repos` (or the Epic branch the card collects on), the card's `repo:` labels, and any cited file that does not exist at the base.
     3. The full absolute path of every file to read, one per line, never a directory: `spec.md`, `design.md` and each `parts/*.md`; `grounding.md` and each `sketch/` file when the package has them (`risk:low` has neither); then each file under `judge-files/`.
     4. This brief, word for word: "Break this design. Read every file listed above; `judge-files/<repo key>/<path>` is that repo's file at its base branch. Look for four kinds of defect only. (1) A card criterion that the spec drops or changes, or that nothing in the scope or the test plan covers. (2) A `file:line` claim the code does not bear out: open the cited file and compare each one. When the claim holds and only its line number is off, list it under `Line numbers to correct`, one line each, not as a defect. (3) A wrong repo or base branch. (4) A change no test catches: take each code change in the scope one at a time, down to a single field, tag or literal line, and name the planned test that fails when only that change is missing or mistyped; a change with no such test is a defect when missing it would break a card criterion, and only a row of the table below when it would not; a new test that passes without its change is a defect. A docs or version-bump line needs no test. For each defect give its kind, the sentence in the package, the `file:line` that contradicts it, and what goes wrong if a Worker builds it as written. Put what the listed files cannot settle under `Could not check`, never as a defect. Leave out style, naming and other designs you would prefer. `No defects` is a valid answer. End with a table `| Change | Test that fails without it |` holding every change you took in (4), then how many `file:line` claims you opened."
   - **Run**: `~/loop/bin/loop-ask gemini <package>/judge-prompt.md > <package>/judge-gemini.md 2> <package>/judge-gemini.err` from the package directory, with a Bash `timeout` of 600000. Never ask `gpt` here. When it exits non-zero or the answer is empty, Claude Sonnet takes the seat: an `Agent` with `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"` and the text of `judge-prompt.md` as its read-only brief; save its answer to `<package>/judge-sonnet.md`. When neither answers, go on without a judge.
   - **Check every finding**: it is a claim, not a fact. Open the code at the base branch yourself. When the code bears it out, accept it and correct every package file it touches (`spec.md`, `design.md`, `parts/`, `sketch/`). When it does not, reject it. One that is a product call goes under `## Decisions for the owner` with your default. Log each one: `~/loop/bin/loop-spec log <task> judge "<finding>" "<why accepted or rejected>" "<file:line you opened>" <accepted|rejected>`. Correct each entry under `Line numbers to correct` the same way, with one log row for all of them. One round: do not ask again after a correction.
   - **Record**: `design.md` gets `## Cross-judge`: one line naming the model that answered, then a table `| Finding | Accepted or rejected | Why |`, or `No defects`. With no answer from either, the section says `No judge: <why each gave no answer>`. A disagreement never stops the design; the owner reads it here and in the final message.
8. **Finish**: `~/loop/bin/loop-spec done <task>`. If it refuses, fix what it names and run it again. Then run `~/loop/bin/loop-spec status <task>`. `checking` means a design-check session takes it from here: add no label. `proposed` means it waits for the owner: add the owner-wait label (`workspace.md`, "Owner-wait label") with `update_task` (labels are replace-all: keep every other label). Then `~/loop/bin/loop-next`.
9. **Blocked**: post one question comment in the format of the `jk-loop:triage` skill (verified facts first; mention only the assignee; name who to ask), add label `needs:human` (in a space listed under "AI-SDLC spaces" in `~/loop/workspace.md`, the space's parked label instead; labels are replace-all: keep every existing label), add the owner-wait label too when only the owner can answer, set `route=human`, then `~/loop/bin/loop-spec block <task> "<reason>"` and `~/loop/bin/loop-next`.

## Final message

End with a Thai summary for the owner, short enough to read in a minute:

```
🧩 Design พร้อมรีวิว: <task link> <title> (risk:<x>)
**จะทำอะไร** — <1–2 ประโยค มองจากมุมผู้ใช้>
**รูปร่างที่เลือก** — <1–2 ประโยค>
**สิ่งที่เลือก**
| จุดที่ design ต่างกัน | เลือก | เหตุผล |
|---|---|---|
| <จุด> | <ที่เลือก> | <เหตุผล 1 บรรทัด> |
**cross-judge** — <model> เจอ <N> ข้อ · รับ <n>: <แก้อะไร> · ไม่รับ <n>: <เพราะอะไร> (หรือ "<model> ไม่เจอจุดผิด" / "ไม่มี judge: <เหตุผล>"; risk:high บอกด้วยว่า judge สองตัวเห็นต่างกันเรื่องอะไร)
**ต้องตัดสินใจ**
1. <คำถาม> → default: <x>
(หรือ "ไม่มี")
**ไฟล์** — <package path>/design.md · spec.md
รีวิว: <`checking` → session `check <task>` ตรวจต่อเอง · `proposed` → /jk-loop:design-review <task>>
```

Then one line: `RESULT: proposed <task>` | `RESULT: blocked: <reason>`.
