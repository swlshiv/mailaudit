# idea-seller-record-card: Should tapping a seller's name open a card of how that seller has done with you?

**Set:** idea-seller-record-card | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/seller-record-card.html, docs/design/design-churn/ideas/plans/sellers.md (its "Phase 2: seller-record-card, fleshed out" section; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `check-in-time-field` (plan, built): each line keeps the time of its last real check-in (`checkedInAt`). Arrival dates for median days already exist.
- `packages-group-by-order-seller` (ruled, built): packages are keyed by order and seller. A seller's record groups by the same exact seller name.
- `one-stamp-per-package` (ruled, built): a package holds one stamp from six fixed kinds. The card's stamp counts use those kinds. Problem kinds would add new kinds.
- `lost-mail-flags-use-order-date` (ruled, built): the lost-mail warning. The card's "usually N days" line sits beside it and leaves its threshold unchanged.
- `orphaned-mail-never-decides` (invariant): orphaned mail counts toward a seller only after a match the owner makes.

**Question:** Should tapping a seller's name open a card of that seller's history with you: orders, cards in, days to arrive, spend and stamps?

## Features
Each feature is one yes/no for the owner.
- **F1 Tap a seller name to open its record** (tag: seller-history): If yes, each seller name on a package row opens the record beside the list. Cost or catch: a new sheet on iPhone, a side panel on web, and a second screen on the folded-open phone. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html (seller record card, folded and open).
- **F2 Orders, cards in and money spent** (tag: seller-history): If yes, the record shows the seller's orders, cards in out of cards owed, and money spent. Cost or catch: read-only from data already held. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html ("4 orders · 31 of 31 cards · $18.40").
- **F3 Median days to arrive, with a range** (tag: seller-history): If yes, the record shows the median days from order to arrival, and the range. Cost or catch: uses the arrival times in `check-in-time-field`. Too few orders show "too few orders" instead. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html ("median 6 days (4–9)").
- **F4 "Usually N days" beside a late order** (tag: lost-mail-flag): If yes, an open order shows "day 14, usually 6" beside the warning state. Cost or catch: display only. The warning's own threshold stays as it is. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html ("usually").
- **F5 Stamps counted by kind** (tag: seller-history): If yes, the record counts the seller's stamps by kind, such as claim filed and refunded. Cost or catch: uses stamps already set, so no new input. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html (stamp counts: "Claim filed", "Refunded").
- **F6 Problem stamps for a seller** (tag: seller-history): If yes, four problem kinds join the stamp list, so the record counts wrong printing, wrong condition, poor packing and short counts. Cost or catch: new stamp kinds extend the fixed list in `one-stamp-per-package`. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html (option "Problem-kind stamps").
- **F7 Verdict word such as "Reliable"** (tag: seller-history): If yes, the record shows a verdict word, and shows "too few orders" under three orders. Cost or catch: a judgement the counts do not state; the plan prefers counts only. Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html (option "Verdict word": "Reliable", "Too few").
- **F8 Spend net of refunds** (tag: refund): If yes, the record's spend subtracts refunded amounts. If no, it shows spend gross, with refunds as a stamp count. Cost or catch: no refund amount is stored today, so net spend needs one (see idea-recovery-ledger#F3). Seen in: docs/design/design-churn/ideas/mockups/seller-record-card.html (option "Spend net of refunds"). Overlaps: idea-recovery-ledger#F3.
