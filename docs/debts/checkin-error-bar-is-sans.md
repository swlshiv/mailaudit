# The native Packages error bar is set in sans on material

**What.** The native Packages check-in error bar (`checkin-error`) uses the system footnote font on `.regularMaterial`, centred. The Tally bar is in Cochin on a token fill. The sans bar clashes with `typography-cochin-and-mono` (no sans-serif), `design-parchment-ledger` (every colour is a token) and `head-panels-carry-paper-fill` (overlay panels take the paper fill). Card in Hand's own error banner already uses Cochin on paper. The owner sees it on every failed check-in on that tab. The gap closes when the bar uses the Card in Hand style, and the shots pass a design review.

**Status:** open.

**Decision:** `typography-cochin-and-mono`.
