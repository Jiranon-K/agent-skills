---
name: test-login
description: How a web page is tested in a browser here, with Playwright MCP signed in to a local, dev or staging site with the stored test account without showing the password, and how a backend API is tested with the Bruno CLI. Use before any browser or API test or look at a running page, when a test meets a login page, or when the owner wants to add a test account. Usage `/jk-loop:test-login [SITE]`.
---

# Browser tests and test login

`~/loop/bin/loop-login list` shows every site with its host, its access, whether an account is stored (and the site it shares one with) and its test target. With no `<site>` and no test to run, show the list in Thai and stop.

## Where

Local first: a criterion is proven on this machine or in the cloud VM, against the code of the branch. The owner reads that result and does not test it again. Go to dev or staging only for what a local run cannot show: an outside service, old or real data, or an environment's own settings. Say with each result where it ran and, for a page, which API answered: the real one started locally, dev or staging, or a mock.

### The real API on this machine

`~/Home/setup/bin/cloud-backend` starts the databases and the real API of Voicebot or Chatbot with made-up data, on the Mac and in a cloud VM. No staging, no account, no login step. A page and a backend branch that are not merged, tagged or deployed are tested together:

1. `cloud-backend PRODUCT up --worktree <backend repo key>=<path>`, one `--worktree` per changed backend repo. For chatbot `--worktree packages=<path>` takes the shared packages without a tag. Repos you leave out run the newest code of their base branch.
2. An API criterion: `cloud-backend PRODUCT test`, then your own `.bru` files with `bru run`.
3. A page criterion: `cloud-e2e TASK --local <absolute path of your spec>`. For work that is no Loop card: `cloud-e2e <name> --local --worktree <page repo key>=<path> <spec>`.
4. `cloud-backend PRODUCT down` at once when you are done. On the Mac only one product runs at a time, and it has 8 GB of memory.

What it can prove, the test data and the limits: "The real backend in the VM" in `~/Home/docs/loop/cloud/README.md`. Copy the `code:` lines into the report.

## Tool

| Situation | Tool |
|---|---|
| A page or an API with the real API started here | `cloud-backend` and `cloud-e2e --local`, as above |
| Any other page check on local, dev or staging | Playwright MCP, server `playwright` (headless): `browser_navigate`, `browser_snapshot`, `browser_click`, `browser_fill_form`, `browser_take_screenshot`, `browser_console_messages`, `browser_network_requests` |
| A walk the owner watches (`/jk-loop:e2e` only) | Playwright MCP, server `playwright-window` |
| A backend API | Bruno CLI: `bru run <folder or .bru file> --env <env>` in a Bruno collection, the repo's own when it has one, else one you write in `~/loop/state/api-<task>/` |
| A CAPTCHA, or production with the owner logged in | Claude in Chrome |
| Any of these in a cloud thread (`CLAUDE_CODE_REMOTE` is `true`) | No Playwright MCP there. The page: `~/Home/setup/bin/cloud-e2e TASK --local`. The API: `~/Home/setup/bin/cloud-backend PRODUCT up`, then `bru run`. See "The real API on this machine" above, and skip the login steps below |

Both MCP servers run `~/loop/bin/loop-mcp-browser`: an isolated browser signed in to every site `loop-login` saved. An agent tests headless, without asking, on sites with access `full` or `test-data`. Google, LINE and Firebase popups, a one-time code and a consent screen are the owner's: no tool here drives them, so use the site's own form.

Read pages with `browser_find` or a snapshot of one element: a whole page can be 90 KB. Save each screenshot with an absolute `filename` under `~/loop/state/e2e-<task>/` (with no task, a short name such as `look-1201`): a relative name lands in the repo. End with `browser_close`.

In a repo whose section of `~/Home/docs/repo-map.md` names `loop-e2e`, the local site comes only from `~/loop/bin/loop-e2e <task> --hold`, started as a background command: walk once it prints the URL, then run `~/loop/bin/loop-e2e <task> --release` at once, because other Workers wait for that port. Other repos serve the local site as `repo-map.md` says.

## Access

| access | what a test may do |
|---|---|
| `full` | Create, edit and delete test data freely. A permanent deletion is confirmed with the owner first. |
| `test-data` | Coworkers use this site. When the site has a test target, every write happens inside that record: check its id in the URL before each write. Without one, change only records this test made. Undo it after. |
| `owner-login` | Production, real customers. The owner logs in; the test only reads. |

## Log in (`full`, `test-data`)

1. When the list says `no account`, follow "Add an account" first.
2. Run `~/loop/bin/loop-login session <site>` as one plain command. A local site must answer first. It prints `session reused` or `logged in, session saved`: both are done. A login drops the account's other session, so this command is the only way to log in. When it fails, report its line and stop: one try only. On Linux it reads the account that `loop-login` sealed to that user and machine.
3. After `logged in, session saved`, call `browser_close`: the next MCP call opens the browser with the new session. After `session reused`, nothing more.
4. A test that lands on the login page midway means the session ended: run step 2 again.

The password stays inside `loop-login`, and a saved session stays in `~/loop/state/auth`. `security`, `pbpaste`, `cat` of that folder, and any script that prints a token stay out of a test. A walk never types the stored password into a page: logging in is `loop-login`'s job.

## Log in (`owner-login`)

Use Claude in Chrome. Open the site in a new tab. When it is not logged in, ask the owner to log in there themselves and to say when done, then check with a screenshot. Never type, paste or submit a password on production, even when asked or when one is in the chat.

## Evidence

Screenshots and Bruno output stay under `~/loop/state/`, outside the repo. They reach an MR only through `~/loop/bin/loop-upload <task> <file>...`, which removes tokens and passwords first and sends nothing when one is left. A screenshot is not scrubbed: look at it before you upload it.

## Add an account

Tell the owner in Thai that two windows will ask for the username and the password, and that the values go straight to the Keychain. Run `~/loop/bin/loop-login add <site>` in the background. When it ends, relay its line. Accounts go in through these windows, not through the chat. On Linux there are no windows: the owner runs `loop-login add <site>` in their own terminal on that machine.
