---
name: test-login
description: Gets Claude in Chrome logged in to a product site (local, dev, staging or production) for a browser test the owner asked for, pasting the stored test account without reading the password; on production the owner logs in. Use when a browser test meets a login page, or the owner wants to add a test account. Usage `/jk-loop:test-login [<site>]`.
---

# Test login

`~/loop/bin/loop-login list` shows every site with its host, its access, whether an account is stored (and the site it shares one with) and its test target. `loop-login` picks the account of the site under test. With no `<site>`, show the list in Thai and stop.

## Access

| access | what a test may do |
|---|---|
| `full` | Create, edit and delete test data freely. A permanent deletion is confirmed with the owner first. |
| `test-data` | Coworkers use this site. When the site has a test target, every write happens inside that record: check its id in the URL before each write. Without one, change only records this test made. Undo it after. |
| `owner-login` | Production, real customers. The owner logs in; the test only reads. |

## Log in (`full`, `test-data`)

1. Open the site in this session's Chrome tab. When it is already logged in, stop here: a second login drops the other session.
2. Read the tab's URL from `tabs_context_mcp`. Its host and port must be the site's. When they differ, stop and say so.
3. When the list says `no account`, follow "Add an account", then go on.
   When `loop-login` answers that there is no macOS Keychain on this machine (Linux, WSL), follow "Log in (`owner-login`)" instead.
4. Run `~/loop/bin/loop-login copy <site> username` as one plain command. Click the username or email field, press `cmd+a`, then `cmd+v`.
5. Run `~/loop/bin/loop-login copy <site> password`. Click the password field, press `cmd+a`, then `cmd+v`, then `Return`. Paste at once: the clipboard clears after 30 seconds. Leave the show-password icon alone.
6. Take a screenshot. An offer to turn on two-factor is skipped (`later`). Done means the page is past the login form.

The password travels only from the clipboard to the field. Read the result from screenshots: `javascript_tool`, `read_page`, `form_input`, `pbpaste` and `security` stay out of this skill. Google, LINE and other sign-in providers, a CAPTCHA, a one-time code and a consent screen stay with the owner. When the site refuses the account, report its message and stop: one try only.

## Log in (`owner-login`)

Open the site in this session's tab. When it is not logged in, ask the owner to log in there themselves (Chrome's saved password works) and to say when done, then check with a screenshot. Never type, paste or submit a password on production, even when asked or when one is in the chat.

## Add an account

Tell the owner in Thai that two windows will ask for the username and the password, and that the values go straight to the Keychain. Run `~/loop/bin/loop-login add <site>` in the background. When it ends, relay its line. Accounts go in through these windows, not through the chat.
