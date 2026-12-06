# Filter, informed 2: where the Canceled entry sits on the Ledger tab

Designer kind: informed. Mockup: `docs/design/filter-informed-2.html`. Shots: `docs/design/shots/filter/`.

Owner's ask, chat, Dec 3 at 23:29 and 23:32 CST: the canceled orders leave the Packages band and open as their own page from the Ledger tab. The View group (Showing, Sorted by, Orders from) leaves the Ledger tab. Another designer draws the filter button that takes the View group.

Deep links: `#w=375|760`, `#s=full|zero`, `#t=light`, `#o=records|datafirst|topcard` to show one option. Each option's focus element is the Canceled entry: `focus-records`, `focus-datafirst`, `focus-topcard`.

Held fixed across the three options: the masthead and tally, the "Ledger" heading, the Data card and its four rows (Sync, History, Re-import CSV, Backup), the Reset card, the bar, the sample data (35 canceled lines in 10 orders), the Canceled page and the Packages screen. One set of template functions draws them all, so the bytes are the same in each option.

## 1. Where the entry sits (the variable)

- **Own group above Data.** A new group, Records, holds one row: `Canceled 35 ›`.
  - Gain: The entry is the first thing under the heading. Its group label keeps a record you read apart from actions that change the ledger.
  - Loss: A group of one row. It also adds one new label.
- **First row of Data.** The row leads the Data card, above Sync.
  - Gain: It adds no group and no new label. It has the shortest page.
  - Loss: A list you read sits among actions that change or move the ledger. Sync loses first place, and test 63.4 pins that order.
- **Card under the heading.** The entry is a card of its own, with the count set at 44px and a sub line, "Kept for cross-checking refunds".
  - Gain: It is the easiest to find, and the count reads at a glance.
  - Loss: It is the loudest figure on the tab, for orders that count nowhere. A large "0" draws the eye to nothing. It needs a new component (`.mdl-big`). At 375px it is 36px taller, so Reset starts under the bar.
- Pick: own group above Data. The ranking is at the end.

## 2. The group label "Records"

- What: The brief's word for the new group.
- Gain: It says the row holds kept orders, not an action.
- Loss: "Records" is also the repo's word for the files under `docs/`. To the owner it is a new UI term (`ux-one-plain-name`). Two other words were weighed. "Kept" is the plainer one. "Archive" suggests a step the owner took.
- Pick: draw "Records" as the brief names it, and let the owner rename it. This is not blocking.

## 3. The row goes to a page, so it needs a chevron without `aria-expanded`

- What: `LedgerRow` in `src/app.jsx` shows `›` only on a disclosure (`.mdl-lrow:not([aria-expanded])::after { content: none }`). This row opens a page.
- Gain: The mockup adds a modifier, `.mdl-go`, that keeps the chevron with no rotation. This follows `ux-variant-extends-home`: one row component and one prop.
- Loss: Nothing visible changes. The builder adds one prop.
- Departs from: `LedgerRow`, where the chevron means a disclosure only.
- Pick: the modifier.

## 4. The count is lines, and the page shows orders

- What: Today's `canceledCount = items.length - activeItems.length` counts lines. The page shows one card for each order (`canceledPackagesOf`). Here, 35 lines sit in 10 orders.
- Gain: The entry keeps today's figure. The page caption says "35 lines in 10 orders, for cross-checking refunds", so the 10 cards do not look like a wrong count.
- Loss: The caption grows by a few words.
- Pick: keep lines as the count, and put both figures in the caption.

## 5. The entry is always present, with a 0 state

- What: The row shows on every ledger that holds items, and it reads `0` when nothing is canceled (`#s=zero`). The page then says: "No canceled orders. An order shows here when its import marks it canceled."
- Gain: Nothing moves under a thumb when an import adds or removes a canceled order (`no-layout-shift-under-pointer`). The empty page has one sentence, and its one control, `‹ Ledger`, leads back (`ux-unknown-is-not-empty`, `ux-no-dead-end`).
- Loss: At 0 the row leads to an empty page (`ux-control-earns-place`). On a ledger with no items, the row may hide with the other item-gated controls, as the View group did. This mockup does not draw an empty ledger.
- Departs from: `src/app.jsx` line 6246, where the band shows only while `canceledCount > 0`.
- Owner grant: yes. It changes `canceled-orders-leave-the-list` ("only while a canceled order ... needs it").
- Pick: always present.

## 6. The Canceled page frame

- What: A top bar 52px high with `‹ Ledger` at its left and the title "Canceled" with its count. The masthead does not show, and the Find pill does not show. The bar stays, with Ledger lit.
- Gain: It reads as a page pushed from the Ledger tab. The pill is absent on Ledger today (`phone-nav-is-bottom-bar`, Find). The top bar sticks, so the way back stays in reach while the list scrolls.
- Loss: A pushed page with a back control is new to the web app. Today every screen is one tab.
- Pick: as drawn. Search on this page would need the pill. It is not drawn.

## 7. The page caption

- What: Today's section heading is "Canceled orders — for cross-checking refunds". On the page, the title already says Canceled, so the caption drops that word (`ux-label-once`) and carries item 4's figures.
- The cards are today's, byte for byte in style: dashed `inkSoft` border, opacity .85, seller, date · order id, the red CANCELED mark, and lines with qty, name and price.
- Pick: as drawn.

## 8. Packages without the band

- What: The ruled band and its `35 canceled ▸` cell go away. The first package card sits under the tally. The 46px gap above it is `.mdl-sticky`, the running head, which is unpinned there. It is not a margin, so it stays.
- Gain: The list starts about 98px higher (the band's 79px and its 16px margin). Nothing above the list changes size.
- Loss: The canceled orders are one tab away from Packages instead of on it.
- Owner grant: yes. It changes the Holds-while line of `canceled-orders-leave-the-list`, and the sentence in `phone-nav-is-bottom-bar` that says "The canceled-orders reference and the stamped filter keep their own ruled row". Tally loses the band too, because both list views share it (`listView`).

## 9. The stamped filter loses its home

- What: The same band holds `N stamped ○`, the Packages-only stamped filter (`src/app.jsx` line 6280).
- Departs from: That filter's place in the band. This is not blocking. The filter button designer should take it, beside Showing.
- Drawn: no stamped package, so nothing is missing from the picture.

## 10. The sync advisory stays

- What: The manila sync advisory (`syncBroken`) sits in the same `section` as the band. It is not part of the band, and it keeps its place under the tally when sync is broken.
- Drawn: sync healthy, so it does not show.

## 11. The View group leaves the Ledger tab

- What: Showing, Sorted by and Orders from go, as the owner asked.
- Owner grant: yes, as a record change. `ledger-tab-holds-options` lists the View group, and tests 63.4 to 63.7 pin the tab's options and their order. The owner's chat words are the ruling. The record and the tests need a rewrite before the build merges.

## 12. Sizes

- 375 and 760px are from the brief. `layout.py devices` prints `unknown` for this repo. `npm run check:screens` uses 402, 440 and 466px (`FORMS` in `test/screens.mjs`). Height is 812. Light is the only theme.

## Ranking

1. **Own group above Data.** It keeps a record apart from actions, and it uses the row the tab already has. It puts the entry first under the heading, and at 0 it stays quiet. Its one cost is a group of one row, with a label to settle (item 2).
2. **Card under the heading.** It is the easiest to find, and good for a refund audit. But it gives the loudest figure on the tab to orders that count nowhere, it shouts a 0, and it needs a new component. Pick it only if the owner opens this page often.
3. **First row of Data.** It is the cheapest build. But it files a list you read among actions that change the ledger. It also breaks the Data order that 63.4 pins, for no gain over the first option.
