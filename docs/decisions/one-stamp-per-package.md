# One stamp per package, latest wins

Each package holds at most one order stamp. Stamps are set by hand from a fixed list of kinds: `Claim Filed · Refunded · Seller Contacted · Reshipped · Partial Refund · Other`.

**Holds while:** `STAMP_KINDS` in `src/view-rules.mjs` lists the six kinds (V35.1), `nextStamp` there builds every stamp record (V36). The web's `setStamp` and the native `StampWriter` both call it, and `stamps` is keyed by the package key from `gkOf` in `src/view-rules.mjs`. V4.4 in `test/view-rules.test.mjs` pins the split by seller that this key relies on.

With no chip picked, the stamp is Other (owner, chat 23:27 CST Dec 3). Save is enabled once a chip is picked or the note has non-blank text, and it stays disabled with neither. A picked chip always wins. The record is the one an Other pick stores (`kind: "other"`). `stampKindFor` in `src/view-rules.mjs` is the one home of this rule; the web editor and the native `StampSection` editor both call it.

A stamp is dated the day it was set. The date is the local calendar day, not UTC. This is the same trap the month picker documents. A stamp can also carry an optional free line.

Picking another kind replaces the old stamp, and it re-dates the stamp. Editing only the note keeps the existing date. The stamp renders as a band under the package header.

**Pinned by:** group 37. It checks the two entrances. It also checks the rule that a new kind replaces the old one rather than stacking.

## See also

- `stamp-removal-writes-a-tombstone` — how a stamp is undone.
- `a-refund-leaves-every-count` — an effect two of the stamp kinds cause.
- `stamped-package-hides-lost-flag` — another effect of setting a stamp.
