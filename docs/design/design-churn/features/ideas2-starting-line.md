# ideas2-starting-line: On the first import, should the owner name the day they started watching their mail, so that older orders count as arrived in one step?

**Set:** ideas2-starting-line | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas-r2/mockups/starting-line.html
**Already ruled or built:**
- `check-in-time-field` (built): each rising count sets the line's check-in time, so the one-step marks set it too.
- `csv-import-stays-web` (decision): CSV import stays on the web app. The panel follows the import receipt, so if an import runs on the phone this record applies.
- `csv-import-shows-a-summary` (decision): an import shows a summary notice. The panel sits under that import receipt.
- `native-bulk-check-in` (decision): the native Mark all received and Clear check-ins work on cards and Tally rows. F2 is a one-step mark for older orders, not for a card.
- `saved-state-shape` (invariant): the saved state keeps a fixed shape, so a ledger-level start date needs a ruling before it is stored.

**Question:** On the first import, should the owner name the day they started watching their mail, so that older orders count as arrived in one step?

## Features
Each feature is one yes/no for the owner.
- **F1 Name the day you started watching** (tag: first-run): If yes, after an import, the owner sets a start date with a day stepper and a live count of the orders on or before it. The stepper, the count and the button do not move. Cost or catch: the start date is a ledger-level value that needs its own ruling before it is stored. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (when did you start watching your mail, date stepper and live count).
- **F2 Mark older orders arrived in one step** (tag: first-run): If yes, every order on or before the start date counts as arrived in one press, with Undo. The button then becomes a result line in the same place. Cost or catch: each mark is a plain check-in, so every order marked sets its check-in time, and an order that already has a check-in or claim stamp is left alone. Alternative to F3. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (treat these older orders as arrived, button becomes the result line, 14 orders already checked in).
- **F3 Start with everything outstanding** (tag: first-run): If yes, the owner can skip the one-step mark, and every order starts outstanding. The panel becomes one line, and Undo brings the question back while the owner stays in that view. Cost or catch: every older order must be checked by hand as mail comes. Alternative to F2. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (start with everything outstanding).
- **F4 Name the orders that never came** (tag: first-run): If yes, the owner can switch orders to "Never came", which leaves them outstanding, and an order that came in part opens its per-card switches. Cost or catch: a per-card switch for a partial envelope adds rows to the panel. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (two orders switched to never came, per-card switches, never came, stays outstanding).
- **F5 Offer the line again on a later import** (tag: first-run): If yes, a later import into a ledger that already has check-ins offers the one-step mark again for the older orders, and Review opens the same panel with its line on the first import day. Cost or catch: the offer repeats on every later import that has older orders. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (later import, offer in the import receipt, press Review).
- **F6 Preview beside the panel on an open phone** (tag: duo-layout): If yes, on an unfolded phone the preview of the imported orders sits on the second screen, beside the panel. Cost or catch: a separate layout for the open phone. Seen in: docs/design/design-churn/ideas-r2/mockups/starting-line.html (preview on the second screen, unfolded pose).
