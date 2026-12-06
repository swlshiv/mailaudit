# ideas2-already-coming: Should the app check a pasted marketplace cart, line by line, against the ledger before the owner pays?

**Set:** ideas2-already-coming | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas-r2/mockups/already-coming.html
**Already ruled or built:**
- `tally-pools-on-the-exact-name`: Tally pools by exact product name. The cart check reads names the same way, so F6 and F7 depend on it.
- `csv-import-stays-web`: CSV import stays on the web app, and the native app has no import. F12 would bring import to the phone, so it needs a ruling.

**Question:** Should the app check a pasted marketplace cart, line by line, against the ledger before the owner pays?

## Features
Each feature is one yes/no for the owner.
- **F1 Already-coming drawer** (tag: panels-overlay): If yes, a masthead button opens a drawer over Tally for checking a cart. The drawer reads the ledger and writes nothing. Cost or catch: one more masthead control. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (drawer closed, drawer paste pane, drawer results pane).
- **F2 Line-by-line verdicts** (tag: cart-check): If yes, the owner pastes a cart, and each line gets one verdict, such as "coming", "have", "claim filed" or "not in your ledger". Cost or catch: nothing is saved, and closing the drawer discards the paste. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (normal, nothing pasted, cart results).
- **F3 Last paid, lowest price and buys** (tag: money-view): If yes, each result row shows what the owner paid last time, the lowest price on record, and how many copies they have bought. Cost or catch: read-only, so nothing new is stored. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (results table columns).
- **F4 Last-sync warning on the check** (tag: sync-status): If yes, the drawer shows when the phone last synced, and turns amber with a "Sync now" button when the last sync is hours old. Cost or catch: one more line above the results. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (as-of-sync line, stale state).
- **F5 Orphaned footer link** (tag: orphaned-link): If yes, the results name how many orphaned envelopes are unmatched and may hold cards on the list, with a button that opens Orphaned. Cost or catch: a hint only, since the envelopes are not matched to any order. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (orphan footer, Open Orphaned).
- **F6 Two printings listed on press** (tag: name-match): If yes, a card name that matches two printings shows "2 possible", and pressing it lists both without picking one. Cost or catch: a later slice, and one more press before the counts show. Alternative to F7. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (two printings, later).
- **F7 Both printings' counts inline** (tag: name-match): If yes, a card name that matches two printings shows the counts for both printings in its row at once. Cost or catch: a longer row when two printings match. Alternative to F6. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (normal state, cart line 2).
- **F8 Playset targets with a Short warning** (tag: playset-target): If yes, the owner sets a target per product, such as "want 4", and a row says "Short" when cart, coming and have add up to less than the target. Cost or catch: a stored target per product, and the plan's fifth owner decision on targets is still open. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (targets, later).
- **F9 Share from the marketplace app** (tag: share-in): If yes, on the phone, text shared from the marketplace app opens in the drawer already pasted, with a "From share sheet" tag. Cost or catch: native app only, and the desktop has no share sheet. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (share sheet, later).
- **F10 Paste box at the bottom of the phone** (tag: paste-placement): If yes, the paste box sits at the bottom of the phone, within thumb reach. Cost or catch: the phone only; the desktop keeps the box at the top. Alternative to F11. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (paste box at bottom).
- **F11 Paste box at the top** (tag: paste-placement): If yes, the paste box stays at the top of the phone drawer, as the plan has it. Cost or catch: on the phone the box is out of thumb reach. Alternative to F10. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (paste box on top).
- **F12 Import button in the empty drawer** (tag: import-flow): If yes, the drawer's empty state has an import button, so the owner need not leave the drawer to import orders. Cost or catch: on the phone this brings CSV import to the native app, which `csv-import-stays-web` keeps on the web. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html (no orders yet, import from drawer).

## Also drawn
- **Over-long cart refused** (tag: cart-check): If yes, a cart paste over 500 lines is refused with a message beside Check, and nothing is checked or cut quietly. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html.
- **Message for a pasted page header** (tag: cart-check): If yes, a paste with no card lines gets a message that names the fix, paste the item list, with one sample line. Seen in: docs/design/design-churn/ideas-r2/mockups/already-coming.html.
