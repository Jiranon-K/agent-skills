# jk-loop

The Loop Engineering skills: they take a tracker task from card to a verified merge request, with a design gate and a merge gate for the owner. Call one as `/jk-loop:<name>`. Start with `/jk-loop:setup` on a new machine.

## Install

```
/plugin install jk-loop --marketplace Jiranon-K/agent-skills
```

## Update

1. Edit the skill under `skills/<name>/`.
2. Run `claude plugin validate plugins/jk-loop` from the repo root.
3. Merge to `main`.

There is no version to raise. `plugin.json` has no `version`, so every commit is an update. On claude.ai, add the marketplace `Jiranon-K/agent-skills` with "Sync automatically" on. That sync can lag, so every skill first looks for its newest file in a clone of the repo and follows that one. A new skill or a changed `description` still needs the sync: press "Check for updates".
