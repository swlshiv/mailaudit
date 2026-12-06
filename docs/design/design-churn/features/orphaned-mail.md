# orphaned-mail: How should an envelope with no known sender be kept and matched?

**Set:** orphaned-mail | **Change size:** large | **Where:** native
**Mockups:** docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-1-notes.md, docs/design/design-churn/mockups/orphaned-mail-blind-2.html, docs/design/design-churn/mockups/orphaned-mail-blind-2-notes.md
**Already ruled or built:**
- `orphaned-mail-never-decides` (invariant): the app may rank the packages an envelope could have come from. It never auto-assigns a match, and it never checks off a card the person did not record.
- `candidates-skip-date-filter` (built): the candidate ranking takes no date range, on purpose.
- `orphan-entry-takes-one-input` (built): saved envelopes sit in a pile, newest first. Cancel keeps the draft.
- `envelope-names-match-normname` (built): typed card names match ledger names only after normalizing.
- `lost-mail-flags-use-order-date`: the may-be-lost flag counts from the order date, at 14 and 30 days.
- `recent-checks-can-be-undone` (ruled; built on the web by `recent-log-web`, native half open in `recent-log-unbuilt`): recent actions can be undone by tap.

**Question:** How should the Orphaned screen hold an envelope with no known sender and help find its sender: as a list of kept envelopes, a board of open orders, or one list with clue chips?

## Features
Each feature is one yes/no for the owner.
- **F1 Shelf: kept envelopes first** (tag: orphaned-composer): If yes, the first screen lists each kept envelope with its day, its card names and how many open orders still fit, and a tap opens that envelope's page. Cost or catch: two screens to reach a match. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-2.html. Overlaps: alternative to F2 and F3.
- **F2 Sieve: a board of every open order** (tag: orphaned-view): If yes, every open order sits as a tile, and each clue turns over the tiles that do not fit. Cost or catch: the biggest change here, and it needs every open order on one screen. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html. Overlaps: alternative to F1.
- **F3 Line-up: one list with clue chips** (tag: orphaned-view): If yes, the open orders form one list, the clues sit above it as switchable chips, and orders ruled out stay listed beneath a line. Cost or catch: a clue field and its suggestions take the bottom of the screen. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-2.html. Overlaps: alternative to F1.
- **F4 Preview what each clue would leave** (tag: orphaned-match): If yes, while a card name or day is added, the sheet shows how many open orders would remain. Cost or catch: a count runs with each choice. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html.
- **F5 Undo a match in place** (tag: undo-log): If yes, after a match, the envelope's row (Shelf) or the bottom bar (Sieve) shows Undo where the match button was. Cost or catch: the tap-undo rule in `recent-checks-can-be-undone` must cover envelope matches, and the native undo is still open. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-2.html.
- **F6 Partial sender name finds the sender** (tag: search): If yes, a clue like "pine" or "rtley" finds any sender whose name holds it, and the part that fits is highlighted. Cost or catch: short fragments match many senders, and the normalized-name rule covers card names only. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-2.html.
- **F7 Keep a city note** (tag: orphaned-match): If yes, a city on the label is saved as a note only, and it never rules an order out, since orders hold no city. Cost or catch: a new stored note field on the envelope. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-2.html.
- **F8 Rule out orders placed after the envelope came** (tag: orphaned-match): If yes, an order placed on or after the day the envelope came drops out of the Shelf or turns over on the Sieve. Cost or catch: departs from `candidates-skip-date-filter`, whose ranking takes no date. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-1.html, docs/design/design-churn/mockups/orphaned-mail-blind-2.html.
- **F9 Show ruled-out orders with their reason** (tag: orphaned-view): If yes, orders a clue rules out stay visible in a "Ruled out" disclosure or a flat dashed list, each with its reason. Cost or catch: a longer screen, and the list is no longer only the fits. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-2.html. Overlaps: shows what F8 rules out.
- **F10 Keep an unknown card name, switched off** (tag: orphaned-match): If yes, a typed card name that no open order has is kept and switched off, with the note "In no open order, so it starts off". Cost or catch: a typo cannot rule an order out, but it stays on the list. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-2.html. Overlaps: record-envelope#F11.

## Also drawn
- **Keep the envelope at the first press** (tag: orphaned-composer): If yes, the envelope is kept at the first press, with a shutter or "Keep without a photo", and the sheet says it stays until it is matched. Seen in: docs/design/design-churn/mockups/orphaned-mail-blind-2.html.
