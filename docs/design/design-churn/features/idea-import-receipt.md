# idea-import-receipt: Should an import show what it will add before it writes, and can the whole import be undone in one step?

**Set:** idea-import-receipt | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/import-receipt.html, docs/design/design-churn/ideas/plans/trust.md (its "Phase 2: import-receipt, fleshed out" section; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `imports-merge-never-replace` (invariant: imports merge, never replace): the receipt keeps this rule. A re-import keeps every held line and its received state.
- `csv-import-shows-a-summary` (built): after a CSV import, the app states how many lines it read. The receipt would show its counts before the merge instead.
- `csv-import-stays-web` (ruled): the native app has no CSV import. A native receipt would cover extension orders only.
- `undo-removes-only-its-delta` (ruled): undo removes only its own change. A CSV import clears the undo bar today. An undo for a whole import is new.
- `recent-checks-can-be-undone` (the recent-checks log): a whole import would be one log entry. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).
- `saved-state-shape` (invariant): an import tag on each card is a new field, and the owner rules that first.
- `orders-extension` (plan, built per debt `orders-job-unbuilt`): the browser extension and the Worker's order route are built and feed one merge. The extension's orders would arrive in this receipt.

**Question:** Should an import show a receipt of what it will add before it writes, and should the whole import be undoable in one step?

## Features
Each feature is one yes/no for the owner.
- **F1 Count new, already-held, doubled and different lines before the merge** (tag: import-flow): If yes, you see four counts and can open each one before anything is written. Cost or catch: needs a rule for what counts as a double, and moves the built after-merge summary before the merge. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html (receipt sheet: New 112, Already here 12, Looks doubled 4, Differs 0).
- **F2 Add anyway on a doubled line** (tag: import-flow): If yes, you can flip a doubled line so it adds as a genuine second copy. Cost or catch: the add total rises only for lines you flip. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html (doubled list with "Add anyway").
- **F3 Undo a whole import in one step** (tag: undo-log): If yes, a banner offers Undo import, and one tap removes what that import added. Cost or catch: each added card needs an import tag, a new field under `saved-state-shape`. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html ("Undo import" banner and the "Done with undo" state).
- **F4 Undo names the cards it keeps** (tag: undo-log): If yes, an undo that reaches cards you have touched since the import keeps them and lists them by name. Cost or catch: "touched" means ticked, photographed or stamped, so the log and photos must be read at undo time. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html ("Undo removes 104 cards. 8 stay because you ticked or photographed them since").
- **F5 Extension orders in the same receipt, with their source named** (tag: orders-extension): If yes, orders from the browser extension show in this receipt, labelled with their source, and add nothing until you confirm. Cost or catch: the extension's merge is built, but this receipt is not. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html (extension receipt with Differs 2 and the source label).
- **F6 Differs lines keep your held data** (tag: import-flow): If yes, a line that differs from what you hold shows under Differs, and nothing you hold is overwritten. Cost or catch: this conflicts with the ruled tracking refresh in `imports-merge-never-replace`, which already writes the incoming tracking number on a key clash. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html (Differs list, extension receipt).
- **F7 Two screens on the folded-open iPhone** (tag: duo-layout): If yes, the receipt puts the counts on the left screen and the open list on the right. Cost or catch: the iPhone Duo already runs two-page layouts (`duo-card-in-hand`); this adds a receipt page. Seen in: docs/design/design-churn/ideas/mockups/import-receipt.html (two-screen phone).
