# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit Agent `model`). Alias entries in a panel list still count toward its fan-out.
# `opus` and `sonnet` are Claude Code aliases that always resolve to the newest version, so no version is pinned here.
# defaults: 3
# budget: medium (high)
feature, refactoring: sonnet high
bug-fix: sonnet high
perf-issue: sonnet high
hillclimb: sonnet high
judgment and prose: sonnet high
arena runners: sonnet high, sonnet high
arena cross-judge pool: sonnet high
swarm workers: sonnet high
interrogate reviewers: sonnet high, sonnet high
