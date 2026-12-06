# idea-shipping-drag: Should a Spending screen rank your orders by how much postage cost against the cards?

**Set:** idea-shipping-drag | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/shipping-drag.html, docs/design/design-churn/ideas/plans/money.md (its "Phase 2: picked directions, fleshed out" section, shipping-drag part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `cost-basis-excludes-ship-and-tax` (ruled, built): the basis holds only while no code reads the CSV shipping or tax columns. This set reads shipping for a new view, so that holds-while condition breaks. The basis itself does not change.
- `orderwand-csv` (the CSV schema): the file has a Shipping Amount column per order, and the card subtotal comes from the price columns.
- `phone-nav-is-bottom-bar` (ruled, built): the bottom bar already has four tabs, Ledger, Orphaned, Tally and Packages. A Spending tab would be a fifth. The menu entry sits beside the built gear icon.
- `three-views-share-one-switch` (ruled, built): the working views share one check-in state. A Spending screen would not join that state.

**Question:** Should a Spending screen rank your orders by how much postage cost against the cards, to show which buying habit costs you postage?

## Features
Each feature is one yes/no for the owner.
- **F1 Spending screen from the menu** (tag: money-view; alternative to F2): If yes, a Spending screen opens from the menu, beside the checklist. Cost or catch: a new screen on both apps. It reads order data and changes no check-in. Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html (menu entry state; control "A screen from the menu").
- **F2 Spending as its own tab** (tag: money-view; alternative to F1): If yes, Spending joins the bottom bar. Cost or catch: the mockup calls it a fourth tab, but the bar already has four, so this makes a fifth (`phone-nav-is-bottom-bar`). Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html (control "A fourth tab").
- **F3 Summary line and orders ranked by postage ratio** (tag: shipping-drag): If yes, a top line gives this year's count of orders that paid more postage than cards, with the postage total. Below it, orders are ranked by postage ratio. Cost or catch: the ratio is shipping against the card subtotal, and an order counts as drag above 100%. Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html ("paid more to ship"; summary and ranked list state).
- **F4 Group orders by seller** (tag: seller-history): If yes, a switch regroups the list by seller, with each seller's order count and average ratio. Cost or catch: none beyond F3. Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html (grouped by seller: "Seller K · 9 orders").
- **F5 Free-shipping hints from your own orders** (tag: shipping-drag): If yes, a seller row can show a fact from your past orders, such as "Your 3 orders over $5 from Seller K shipped free." Cost or catch: a guess from your own history only, and it can nudge spending. The plan leaves it off by default. Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html (hint line; hint control On or Off).
- **F6 Count orders not yet arrived** (tag: shipping-drag): If yes, orders still on the way count in the totals, since postage is spent at checkout. If no, only arrived orders count. Cost or catch: totals move before anything arrives. Seen in: docs/design/design-churn/ideas/mockups/shipping-drag.html (control "Count orders not yet arrived?").
