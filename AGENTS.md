# agent-skills

Personal Claude Code setup for a Mac, published with example values.

- `skills/<bucket>/<name>/SKILL.md` — skills written or adapted here. Use example values only: no real names, hosts, IDs or ticket keys. Buckets:
  `productivity`, `design`, `personal`.
- `plugins/jk-loop/` — the Loop skills as one plugin, called as `/jk-loop:<name>`. `.claude-plugin/marketplace.json` at the root lists it.
- The `jk-loop` plugin on claude.ai can lag behind `main`: its automatic sync did not run after direct pushes on 2026-12-25. So every skill opens with a "Newest copy first" paragraph that sends an old copy to the file in the clone. Keep it as the first paragraph, and give it to a new skill. To update a skill, merge the edit to `main`. After a new skill or a changed `description`, also press "Check for updates" on the marketplace. Never add `version` to `plugin.json`: without it every commit is an update. No `<` or `>` in a skill's `description`: write `TASK_KEY`.
- `claude/` — global `CLAUDE.md`, `AGENTS.md`, statusline, agents.
- `loop/` — Loop Engineering runner and its scripts; sessions open in Orca or in the terminal `LOOP_TERMINAL` names, started by `/jk-loop:start`. Logs, state and summaries stay on the machine.
- `scheduled/` — scheduled-task prompts (daily-standup).
- Skills available from a plugin are listed in `plugins.md`, never copied in.
- Never commit secrets, `settings.json`, or anything under `~/loop/{logs,state,summaries}`.
- After adding or removing a skill, update the table in `docs/guide.md` and the count in `README.md`.

## Agent skills

### Issue tracker

Issues live in this repo's GitHub Issues (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
