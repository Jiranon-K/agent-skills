---
name: design-review
description: User-run. The owner's design gate of the Loop Engineering system — shows the Designer's package for a task, takes the owner's verdict, then approves it as a ready spec or sends the pushback back for a redesign. Usage `/jk-loop:design-review [TASK_KEY]`. Only run when the user invokes it.
disable-model-invocation: true
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/design-review/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/design-review/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/design-review/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/design-review/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Loop design review (user-run)

The user invoking this is the review. You present and record; you never decide. Talk in Thai. Link every card name per `~/loop/workspace.md`.

1. **Pick the task**. With no argument, run `~/loop/bin/loop-spec list proposed`: none → say so and stop; one → use it; several → list them (task, repo, risk) and ask which one.
2. `~/loop/bin/loop-spec status <task>` must print `proposed`. `checking` means a design-check session is still on it: say so and stop. Otherwise say what it is and stop.
3. Read `spec.md`, `design.md` and `decisions.tsv` in the package (`~/loop/bin/loop-spec path <task>`), and `get_task <task>` for the card's own acceptance criteria. When the package holds `escalated.md` or `check.md`, a design-check session handed this design to the owner: read both.
4. **Present**, in this order, short:
   - Only when `escalated.md` exists: why the design came to the owner, first, under the heading `ทำไมถึงมาหาคุณ`, with the question and the recommendation, then the findings of `check.md`.
   - The original problem, under the heading `ปัญหาเดิม`: where the card came from, who hits the problem and what they see, then the mechanism behind it. Take it from the card's description and the design's `## Problem`; say which parts are confirmed and which are still a guess. For three or more moving parts, build the picture up as box diagrams, per `~/.claude/rules/explanation-style.md`.
   - What will be built, from the user's side, and what the owner's own part is.
   - The chosen shape in two or three sentences, then the design's `## What was chosen` table in Thai under the heading `สิ่งที่เลือก`, with the columns `จุดที่ design ต่างกัน`, `เลือก` and `เหตุผล`. A package written before that section existed has none: build the rows from `decisions.tsv` and the rationale. Then the design's `## Cross-judge` section under the heading `cross-judge`: which model answered, each finding, and whether the Designer accepted or rejected it and why. Every risk has one; when it says `No judge`, or an older package has no such section and no `judge-*.md`, say plainly that no judge read this design.
   - **Card vs spec**: every acceptance criterion the spec adds, drops or rewords against the card. Say "ตรงกับ card" when there is none.
   - Risks, and the files a Worker will touch.
   - For a design over several repos (`repo=a,b` in `loop-spec list`): each part in `parts/<repo key>.md`, the order the parts merge in, and the contract between them.
   - Paths of `design.md` and `spec.md` for a full read.
5. **Ask once**: list every item of "Decisions for the owner" with the Designer's default as a numbered list in the message, then ask one question for the verdict: approve with every default, change a decision, push back, or stop the task. Ask about a single decision only when the owner picks "change a decision", and then only about the ones they name. With no decisions to list, ask for the verdict alone.
6. Act on the verdict. On every verdict but **Stop**, first remove the owner-wait label (`workspace.md`, "Owner-wait label") from the card with `update_task` (labels are replace-all: keep every other label): the design no longer waits for the owner.
   - **Approve** with every default accepted → `~/loop/bin/loop-spec approve <task>`, which also starts the next run. Say the Worker starts on it and an MR follows, opened ready with `needs:human-verify`.
   - **Approve a design over several repos** with every default accepted → a Worker builds one repo, so each part needs its own task. A repo whose card already exists (labelled `part-of:<task>`, with that `repo:` label) gets no new card: run `~/loop/bin/loop-spec part <task> <repo key> <that card's key>` for it. For every other repo, draft one subtask of the card per repo (title, the part's acceptance criteria, the `repo:` label, the same assignee and sprint, a dependency on the part that must merge before it), show the drafts and wait for a yes. Then create them, and for each one run `~/loop/bin/loop-spec part <task> <repo key> <new task key>`: it writes that part as the new task's ready spec. Finish with `~/loop/bin/loop-next`. `loop-spec approve` refuses such a design.
   - **Approve with a changed decision or scope** → that is a pushback: the spec must say what the owner decided before a Worker reads it.
   - **Push back** → write the owner's points in their own words, plus the answers from step 5, to `~/loop/bin/loop-spec feedback <task>` on stdin, then `~/loop/bin/loop-next`. Say the Designer redesigns on the next run.
   - **Stop** → change nothing and say the package stays `proposed`.

Never edit `spec.md` or `design.md` yourself, and never approve a task the user did not name in this run.
