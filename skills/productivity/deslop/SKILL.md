---
name: deslop
description: Removes AI-generated slop from the branch's diff without changing behavior. Use before a commit, when a workflow such as pstack's poteto-mode calls /deslop, or when the user asks to deslop or clean up AI-looking code.
argument-hint: "[base branch]"
---

# Remove AI code slop

Clean the lines this branch added. Adapted from `deslop` in [cursor/plugins](https://github.com/cursor/plugins/tree/main/cursor-team-kit) (MIT, Copyright (c) 2026 Cursor).

## Find the diff

1. The base is the argument. With none, it is the branch the repo's docs say merge requests target, such as `staging` or `develop`. With no such rule, it is the remote's default branch.
2. Run `git fetch origin <base>`, then `git merge-base origin/<base> HEAD`.
3. Read `git diff <that commit>`. It covers committed and uncommitted work. `git status --short` lists new files the diff leaves out: read the ones this work added.

## Remove

- Comments the branch added that are unnecessary or that the repo's rules do not allow
- Defensive checks and try/catch blocks that are abnormal for a trusted code path
- Casts to `any` that only silence a type error
- Deep nesting that early returns would flatten
- Any other pattern that does not match the file and the code around it

## Guardrails

- Keep behavior unchanged. Report a bug you find instead of fixing it here.
- Touch only lines the branch added or changed. Comments that were there before stay.
- Keep error handling at a boundary: user input, network, files, another service.
- Prefer small edits over rewrites.
- After an edit, run the repo's typecheck, lint and the tests for the touched files.
- Do not commit. End with a summary of one to three sentences, or say that nothing needed removing.
