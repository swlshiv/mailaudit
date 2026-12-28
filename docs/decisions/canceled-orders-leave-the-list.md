# Canceled orders leave the list, not the record

A canceled order leaves the list. It also leaves every count. The app keeps it on record for audit.

**Holds while:** `src/app.jsx` renders a Canceled card on the Ledger tab while the ledger holds items, and a `section` labelled "Canceled orders" while `canceledOpen` is set.

**Pinned by:** native/ManifestKit/Tests/ManifestKitTests/CanceledCountTests.swift (leaves the list, kept on record) and MastheadLiveItemsTests.swift (leaves every figure).

On the web, canceled orders open as a page of the Ledger tab. Tally and Packages show nothing about them (owner, chat, 2026-12-03 23:29 and 23:32 CST).

- The entry is a card of its own under the Ledger heading, above Data (page item 156 c): "Canceled", the sub line "Kept for cross-checking refunds", the count of canceled lines at 44px, and a chevron.
- The card always shows on a ledger with items, at 0 too. On page item 157 the owner chose none of the options, with the note to take whichever is less work to build. The pick: one card with no condition, so nothing shifts on an import and the page needs no return of its own when the count reaches 0. The cost is one empty sentence. The card is hidden on an empty ledger.
- The page has a sticky top bar, with `‹ Ledger` and the title "Canceled" with its count. It has no masthead and no Find pill. The bar stays, with Ledger current.
- The caption reads `L lines in O orders, for cross-checking refunds`. Under it, each order is a dashed card.
- At 0 the page says: "No canceled orders. An order shows here when its import marks it canceled."
- `‹ Ledger` and the Ledger tab both return to the Ledger tab. The page is not saved.

Tracked and untracked orders show a dot in the header meta. ● means tracked. ○ means untracked. The dot sits beside a word.

Refunded and partial-refund packages leave the same way. See `a-refund-leaves-every-count`.

**Mockups:** `docs/design/filter-informed-2.html` drew the places for the Canceled entry on the Ledger tab. `docs/design/native-filter-popover.html` drew the native Canceled page.

## See also

- `a-refund-leaves-every-count` — the refund exclusion that works the same way.
- `candidates-skip-date-filter` — canceled orders are never a candidate.
- `cost-basis-excludes-ship-and-tax` — the counts a canceled order leaves out.
