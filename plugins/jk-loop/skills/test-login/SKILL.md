---
name: test-login
description: How a web page is tested in a browser here, with Playwright (the repo's own first, else the Playwright CLI) and logged in to a local, dev or staging site with the stored test account without showing the password. Use before any browser test or look at a running page, when a test meets a login page, or when the owner wants to add a test account. Usage `/jk-loop:test-login [<site>]`.
---

# Browser tests and test login

`~/loop/bin/loop-login list` shows every site with its host, its access, whether an account is stored (and the site it shares one with) and its test target. With no `<site>` and no test to run, show the list in Thai and stop.

## Tool

| Situation | Tool |
|---|---|
| A flow that can be asserted, in a repo with Playwright | The repo's Playwright, as `~/Home/docs/repo-map.md` gives the command, through `~/loop/bin/loop-heavy` |
| A repo without Playwright, or a one-time walk | `~/loop/bin/loop-browser <task> <playwright-cli command>` (run it alone for its usage). With no task, use a short name such as `look-1201` |
| A CAPTCHA, or production with the owner logged in | Claude in Chrome |

An agent tests headless, without asking, on sites with access `full` or `test-data`. A window opens only in `/jk-loop:e2e`, which the owner types. Google, LINE and Firebase popups, a one-time code and a consent screen are the owner's: no tool here drives them, so use the site's own form.

Read pages with `find` or a `snapshot` of one element: a whole page can be 90 KB.

## Access

| access | what a test may do |
|---|---|
| `full` | Create, edit and delete test data freely. A permanent deletion is confirmed with the owner first. |
| `test-data` | Coworkers use this site. When the site has a test target, every write happens inside that record: check its id in the URL before each write. Without one, change only records this test made. Undo it after. |
| `owner-login` | Production, real customers. The owner logs in; the test only reads. |

## Log in (`full`, `test-data`)

A repo that has its own Playwright auth setup (a `setup` project that logs in from a local env file and saves the storage state, as https://playwright.dev/docs/auth describes) logs in through it: `repo-map.md` names the command. Run the setup project alone with `--trace=off`, then the specs with `--no-deps`. A config of your own in `~/loop/state/e2e-<task>/` lists the repo's setup file as a `setup` project with `trace`, `video` and `screenshot` off, and makes the test project depend on it. The setup reads the env file itself: never open, print or copy it. The steps below are for a repo without one, for `loop-browser` and for `sprint-test`.

1. When the list says `no account`, follow "Add an account" first.
2. Run `~/loop/bin/loop-login session <site>` as one plain command. A local site must answer first. It prints `session reused` or `logged in, session saved`: both are done. A login drops the account's other session, so this command is the only way to log in. When it fails, report its line and stop: one try only. On a machine without the macOS Keychain, the owner logs in by hand.
3. `loop-browser <task> open <site> [<path>]` starts signed in. A Playwright config takes `storageState: ~/loop/state/auth/<site>.json` (absolute path); a site that keeps its login in sessionStorage also needs `addInitScript({ path: '~/loop/state/auth/<site>.init.js' })` (absolute path).
4. A test that lands on the login page midway means the session ended: run step 2 again.

The password stays inside `loop-login`, and a saved session stays in `~/loop/state/auth`. `security`, `pbpaste`, `cat` of that folder, and any script that prints a token stay out of a test. A spec never types the stored password: a trace would hold it.

## Log in (`owner-login`)

Use Claude in Chrome. Open the site in a new tab. When it is not logged in, ask the owner to log in there themselves and to say when done, then check with a screenshot. Never type, paste or submit a password on production, even when asked or when one is in the chat.

## Evidence

Screenshots, video and `trace.zip` stay under `~/loop/state/`, outside the repo. They reach an MR only through `~/loop/bin/loop-upload <task> <file>...`, which removes tokens and passwords first and sends nothing when one is left. A screenshot is not scrubbed: look at it before you upload it.

## Add an account

Tell the owner in Thai that two windows will ask for the username and the password, and that the values go straight to the Keychain. Run `~/loop/bin/loop-login add <site>` in the background. When it ends, relay its line. Accounts go in through these windows, not through the chat.
