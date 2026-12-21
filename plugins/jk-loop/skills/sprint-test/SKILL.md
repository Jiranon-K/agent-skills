---
name: sprint-test
description: User-run. Tests the owner's cards of one sprint on staging or dev with headless Playwright, one card at a time, with a checklist of success, failure and edge cases, and records the result per card. Usage `/jk-loop:sprint-test <space> [<task key>...] [prod]`. Only run when the user invokes it.
disable-model-invocation: true
---

# Sprint test (user-run)

The user invoking this is the explicit request for browser automation. Talk in Thai. Link every card per `~/loop/workspace.md`. The tool, the access and the login follow the Skill `jk-loop:test-login`. Dev and staging run headless. With `prod`, use Claude in Chrome with the owner logged in, and read only.

1. **Collect**: read `~/loop/workspace.md`. With `query_view` (`space`, `sprint`, `assignee=me`, `open=true`) list the cards in the space's "After merge" status; when that status is Done, take the cards in "MR open". Task keys in the command replace this list. Say which cards you leave out and why.
2. **Is it there to test?** For each card find its MR (`get_task` links, or `loop-state get`) and check that its commit is in the branch the environment runs, and that the environment runs that commit. A merged MR or a green pipeline is not proof of a deploy: check the running commit or version where the repo shows one (`~/Home/docs/repo-map.md`). A card that is not there, or that you cannot confirm, is `ยังทดสอบไม่ได้` with the reason.
3. **Checklist**: per card, from the acceptance criteria and, for a Loop card, the `Owner must do` list of `~/loop/state/verdict-<task>.md`: success cases, failure cases, edge cases. Show all checklists in one message, with any case that writes data marked, and ask once for a go.
4. **Test** one card at a time, never in parallel: the test account allows one session. Log in with `~/loop/bin/loop-login session <site>` and walk each card with Playwright MCP (server `playwright`), with `browser_close` before the next card. When a login needs the owner, ask once, go on with the cards that need none, and check the page yourself before asking again. Follow the site's access, and undo what you made. On production (`prod` in the command) read only. Check `browser_console_messages` and `browser_network_requests` for errors. One screenshot per case, saved under `~/loop/state/sprint-test-<YYYY-MM-DD>/<task>/`. A test that cannot run here is `ยังทดสอบไม่ได้`, never a pass.
5. **Record** after each card in `~/loop/state/sprint-test-<YYYY-MM-DD>/result.md`: case, expected, seen, `ผ่าน`, `ไม่ผ่าน` or `ยังทดสอบไม่ได้`, screenshot. When this file holds results from earlier today, go on from the first card without one.
6. **Report**: one table per sprint in chat, card by card, then each failure with its steps to reproduce. Publish the report as an Artifact only when the user asks.
7. **Comment and move**: draft one short Thai comment per tested card (a list, never a table; run `~/loop/pstack/skills/unslop/SKILL.md` over it). Post each comment with `add_comment` without asking, then show what you posted: it carries results only, with no question, no request to anyone and no mention. Then list the cards whose every case passed and wait for a yes that names which to move. After a yes, `transition_task` those to Done. A card with a failed or untested case keeps its status. Never edit a card's description or acceptance criteria, and never create a card for a bug without a yes.
8. Close every browser session and tab you opened and confirm nothing you started is still running.
