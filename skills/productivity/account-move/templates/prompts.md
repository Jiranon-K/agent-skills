# Prompts of the account move

One section per prompt: `step` is the step in the checklist, `where` says where to paste it, `title` is its name in the widget.

## admin-request

- step: 1
- where: a message to the admin
- title: Message to the admin

```text
Hi, I am moving my work with Claude Code to our company account. Could you check these and turn on what is missing?

Needed before I can start:
1. My seat includes Claude Code.
2. Projects can run: no zero data retention, customer-managed keys or HIPAA. Please turn on, in this order, Cloud sessions, Chat and Cowork unified, and Project coordinator. If I am in a custom role, it needs these permissions too.
3. GitHub access is on, and I may connect these repositories: {{GITHUB_REPOS}}
4. These connectors are allowed: {{CONNECTORS}}
5. I can create cloud environments and network secrets.

Good to have, I can work around a no:
6. Scheduled tasks and Remote Control.
7. Bypass permissions mode. If not, is auto mode fine?
8. Do managed settings limit plugin marketplaces, MCP servers, hooks or models?
9. Claude in Chrome and Artifacts. Is there an IP allowlist or a VPN?
10. My monthly budget, and where I can see what I used.
11. Will the company ask for the private beta of Claude Duet?
```

## old-inventory

- step: 2
- where: a Code session on this computer, in the old account
- title: Refresh the inventory

```text
Refresh ~/.claude/account-move/inventory.md for my account move. Read what this account has now: connectors, plugins, uploaded skills, projects, scheduled tasks, app settings, and `claude mcp list`. Correct each row that changed. Check that every git worktree I use is committed and pushed. Change nothing in the account. Write names only: no token, password or private address. Tick what you proved with the account-move skill, and tell me what still holds the move back.
```

## old-project-memory

- step: 2
- where: each project in the old account ({{PROJECTS}})
- title: Save the project's memory

```text
Export your project memory to the repository of this project. Write each memory file, as it is, to docs/claude-memory/ on a branch of its own. Leave out tokens, passwords, server addresses and customer data, and list what you left out. Open a pull request and give me the link. Do not merge it.
```

## old-personal

- step: 2
- where: a new chat on claude.ai, in the old account
- title: Get my instructions and work memory

```text
I am moving my work to another Claude account. Write one code block that I can paste there, with two parts: my instructions for Claude, word for word, and what you remember about my work, one fact per line. Leave out my private life, health, money, family, personal projects, and every password, token and address. After the block, name the topics that you left out, without their content.
```

## old-duet

- step: 2
- where: Claude Duet in the old account
- title: Let Duet write down its setup

```text
Write down how you are set up, in one code block, so that I can set you up again in my company account: every routine and reminder with its name, time and full instructions, each channel and its use, the connected apps, the access to projects and Claude Code, and what I asked you to remember about my work. Make two parts, company work and private things. For private things give only the topic names. No passwords or tokens. Change nothing and turn nothing off.
```

## computer-check

- step: 3
- where: the first Code session in the new account
- title: Check this computer

```text
I just signed in to my new Claude account on this computer. Use the account-move skill for step 3. Prove these: `claude auth status` shows an address at {{NEW_DOMAIN}}, the MCP servers of the inventory connect, gh reads {{GITHUB_REPOS}}, my rules, skills and plugins load, and Claude in Chrome answers with the new account. Say which permission modes I have. Read any managed settings that arrived and tell me what they block. Tick what you proved. Answer as a table: check, result, what I must do.
```

## app-setup

- step: 4
- where: a Code session in the new account
- title: Add plugins and app settings

```text
Use the account-move skill for the Claude boxes of step 4, with ~/.claude/account-move/inventory.md as the target. Set the app's settings to the values in it. On claude.ai, read the account's address on the page first and stop if it is not at {{NEW_DOMAIN}}. Add the marketplaces and plugins. Make one read-only call to each connector. Create the local scheduled tasks that are missing. Do not sign in, accept a consent screen or type a secret: list those for me with the exact place to click. Tell me what still differs from the inventory.
```

## new-personal

- step: 4
- where: a new chat on claude.ai, in the new account
- title: Bring my work memory in

```text
This is what my old Claude account knew about my work. Remember the facts about my work, one by one, and show me the list you saved. Save nothing private. The part with my instructions is not for memory: show it back in one code block, so that I can paste it in Settings.

[paste the block from step 2 here]
```

## cloud-setup

- step: 5
- where: a Code session in the new account
- title: Create environments and projects

```text
Use the account-move skill for the Claude boxes of step 5. On claude.ai, read the account's address on the page first and stop if it is not at {{NEW_DOMAIN}}. Create one cloud environment per product from the inventory, with its setup script and network access, and put nothing in Default. Leave every secret and password empty and tell me where to type it. Then create these projects with their repositories, environment, models and instructions: {{PROJECTS}}. Reload each page, read the saved text back and compare it with the source. Create no scheduled task yet. List the clicks that are left for me.
```

## pages

- step: 6
- where: a Code session in the new account
- title: Publish the pages again

```text
Use the account-move skill for the Claude boxes of step 6. Publish each page that the inventory marks as still in use, from its source in my repositories. When a page has no source here, tell me, so that I can save it from the old account. Open each new page and check that it works and that its data loads. Then replace the old links in my repositories and list the new ones.
```

## test-environment

- step: 7
- where: each project in the new account
- title: Check the environment, change nothing

```text
Start one thread that only checks this environment. Change nothing: no ticket, comment, pull request or push. Clone or fetch each repository, do a git push --dry-run of a new branch name, install the dependencies, run the tests, and make one read-only call to each connector. Say which skills and agents load. Answer as a table: check, passed or failed, the exact error.
```

## test-task

- step: 7
- where: each project in the new account, with a small task
- title: Do one small task

```text
Work this small task from start to an open pull request, as the first real one in this account: [task]. Follow the project instructions. Then give me the link, the test results, and every step that worked differently from what the instructions say.
```

## old-handoff

- step: 8
- where: each project in the old account
- title: Hand off open work

```text
This project moves to another Claude account today. Start nothing new. For each open thread, finish the step it is on, push its branch, and write in the repository what is done and what comes next, so that another session can go on without this chat. Then list each piece of work with its branch and pull request. Do not turn a scheduled task off: I do that myself.
```

## new-tasks

- step: 8
- where: a Code session in the new account, after the old tasks are off
- title: Create the scheduled tasks

```text
I turned the scheduled tasks off in my old account. Show me the list you will create here from the inventory: name, time with its time zone, model, repositories, environment and connectors. Wait for my yes. Then create them with only the connectors each one needs, read each one back, and show its next run.
```

## first-runs

- step: 8
- where: a Code session in the new account, the next day
- title: Check the first runs

```text
Check the first runs of my scheduled tasks in this account. For each one say when it ran, what it did and what failed. Look for signs that the same work was also done from the old account. Tick the box only when each task ran here, and once.
```

## new-duet

- step: 9
- where: Claude Duet in the new account
- title: Set up Duet

```text
Set yourself up for my company work from the text below. Use only the part about company work. Before you create anything, show me the routines and reminders with their times and wait for my answer. Skip any that repeats a scheduled task of my projects. Never send a message to another person without asking me. Tell me which apps and permissions I must connect myself.

[paste the block from the old Duet here]
```

## close

- step: 10
- where: a Code session in the new account
- title: Close the move

```text
Close my account move with the account-move skill. List the boxes that are still open. Search my own documents, settings and memory for text that still speaks of the old account or its page links, and correct it. Then tell me what I must do by hand: old tokens, old secrets and the old plan. Delete nothing in the old account.
```

## rollback

- step: 10
- where: a Code session, after signing in to the old account again
- title: Go back to the old account

```text
I signed this computer back in to my old Claude account, because the new one does not work for me yet. Use the account-move skill. Tell me which scheduled tasks I must turn off in the new account before I turn the old ones on, which work the new account left open, and which box failed. Untick the boxes that are no longer true.
```
