# idea-mail-drop: Should marketplace order, shipping and refund emails forwarded to a private address fill the list by themselves?

**Set:** idea-mail-drop | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/mail-drop.html, docs/design/design-churn/ideas/plans/ingestion.md (its "Phase 2: mail-drop and tomorrows-envelopes, fleshed out" section, mail-drop part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `orders-extension` (plan; built per debt `orders-job-unbuilt`): the browser extension and the Worker's order route are built, and they feed one merge. Mail drop would feed the same merge.
- `sync-revamp-cloudflare` (ruled, built): the Worker is the sync store. An inbound mail receiver would sit on the Worker, which that record does not cover. Whether the Worker can take inbound mail is unknown.
- `imports-merge-never-replace` (invariant): an email that adds lines must keep every held line.
- `lost-mail-flags-use-order-date` (ruled, built): the 14 and 30 day warnings count from the order date. A shipped date from email would change that clock.
- `stamped-package-hides-lost-flag` (ruled, built): a refund email proposes the Refunded stamp and never sets it. That keeps the stamp as the only cause for this hide.
- `recent-checks-can-be-undone` (the recent-checks log): each automatic change is one log entry with undo. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).
- `the-token-is-a-credential` (invariant): the invariant covers the device key and a GitHub token. The forwarding address is a new secret it does not cover yet.

**Question:** Should marketplace order, shipping and refund emails forwarded to a private address update the list without a click?

## Features
Each feature is one yes/no for the owner.
- **F1 Forward marketplace emails to a private address** (tag: mail-drop): If yes, a private forwarding address in Settings takes your marketplace emails, and a test email confirms it. Cost or catch: needs inbound mail on the Worker, which is unknown today, and the address must be rotatable. Seen in: docs/design/design-churn/ideas/mockups/mail-drop.html (setup card: "Waiting for test…", "Test received"). Overlaps: idea-tomorrows-envelopes#F1.
- **F2 Order emails add or merge lines by themselves** (tag: mail-drop): If yes, a confirmation email creates or merges its lines, matched by order id, and marks them "from email". Cost or catch: each change is a log entry with undo. The extension and this path share one merge, so whichever arrives first makes the line. Seen in: docs/design/design-churn/ideas/mockups/mail-drop.html (Packages row "from email"; log entries).
- **F3 Shipping emails give a real shipped date** (tag: lost-mail-flag): If yes, a shipping email sets a shipped date, and the lost-mail warning counts from that date, not the order date. Cost or catch: changes the clock `lost-mail-flags-use-order-date` rules. Seen in: docs/design/design-churn/ideas/mockups/mail-drop.html (log: "marked shipped").
- **F4 Refund emails propose a Refunded stamp** (tag: refund): If yes, a refund or cancel email shows a card asking "Stamp refunded?" with Stamp or Ignore. It never sets the stamp itself. Cost or catch: you still tap to stamp. Seen in: docs/design/design-churn/ideas/mockups/mail-drop.html (attention card: "Refund email", [Stamp] [Ignore]).
- **F5 Show emails the server could not read** (tag: mail-drop): If yes, an email that cannot be parsed shows as "1 email could not be read", so none drops silently. Cost or catch: needs a second attention state on the list. Seen in: docs/design/design-churn/ideas/mockups/mail-drop.html ("could not be read").
