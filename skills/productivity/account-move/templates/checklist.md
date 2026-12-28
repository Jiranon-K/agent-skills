# Move to the new Claude account

From the old account to the one at {{NEW_DOMAIN}}. Each box says who does it: `Admin` is whoever runs Claude in the organization, `Me` is a sign-in, a secret or a decision, `Claude` is work to hand over. The old account stays open until the new one has passed step 7.

## 1. Ask the admin

- [ ] Admin · **Needed: a seat that includes Claude Code**: new Enterprise plans have one seat type with it, older ones need Chat + Claude Code or Premium ([seats](https://support.claude.com/en/articles/13393991-purchase-and-manage-seats-on-enterprise-plans))
- [ ] Admin · **Needed: Projects can run**: not with zero data retention, customer-managed keys or HIPAA. An Owner turns on Cloud sessions, Chat and Cowork unified, then Project coordinator ([projects](https://code.claude.com/docs/en/claude-projects))
- [ ] Admin · **Needed: GitHub access to my repos**: {{GITHUB_REPOS}}
- [ ] Admin · **Needed: my connectors are allowed**: {{CONNECTORS}}
- [ ] Admin · **Needed: I can create cloud environments and network secrets**
- [ ] Admin · **Scheduled tasks and Remote Control are on**: both are switches of an Owner ([Remote Control](https://code.claude.com/docs/en/remote-control))
- [ ] Admin · **Permission modes**: the organization decides about bypass permissions, not the user ([modes](https://code.claude.com/docs/en/permission-modes))
- [ ] Admin · **Limits on plugins, MCP servers, hooks and models**: managed settings can block my own
- [ ] Admin · **Monthly budget**: usage-based plans bill what is used, unlike a flat personal plan ([billing](https://support.claude.com/en/articles/11526368-how-am-i-billed-for-my-enterprise-plan))
- [ ] Admin · **Claude in Chrome, Artifacts, IP allowlist or VPN**
- [ ] Admin · **Claude Duet**: a private beta on Enterprise that the organization asks for ([Duet](https://support.claude.com/en/articles/17631495-get-started-with-claude-duet))

## 2. Collect from the old account

- [ ] Claude · **Refresh the inventory**
- [ ] Me · **Save the memory of each project**: {{PROJECTS}}
- [ ] Me · **Copy my instructions and work memory**: keep them in a local note
- [ ] Me · **Let Duet write down its setup**: its chats, tasks and notes do not move
- [ ] Me · **Download my uploaded skills**: claude.ai/customize/skills/yours
- [ ] Me · **Prepare new tokens and test logins**: do not revoke the old ones yet
- [ ] Me · **Export the old account's data**: Settings > Privacy. Artifacts are not in it
- [ ] Claude · **Nothing unfinished on this computer**: every worktree committed and pushed

## 3. Switch this computer

- [ ] Me · **Claude app**: sign out, then in with the new address. Old sessions leave the list, `claude --resume` in a terminal still opens them
- [ ] Me · **Terminal**: `/logout`, then `/login`. It is separate from the app
- [ ] Me · **Chrome extension**: the same account and organization as the app, or it does not connect ([Chrome](https://code.claude.com/docs/en/chrome))
- [ ] Claude · **Check this computer**: account, MCP servers, GitHub, plugins, permission mode

## 4. Set up the new account

- [ ] Me · **Connect GitHub**: install the Claude GitHub App on each repo
- [ ] Me · **Connect my connectors**: the same names as before, because prompts call them by name
- [ ] Claude · **Add the plugins**
- [ ] Me · **Upload my skills**
- [ ] Me · **Paste my instructions and work memory**: leave private things out
- [ ] Claude · **App settings**: as in the inventory
- [ ] Me · **Settings Claude cannot change**: Remote Control, SSH connections, microphone and screen permissions
- [ ] Claude · **Local scheduled tasks**

## 5. Create the environments and projects

- [ ] Claude · **Create the cloud environments**: one per product, with nothing in `Default`
- [ ] Me · **Type the network secrets and test passwords**: on the page itself, never in a chat
- [ ] Claude · **Create the projects**: {{PROJECTS}}, then read the saved instructions back
- [ ] Me · **Connect this computer to the projects**

## 6. Publish the pages again

- [ ] Claude · **Publish the Artifacts that are still used**: a private page does not open from another account
- [ ] Claude · **Replace the old links**
- [ ] Me · **Ask teammates to share their pages with the new account**

## 7. Test before real use

- [ ] Me · **Check each environment**: changes nothing
- [ ] Me · **One small task per project, to an open pull request**
- [ ] Me · **Cost of those tasks**: multiply by a normal day and compare with the budget

## 8. Switch the scheduled tasks

- [ ] Me · **Finish or hand off open work in the old account**
- [ ] Me · **Turn the tasks off in the old account**: claude.ai/code/routines
- [ ] Claude · **Create them in the new account**: only after the box above
- [ ] Claude · **Check the first runs**: nothing ran in both accounts

## 9. Claude Duet and the phone

- [ ] Me · **Take company work out of the old Duet**: its connectors and project access
- [ ] Me · **Set up Duet in the new account**: once the organization has it
- [ ] Me · **Phone app**: sign in, turn notifications on
- [ ] Me · **A way into the old account**: a second Chrome profile, or `CLAUDE_CONFIG_DIR=~/.claude-personal claude` in a terminal ([two accounts](https://code.claude.com/docs/en/authentication))

## 10. Close

- [ ] Me · **One week without the old account for work**
- [ ] Me · **Revoke the old tokens and delete the old secrets**
- [ ] Me · **Decide about the old plan**: Artifacts stay in that account
- [ ] Claude · **Clean up documents and memory**

## When something is not allowed

| Not allowed | Do this |
|---|---|
| Bypass permissions | auto mode, tried on one task first |
| My plugin marketplace | ask the admin to add the plugin for the organization, or keep the skills in the repo |
| Personal repos | move them to the organization's GitHub, before step 5 |
| Remote Control | cloud sessions work without this computer |
| Scheduled tasks | start the round by hand |
| Claude in Chrome | click the pages of steps 4 and 5 yourself, with `account-move copy` for the texts |
| Claude Duet | scheduled tasks for work, the old Duet for private things only |

## The way back

Turn the scheduled tasks off in the new account, on in the old one, and sign in to the old account on this computer. The prompt is `rollback`.
