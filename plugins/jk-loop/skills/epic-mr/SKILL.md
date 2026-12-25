---
name: epic-mr
description: Opens the MR that takes an Epic branch into the repo's base (develop) and hands it to the merge rota. Runs when the user types `/jk-loop:epic-mr EPIC_KEY [REPO_KEY]`, or as the last step of `/jk-loop:merge-approved` when the Epic's last card went in. Never on your own.
---

**Newest copy first.** An installed copy of this skill can be old. Before anything else, find the first of these files that exists: `~/Home/setup/shared/claude/skills/jk-loop/skills/epic-mr/SKILL.md`, `/home/user/M-Home/setup/shared/claude/skills/jk-loop/skills/epic-mr/SKILL.md`, `~/Home/agent-skills/plugins/jk-loop/skills/epic-mr/SKILL.md`, `/home/user/agent-skills/plugins/jk-loop/skills/epic-mr/SKILL.md`. When there is one, Read it in full and follow it in place of everything below, with its folder as the base directory and the same arguments. Do this once: skip this paragraph in the file you read. When there is none, go on here.

# Epic branch to the base

The owner tested every card before it went into the Epic branch. This skill brings the whole Epic to the base in one MR per repo. It merges nothing: the merge rota does. Read `~/loop/workspace.md` first.

1. **Find it.** The Epic branch is `epic/<epic key in lower case>-…`. With no repo key, take every repo of `LOOP_EPIC_REPOS` (`~/loop/config.sh`) for which `~/loop/bin/loop-state base <repo> <epic key>` prints such a branch. Do the steps below per repo.
2. **Look.** Run `~/loop/bin/loop-epic status <repo> <epic branch>`. An MR into the base that is already open: report its link and stop. Nothing ahead: say so and stop.
3. **Finished or early.** Read the Epic's cards with `query_view` `space=<key>`, `epic=<the Epic's id>`, `done=all`. It is finished in this repo when no card of this repo is left outside the branch or the base, no MR into the Epic is open and no Loop card is on its way.
   - Finished: go on.
   - Not finished, and the user typed this command: that is their word to send it early. When `status` shows commits by other people, name those people and commits and ask once before you go on, because their work goes to the base too. Use `--early` in step 7.
   - Not finished, and `merge-approved` called this: stop, and name the cards that are left.
4. **Sync.** When `status` says it is behind, run `~/loop/bin/loop-sync-epic --merge <repo> <epic key>` as a background command and wait for its last line. `refused: conflicts in …` stops here: report the files. Then run `loop-epic status` again.
5. **Review the whole diff.** Start two `loop-reviewer` agents in parallel on `origin/<base>...origin/<epic branch>` in the repo's main checkout, one for each card's acceptance criteria and the repo's rules, one for bugs between the cards. Tell them to read with `git show` and `git diff` only, and to change nothing. Prove each finding with a run. A proven bug stops here: report it, because it needs its own fix MR into the Epic branch, tested by the owner like any card.
6. **Write** `~/loop/state/epic-mr-<repo>-<epic key>.md` in English, and run `~/loop/pstack/skills/unslop/SKILL.md` over it. Line 1 is `# <Conventional Commit title>`, at most 72 characters. Then follow the repo's MR template. It must hold: the cards as links with their MRs, what a user sees change, `Tasks`, `Decisions made by the agent`, schema, data and env changes with what must run first, and which criteria are still to prove on dev.
7. **Open.** Read who is on merge duty today in the doc `workspace.md` names (`get_space_doc`). Run `~/loop/bin/loop-epic open [--early] [--reviewer <account>] <repo> <epic branch> <file>`. It adds the label the repo's Epic gate asks for. `loop-epic: …` as the last line is a refusal: report it.
8. **Review notes.** Post two notes on the MR with `glab mr note create <iid> -R <project path> --resolvable=false -m …`: what the first review read and its last line `Review: no open finding at <head sha>`, then the second with `Second review: no open finding at <head sha>`. `<head sha>` is the full sha of the Epic branch on origin.
9. **Report** the MR link, finished or early, its cards, who has the duty, a `dev-ready needed` line, and the state of its pipeline. The cards stay in the space's "MR open" status. After the rota merged the MR, the next run moves them to "After merge".
