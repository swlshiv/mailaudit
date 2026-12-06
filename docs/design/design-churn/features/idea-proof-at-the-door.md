# idea-proof-at-the-door: Should each card and envelope get a named outcome and a timed photo at the moment it is opened?

**Set:** idea-proof-at-the-door | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/proof-at-the-door.html, docs/design/design-churn/ideas/plans/loss-and-claims.md (its "Phase 2: proof-at-the-door and recovery-ledger, fleshed out" section, proof part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `stamped-package-hides-lost-flag` (ruled, built): only a stamp hides the lost-mail warning. An "Empty envelope" outcome would hide it with no stamp.
- `one-stamp-per-package` (ruled, built): a package holds at most one stamp from six fixed kinds. Outcomes are not stamps, so they need their own field.
- `lost-mail-flags-use-order-date` (ruled, built): the 14 and 30 day warnings that "Empty envelope" would silence.
- `saved-state-shape` (invariant): per-card outcomes and photo tags are new synced fields. The owner rules that first.
- `photos-stay-out-of-the-ledger` (ruled, built): photo blobs stay out of the ledger JSON, with only ids inside. Photo tags and times must follow that rule.
- `photo-thumbnails-and-viewer` (ruled, built): package photos already show as thumbnails and open in a full-screen viewer.
- `recent-checks-can-be-undone` (the recent-checks log): outcomes go into the log, so undo covers them. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).

**Question:** Should opening an envelope record each card as right, wrong, damaged or missing, and take a timed photo of the envelope and its contents?

## Features
Each feature is one yes/no for the owner.
- **F1 Mark a card wrong, damaged or missing** (tag: problem-outcome): If yes, each card line gets a Wrong card, Damaged or Missing chip, with the time it was set. Cost or catch: a new per-card field that syncs, under `saved-state-shape`. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html (chips "Wrong card", "Damaged", "Missing").
- **F2 Mark the whole envelope empty** (tag: problem-outcome; lost-mail-flag): If yes, an "Empty envelope" outcome stops the lost-mail warning, because the envelope did arrive. Cost or catch: a second way to silence the warning with no stamp, against the single cause in `stamped-package-hides-lost-flag`. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html ("Empty envelope").
- **F3 Photo the envelope before opening** (tag: photo-viewer): If yes, you can photograph the front (postmark, label, seal) before you open it, and the photo is tagged "before opening" with the time. Cost or catch: the tag and time are new fields on package photos. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html ("before opening").
- **F4 Photo what arrived after a problem, skippable** (tag: photo-viewer): If yes, a problem prompts "Photo what arrived" with Take photo or Skip, and a skip is marked "no photo". Cost or catch: a photo taken while a problem is open gets its tag automatically, so the tag depends on F1. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html ("Photo what arrived", "no photo").
- **F5 Undo an outcome and keep its photos** (tag: undo-log): If yes, undoing an outcome removes its mark and leaves any photo in place. Cost or catch: none beyond the log; the plan recommends keeping photos on undo. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html (Undo control, photos staying).
- **F6 Package badge with the problem count** (tag: problem-outcome): If yes, a package with a problem shows a badge such as "1 problem · Wrong card · 2 photos". Cost or catch: none beyond F1. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html (package done with a problem).
- **F7 Problem cards count as At risk** (tag: problem-outcome): If yes, a card marked with a problem shows in the At risk list of the recovery strip, ready for a claim. Cost or catch: depends on the recovery strip; the package still counts as arrived. Seen in: docs/design/design-churn/ideas/mockups/proof-at-the-door.html ("At risk"). Overlaps: idea-recovery-ledger#F2.
