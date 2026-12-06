# ideas2-box-mode: Should the owner check off one shipped box of cards, from many sellers, in one session?

**Set:** ideas2-box-mode | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas-r2/mockups/box-mode.html
**Already ruled or built:**
- `native-bulk-check-in`: the native Mark all received and Clear check-ins work on one card and on its Tally row. A box spans sellers, so F2 goes beyond them.
- `check-in-time-field` (built): each rising count sets the line's check-in time, so every box tick sets it.
- `recent-checks-can-be-undone` (built on web; native half open as debt `recent-log-unbuilt`): recent actions can be undone by tap. F7 is a whole-box undo on top of it.
- `saved-state-shape` (invariant): the saved state keeps a fixed shape, so F7 and F8 need a ruling for `boxId` and `boxes[]`.

**Question:** Should the owner be able to open one box of cards from many sellers and check its cards off in one session?

## Features
Each feature is one yes/no for the owner.
- **F1 Open a box from the Packages menu** (tag: box-check): If yes, the Packages overflow menu holds "Open a box". Nothing is written until a box is opened, and "Finish" at zero ticks writes nothing. Cost or catch: a new entry point in a menu that is otherwise dormant. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (step 2, empty box, no outstanding cards).
- **F2 Type a card name to tick it across sellers** (tag: box-check): If yes, the owner types part of a card name, and every seller's outstanding line for that card lists at once. A tap ticks it, and the row dims in place. Cost or catch: a batch write across sellers in one session. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (steps 3 to 5, match and tick).
- **F3 Choose the seller when one name has two open orders** (tag: box-check): If yes, when one card name has two open orders, the two sellers show inline, and the older order is preselected. A tap on the other seller switches. Cost or catch: two choices must fit inside the row without moving it. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (edge, one name with two sellers outstanding, two-sellers control).
- **F4 Count part of a line** (tag: box-check): If yes, a tap counts up to the ordered quantity on a line, so a line of four can be counted three at a time. The rest stays outstanding, and its lost-mail clock keeps running. Cost or catch: a line can stay partly open after the box closes. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (edge, quantity split).
- **F5 Set surplus aside in the box summary** (tag: box-check): If yes, cards that match no order, or are already checked in, go to a surplus list in the box summary. Nothing is attached to an order, and nothing goes to Orphaned. Cost or catch: surplus is shown only inside the box summary, so it is easy to lose. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (edge, matches no order; edge, already received).
- **F6 Check the box against its packing list** (tag: box-check): If yes, when the export carries a shipment column, the summary names what the box should have held and did not. Without a packing list, the summary says the expected count is unknown. Cost or catch: the export's column list in `orderwand-csv` has no shipment column, so this needs an export that carries one. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (step 6 with an expected list, unknown state).
- **F7 Undo the whole box** (tag: undo-log): If yes, the box close writes one log entry, and "Undo box" reverses every tick of the session. Cost or catch: needs `boxId` and `boxes[]` in the saved state. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (step 6, close box; step 7, undo box, slice 2).
- **F8 Box label on each package** (tag: box-check): If yes, each package that a box filled shows a small "via" tag with the box label. Cost or catch: needs the `boxId` field that F7 also needs. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (step 7, "via B-07" tag).
- **F9 Live counter for the box** (tag: box-check): If yes, a fixed three-cell counter shows ticked cards, sellers and cost above the results, so progress shows even when rows dim. Cost or catch: one row of height above the results. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (design choices, live counter).
- **F10 Packages beside the box on an open phone** (tag: duo-layout): If yes, on an unfolded phone the Packages list sits on the left and fills in live as ticks land on the right. Cost or catch: a separate layout, not the folded layout made wider. Seen in: docs/design/design-churn/ideas-r2/mockups/box-mode.html (unfolded pose).
