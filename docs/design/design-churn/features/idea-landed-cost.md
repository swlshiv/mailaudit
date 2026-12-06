# idea-landed-cost: Should each card carry its share of shipping, tax and fees, so Tally shows one true cost per product?

**Set:** idea-landed-cost | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/landed-cost.html, docs/design/design-churn/ideas/plans/money.md (its "Phase 2: picked directions, fleshed out" section, landed-cost part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `cost-basis-excludes-ship-and-tax` (the Tally cost basis, ruled and built): the basis is price times quantity, and shipping and tax are not allocated to cards. Every feature here reverses that. The record holds only while no code reads the CSV shipping or tax columns.
- `orderwand-csv` (the CSV schema): the file has separate Shipping Amount, Tax Amount and Fee Amount columns, so fees and tax are not one figure. It has a Refund Amount column too. This answers the plan's open question about fees.
- `a-refund-leaves-every-count` (ruled, built): a refunded package leaves every count and total. The "$0 net, keep the figures" option would keep a refunded copy in a total.
- `outstanding-value-per-level` (ruled, built): the basis is what was paid, and the red figure is what is still outstanding. A landed basis changes what "paid" means.
- `tally-row-lists-its-copies` (ruled, built): an expanded Tally row already lists each copy with its seller, date and order id. The breakdown sheet extends that list.

**Question:** Should Tally and Packages show each card's landed cost, meaning its share of shipping, tax and fees, instead of its sticker price?

## Features
Each feature is one yes/no for the owner.
- **F1 Show sticker and landed cost on each card row** (tag: money-view): If yes, each card row in Packages reads "sticker / landed", and each order header shows the full split. Cost or catch: changes the paid figure that `cost-basis-excludes-ship-and-tax` rules. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (Packages: one order, "$0.25 / $0.71").
- **F2 Tally totals lead with landed cost** (tag: money-view; alternative to F3): If yes, each Tally product total reads its landed cost, with the sticker total in small type under it. Cost or catch: reverses the ruled basis in `cost-basis-excludes-ship-and-tax`. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (Tally: "landed $3.96 (sticker $1.00)"; control "Tally leads with: Landed").
- **F3 Tally totals lead with sticker price** (tag: money-view; alternative to F2): If yes, Tally keeps the sticker total first, and the landed cost sits under it. Cost or catch: the ruled basis stays as it is. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (control "Tally leads with: Sticker").
- **F4 Tap a total to see each seller's share** (tag: money-view): If yes, a breakdown sheet lists each seller's card, shipping, tax and fee share, and its footer adds up to the order totals. Cost or catch: needs the order's shipping, tax and fee totals per seller. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (breakdown sheet, one row per seller).
- **F5 Split shipping, tax and fees by price share** (tag: money-view; alternative to F6): If yes, each part splits across an order's cards by price, and leftover cents go to the most expensive line. Cost or catch: one owner setting. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (control "By price share"; the "+1¢ rounding" row).
- **F6 Split shipping, tax and fees equally** (tag: money-view; alternative to F5): If yes, each part splits equally across an order's cards. Cost or catch: a cheap card and a dear card carry the same postage share. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (control "Equal split").
- **F7 Show a refunded copy at $0 net, keeping its figures** (tag: refund; alternative to F8): If yes, a copy with a Refunded stamp counts $0 net, and its original figures stay in the breakdown. Cost or catch: a refunded package leaves every count today (`a-refund-leaves-every-count`), so this keeps it in one total. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (refunded state; control "$0 net, keep figures"). Overlaps: idea-recovery-ledger#F6.
- **F8 Remove a refunded copy from the total** (tag: refund; alternative to F7): If yes, a Refunded copy leaves the total, as it does today. Cost or catch: none; this matches the ruled rule. Seen in: docs/design/design-churn/ideas/mockups/landed-cost.html (control "Remove the copy").
