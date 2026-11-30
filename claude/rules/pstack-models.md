# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit Agent `model`). Alias entries in a panel list still count toward its fan-out.
# `opus` and `sonnet` are Claude Code aliases that always resolve to the newest version, so no version is pinned here.
# defaults: 3
# budget: medium (high)
feature, refactoring: sonnet medium
bug-fix: sonnet medium
perf-issue: sonnet medium
hillclimb: sonnet medium
judgment and prose: sonnet high
arena runners: sonnet medium, sonnet medium
arena cross-judge pool: sonnet high
swarm workers: sonnet medium
interrogate reviewers: sonnet medium, sonnet medium
