# ideas2-claim-clock: Should each late order count down to its claim deadline, with one weekly claim day that drafts the claims?

**Set:** ideas2-claim-clock | **Change size:** medium | **Where:** native
**Mockups:** docs/design/design-churn/ideas-r2/mockups/claim-clock.html
**Already ruled or built:**
- `lost-mail-flags-use-order-date`: the app flags lost mail at 14 and 30 days from the order date. The mockup's 30-day window matches that. Its footer says "set by you", but no control draws it, so the window is fixed.
- `one-stamp-per-package`: "Mark filed" uses the one stamp a package can hold, and setting it again re-dates it.
- `stamped-package-hides-lost-flag`: a stamp hides the lost-mail warning, so a filed claim also drops the warning.
- `a-refund-leaves-every-count`: refunded packages leave every count. F7 shows the refunded amount beside the counts.
- `recent-checks-can-be-undone` (built on web; native half open as debt `recent-log-unbuilt`): recent actions can be undone by tap. F6 uses that log.
- `orphaned-mail-never-decides` (invariant): orphaned mail never decides anything, so F8 is a hint only.

**Question:** Should each late order count down to its claim deadline, with one weekly claim day that turns each claim into a draft to copy?

## Features
Each feature is one yes/no for the owner.
- **F1 Countdown beside the lost-mail warning** (tag: claim-helper): If yes, each late order shows how many days remain to claim, beside the lost-mail warning in Packages, on any day. Cost or catch: a second badge on each late row. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (Packages, any day; countdown badge). Overlaps: claim-a-lost-package#F1.
- **F2 Claim day strip on Saturdays** (tag: claim-helper): If yes, on Saturday, a strip in Packages says "Claim day" and opens the claim sheet. Its slot is held on every other day, so no row moves when it appears. Cost or catch: a fixed slot that stays empty six days a week. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (claim day strip, not claim day).
- **F3 Claim day sheet grouped by status** (tag: claim-helper): If yes, the claim sheet groups late orders into "File this week", "Not open yet" and "Window closed", each with its total. A seller with several late orders gets one row per order. Cost or catch: a sheet with three totals to keep right. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (claim day sheet, window closed, filed no refund). Overlaps: claim-a-lost-package#F1.
- **F4 Copy the claim text** (tag: claim-helper): If yes, each row has a draft claim built only from order fields, with a "Copy claim" button. If the clipboard refuses, the draft shows in a box with its text selected. Cost or catch: the app never opens the marketplace's claim form, so the owner pastes the text there. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (drafted text, copied, clipboard refused).
- **F5 Mark filed, with Undo** (tag: claim-helper): If yes, "Mark filed" sets the existing "claim filed" stamp dated today, and Undo removes it. The row stays in place until the sheet is opened again. Cost or catch: the stamp also hides the package's lost-mail warning. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (marked filed, filed today, undo).
- **F6 Let go, with Undo in recent checks** (its undo: ruled, unbuilt: recent-checks-can-be-undone) (tag: undo-log): If yes, a row can be written off with "Let go", with no confirmation. It goes into the recent-checks log, and Undo in the row reverses it. Cost or catch: needs a write-off field that the mockup marks as a later slice. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (let go and undo, window closed).
- **F7 Refunded amount counted as recovered** (tag: money-view): If yes, a refund stamp moves the amount from claimed to recovered, and the sheet shows it. Cost or catch: waits on a recovery ledger from round 1 that may not have landed. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (refunded stamp, recovered ledger).
- **F8 Orphan hint on a claim row** (tag: orphaned-link): If yes, a claim row notes when orphaned envelopes have arrived since the order was placed, and says to look before filing. Cost or catch: a hint only, since it never clears an order or files a claim. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (two orphans arrived since, orphan hint).
- **F9 Arrived after the claim: cancel note** (tag: claim-helper): If yes, when cards arrive after a claim was filed, the row says so and offers a second draft that asks the seller to cancel the claim. Cost or catch: a second draft to keep correct. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (arrived after claim, cancel note ready).
- **F10 Draft lists only the missing cards** (tag: claim-helper): If yes, when some cards arrived, the draft lists only the missing cards and totals only them, with no shipping. Cost or catch: the draft text varies by what arrived. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (some cards arrived, has not arrived).
- **F11 File by hand when the order date is missing** (tag: claim-helper): If yes, an order with no readable date says so, and still offers the draft and the stamp for filing by hand. Cost or catch: no deadline can be counted for that order. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html (no order date, file by hand).

## Also drawn
- **Claims from the Packages menu on any day** (tag: claim-helper): If yes, the claim sheet opens from a Claims entry in the Packages menu on any day, not only on claim day. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html.
- **Plain line when nothing is late** (tag: claim-helper): If yes, with no late orders the claim sheet reads one plain line, with no celebration and no nudge. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html.
- **Closed rows offer only Let go** (tag: claim-helper): If yes, a row past its last claim day greys out, reads "Closed" with the days, and offers only Let go. Seen in: docs/design/design-churn/ideas-r2/mockups/claim-clock.html.
