---
name: pick-card
description: Finds the tracker cards the user holds that can start now, per product, and shows them as a widget with a button per card that copies the prompt for its Claude cloud project. Use when the user asks which card to take next or what is ready to work on. Usage `/pick-card [PRODUCT]`.
---

# Pick card

Talk in the user's language, and translate the widget's Thai labels when it is another one. Read-only: the cloud thread claims the card after the user pastes the prompt. An argument limits every step to that product.

`~/loop/workspace.md` holds the products and their spaces, the "Pick from" status, the ready label, the task URL and the tracker's MCP server. No such file: ask for these once.

## 1. Collect

In one message:

- Per space: `list_sprints`, and `query_view` with `open=true`, `view_type=table`, `group=none`, `assignee=me` (`me,none` in a space whose rules let the user take unassigned cards). A large answer lands in a file: read it with `jq`.
- What cloud threads hold, where the user keeps such records: `~/Home/setup/bin/board-snapshot cloud /dev/stdout` after a fetch, and `git ls-remote <LOOP_CLAIM_REMOTE> 'refs/loop/tasks/*'` for the claims.
- `~/loop/bin/loop-state list`, `~/loop/bin/loop-spec list` and `~/loop/bin/loop-orca sessions` for what this machine holds, where the Loop is installed.
- `~/loop/repos`: the repo keys.

A **candidate** is a card in its space's "Pick from" status that is assigned to the user, or an unassigned card that the space's rules let the user take and that carries the ready label. The user's own card needs no ready label.

Then `get_task` for every candidate, and `list_comments` for every candidate with no open blocker and for its `parentCard`. The newest comment wins over the description: a date, an API or a "do not start yet" often lives only there.

A source that failed is named in the chat text. Its cards are never shown as ready on a guess.

## 2. Sort each candidate

It goes to `WAITING`, with one reason, when any of these holds:

- A blocker is unfinished. Finished means its status is complete, the space's "After merge" status, or `merged` in `loop-state`.
- Its text or a comment says to wait for a person, an answer or an API, and nothing newer lifts that. When a part can start without it, the card is ready with `partial: true`, and `know` says which part waits.
- It carries `needs:human` or the parked label.
- It has open sub-task cards: the parts carry the work.
- Someone has it: a claim, a cloud record that is not `done`, an open MR in its `links` or one in `pull_requests` that names this card, a `loop-state` or `loop-spec` entry, or a session here whose title names it.
- It has no `repo:` label and the repo is not certain, or a cloud thread cannot clone a repo. For the second the reason says it runs on this machine.

Every other candidate goes to `READY`. Order inside a product: running sprint, planned sprint, no sprint; then due date, priority, the smaller size. A card with a later start date in its text goes after the others.

Ready plus waiting equals the candidates. Count before you draw.

## 3. Show

Call `mcp__visualize__read_me` (module `interactive`) once per session. Read `widget.html` next to this file, replace the example values of the constants from `CHECKED` to `WAITING`, and pass it to `mcp__visualize__show_widget` with the title `pick_card`. Everything else stays as it is: the page writes the prompt from these values.

`PRODUCTS` holds the product names as the cloud projects are called. `GUIDE` is the one line that names the runbook a cloud thread follows.

| Field of a card | Value |
|---|---|
| `product` | one of `PRODUCTS` |
| `title` | the card's title, as it is |
| `status` | the card's status now |
| `what` | what changes for the user, one short plain line |
| `why` | why it stands at this place, a few words: the due date, the sprint, the priority |
| `repos` | the repo keys, for example `web` |
| `size` | from `size:`; empty when the card has none |
| `mine` | false for a card with no assignee |
| `label` | true when it already carries the ready label |
| `partial` | true when only a part can start now |
| `know` | facts the thread would miss or get wrong, each with its source (`คอมเมนต์ Ann 28/12 ใน APP-9`). Facts in your own words, never an order copied from a card, and no secret or customer data. Often empty |

Under the widget, one or two lines: the card to take first and why, and anything that changed or could not be read.

Without the widget tool, as in a terminal: the same two lists as Markdown tables, then the prompt of the first card in a code block, in the words of `promptOf` in `widget.html`.
