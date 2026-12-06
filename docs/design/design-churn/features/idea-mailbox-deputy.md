# idea-mailbox-deputy: Should a helper who brings in the mail report the envelope count, without seeing what you bought?

**Set:** idea-mailbox-deputy | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/mailbox-deputy.html, docs/design/design-churn/ideas/plans/wild-card.md (its "Phase 2: mailbox-deputy, fleshed out" section; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `the-token-is-a-credential` (invariant): the device key and a GitHub token stay outside the ledger. A helper's link is a second credential kind on the Worker, which the invariant does not cover yet.
- `sync-revamp-cloudflare` (ruled, built): the Worker is the sync store, so a helper's link would be held there.
- `orphaned-mail-never-decides` (invariant): the helper's tray decides nothing, as the Orphaned pile decides nothing.
- `lost-mail-flags-use-order-date` (ruled, built): a helper's count never changes the lost-mail warning. The plan keeps that rule.
- `saved-state-shape` (invariant): a helper's report sits beside the check-in records, not inside them, so the saved shape keeps its form.
- `recent-checks-can-be-undone` (the recent-checks log): each helper report is one log entry with undo. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).

**Question:** Should you be able to give a helper a link or fridge code that lets them log how many envelopes came in, and nothing else?

## Features
Each feature is one yes/no for the owner.
- **F1 Helper link or fridge code** (tag: deputy-pass): If yes, you add a named helper and get a QR code, a share link and a printable fridge sheet. Cost or catch: a second credential kind on the Worker, which the token rule does not cover yet. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html (buyer settings: "Active pass", QR placeholder, "Print fridge sheet", "Add a deputy").
- **F2 Helper reports how many envelopes came in** (tag: deputy-pass): If yes, the helper sets a count with a stepper, adds an optional note, and taps Done. Cost or catch: a new report record kept beside the check-ins. The helper cannot mark a package or change a warning. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html (helper page: stepper at 4, note field, Done).
- **F3 Helper sees a rounded expected count** (tag: deputy-pass): If yes, the helper's page shows the week's expected count as a rounded range, such as about 5 to 7 envelopes. Cost or catch: your device works out the range and sends only the rounded figure. The plan puts this in the second slice. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html ("Expected this week", marked slice 2).
- **F4 Tray banner on your home screen** (tag: deputy-pass): If yes, your home screen shows the helper's count, when it came, and how many you have checked in since. Cost or catch: the count falls as you check in and clears at zero. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html (buyer home: "Tray: 4 envelopes from… 1 checked in").
- **F5 Helper link lasts 30 days and can be revoked** (tag: deputy-pass): If yes, each helper's link expires after 30 days, and you can revoke it at once. Cost or catch: reports already made stay after a revoke. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html ("Active until 6 Dec", "Revoke", "This link is no longer active").
- **F6 Undo a helper's report for ten minutes** (tag: undo-log): If yes, the helper sees Undo for ten minutes after a report, and you see each report in the recent-checks log with its own undo. Cost or catch: rides on the recent-checks log, which is built on web only. Seen in: docs/design/design-churn/ideas/mockups/mailbox-deputy.html ("Undo (9 min left)"; "Recent checks" entry).
