---
name: account-move
description: Moves a Claude setup (app settings, connectors, plugins, skills, MCP servers, projects, cloud environments, scheduled tasks, Artifacts, Claude Duet) from one Claude account to another, such as a personal plan to a company Enterprise account, with a clickable checklist that hands out the prompt of each step. Use when the user moves to or sets up another Claude account, or asks how far the move is.
argument-hint: "[STEP | widget [STEP] | done ID... | undo ID... | status]"
---

# Account move

Talk in the user's language. The tool is `scripts/account-move` next to this file (`--help` lists its commands). It keeps the user's own copy in `~/.claude/account-move/`, outside any repo, because it names their accounts and projects:

- `checklist.md`: the steps. Its boxes are the state, so a session in either account goes on where the last one stopped.
- `prompts.md`: the prompts of each step, and where to paste them.
- `inventory.md`: what the old account holds. The new account is compared with it.

| The user types | You do |
|---|---|
| nothing, or `widget` | the first run when there is no copy yet, then the widget |
| `widget STEP` | show the widget with the prompts of that step only |
| `done ID...`, `undo ID...` | run the tool with those ids, then say in one line what is next |
| `STEP` | work that step |
| `status` | run `account-move status` and tell the numbers |

## First run

1. Ask whether both accounts use the same email address. If they do, show the [built-in move](https://support.claude.com/en/articles/9267400-move-your-personal-claude-account-to-a-team-or-enterprise-organization) first: it cannot be undone, and it closes the personal account. Go on here only when the user does not want it or the addresses differ.
2. Run `account-move init`. It copies the templates and never overwrites a copy.
3. Fill `inventory.md` from what you can read: the session's connectors, plugins and skills, `claude mcp list`, the app's settings, the scheduled tasks. Ask only for what you cannot read. Write names, never a secret.
4. Fit the copy to the inventory. Replace every `{{NAME}}`, delete the boxes and prompts for things the user does not have, and add a box and a prompt for what the templates miss. Translate it when the user works in another language, but keep the owner words `Admin`, `Me` and `Claude`.
5. The run is done when `account-move status` lists no placeholder and every row of the inventory has a box that moves it, or a note that it stays.

The templates were checked against the Claude docs in December 2026. Plans and admin settings change: read the linked page before you tell the user that something is not possible.

## The widget

With the tool `mcp__visualize__show_widget` in the session:

1. Call `mcp__visualize__read_me` with the module `interactive`, once per session.
2. Run `account-move widget [STEP]` and pass its output, unchanged, as `widget_code`, with the title `account_move_checklist`.
3. Under it, say the current step, how many of its boxes only the user can do, and what holds it back.

Without it, as in a terminal: run `account-move status` and give `account-move copy NAME` for each prompt of the step.

## Working a step

1. Check which account this session runs in with `claude auth status`. Steps 1 and 2 and the first two boxes of step 8 belong to the old account, the rest to the new one. Stop when it is the wrong one.
2. Do the boxes marked `Claude` in order. Prove each with a command or the page, then tick it. A box marked `Me` or `Admin` is ticked when the user says it is done, or when you can see it yourself.
3. Put what only the user can do into one message, with the exact place to click.
4. At the end of the step, show the widget of the next one.

Step 1 is a gate. When the admin says no to a box marked "needed", stop and tell the user. For any other no, use the table "When something is not allowed" in the checklist.

## Limits

- Sign-ins, passwords, tokens, network secrets and consent screens are the user's. Leave the field empty and say where it is. No secret goes in the chat or in the three files.
- Before the first change on claude.ai through a browser, read the account's address on the page.
- Ask before you create a connection or a scheduled task. A scheduled task is on in one account only.
- An organization can read or export what is in its accounts. Keep personal projects, mail and memory out of the company account.
- Delete nothing in the old account. Closing it is the user's decision, in the last step.
