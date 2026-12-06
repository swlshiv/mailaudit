# idea-shelf-at-check-in: Should each card you tick as received also record the shelf or box it goes on?

**Set:** idea-shelf-at-check-in | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/shelf-at-check-in.html, docs/design/design-churn/ideas/plans/collection.md (its "Phase 2: shelf-at-check-in, fleshed out" section; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `saved-state-shape` (invariant): a shelf is a new field on each received line. The owner rules that before the shape changes.
- `check-in-time-field` (plan, built): a per-line field was added beside the received counts, the same way a shelf would be. It is the precedent for the change.
- `recent-checks-can-be-undone` (the recent-checks log): a tick and its shelf would be one log entry, undone together. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).
- `no-layout-shift-under-pointer` (invariant): the shelf tray keeps its space from the start, so nothing moves under the pointer.
- `imports-merge-never-replace` (invariant): a re-import must keep the shelves already set.

**Question:** Should ticking a card as received also record the shelf or box it went to, so you can find it later?

## Features
Each feature is one yes/no for the owner.
- **F1 Shelf tray under the list at check-in** (tag: shelf): If yes, a tray below the list reads "Shelf: Binder B", defaults to the last shelf used, and changes with a tap. Cost or catch: a new field on each received line, under `saved-state-shape`. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html (check-in state: "Shelf: Binder B · change").
- **F2 Shelf picker with recent shelves as chips** (tag: shelf): If yes, a sheet over the tray lists recent shelves as chips, with a "+ New" button. Cost or catch: shelf names are free text, so nothing checks them against a fixed list. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html (picker: "Binder B", "Deck: Tidewall", "Trade box", "+ New").
- **F3 Look up a card to see its count on each shelf** (tag: shelf): If yes, a search for a card shows how many sit on each shelf, and what they cost. Cost or catch: read-only, from the shelf field. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html (lookup: "Ember Drake ×3: Binder B 2, Trade box 1 · paid $0.75").
- **F4 Cost split by shelf in Tally** (tag: money-view): If yes, the per-product cost total gains a breakdown by shelf. Cost or catch: a breakdown only; the basis does not change. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html ("New: breakdown by shelf").
- **F5 Shelf list on the folded-open iPhone's second screen** (tag: duo-layout): If yes, the right-hand screen lists one shelf's cards, newest first, with its total. Cost or catch: the plan leaves this out of the first slice. The iPhone Duo already has two pages (`duo-card-in-hand`). Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html (folding phone: "Binder B: 112 cards, $31.40 paid"; "New: shelf screen, not in slice 1").
- **F6 Orphaned cards can take a shelf** (tag: orphaned-composer): If yes, a card in the Orphaned pile can be put on a shelf. Cost or catch: a shelf says where a card sits, and nothing about who sent it. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html ("New: shelf on an orphaned card").
- **F7 Undo the tick and its shelf together** (tag: undo-log): If yes, undoing a tick also clears its shelf, in one log entry. Cost or catch: rides on the recent-checks log, which is built on web only. Seen in: docs/design/design-churn/ideas/mockups/shelf-at-check-in.html ("Undo reverses the tick and its shelf as one log entry").
