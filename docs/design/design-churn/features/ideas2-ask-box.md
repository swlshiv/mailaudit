# ideas2-ask-box: Should the owner ask the ledger about orders in plain words and get a sourced answer?

**Set:** ideas2-ask-box | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas-r2/mockups/ask-box.html
**Already ruled or built:**
- `orphaned-mail-never-decides` (invariant): orphaned mail is never matched to an order, so an answer can only link to Orphaned.
- `csv-import-stays-web`: CSV import stays on the web app. F11 would bring import to the phone, so it needs a ruling.
- `no-layout-shift-under-pointer` (invariant): nothing above the pointer may move. F9 breaks it.
- `lost-mail-flags-use-order-date`: the app flags lost mail at 14 and 30 days from the order date. The mockup draws a 21-day line, so its "what's late" answers do not follow the built rule.

**Question:** Should the owner be able to ask the ledger about orders in plain words, and get an answer that shows its source?

## Features
Each feature is one yes/no for the owner.
- **F1 Ask box in the Packages header** (tag: ask-ledger): If yes, an Ask control sits in the Packages header and opens the box. The box reads the ledger and never changes it, and questions are not kept. Cost or catch: one more header control. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (Packages header, "Ask"). Overlaps: find-package#F1.
- **F2 Shows how it read the question** (tag: ask-ledger): If yes, the box shows the reading it chose as chips, and the owner taps a chip to pick another value from the ledger. Cost or catch: each chip needs a list of ledger values behind it. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html ("Read as" chips, value list).
- **F3 Answer with a receipt** (tag: ask-ledger): If yes, each answer shows a headline, the matching rows and a receipt, and every number opens its row. Over 8 rows, the answer shows the first 8 and a button that shows all in Packages. Cost or catch: a longer answer sheet. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (answer with receipt, over 8 rows).
- **F4 Named refusals and ambiguity** (tag: ask-ledger): If yes, when the records cannot settle a question, the box says why by name. Examples: "missing" means "not marked received"; a name with no match gets suggestions from ledger names; two orders that fit are both listed for the owner to pick; a date after the newest import is refused. Cost or catch: each refusal needs its own text kept right. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (refusal state, "Two orders fit", "No such name").
- **F5 Tap an answer row to open it** (tag: search): If yes, tapping an answer row closes the sheet and scrolls Packages to that row, with the row highlighted. Cost or catch: the answer is gone once the sheet closes. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (answer row, Packages jump).
- **F6 Seller questions link to the seller record card** (tag: seller-history): If yes, a question that asks which seller loses the most mail gets a link to the seller record card, and the box does not rank sellers itself. Cost or catch: needs the seller record card, which this mockup does not build. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (seller question, link to card).
- **F7 Asks for a range on a vague time** (tag: date-range): If yes, a vague time such as "last tuesday" or "in the fall" gets a date chip to pick a range, not a guessed one. Cost or catch: a second control on those questions. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (date chip, vague time).
- **F8 Sheet over the view** (tag: panels-overlay): If yes, the box opens as a sheet over the current view, so the answer keeps its place. Its input sits at the bottom of the phone sheet, above the keyboard. Cost or catch: on the fold the box takes the right screen while Packages stays on the left. Alternative to F9. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (sheet placement, recommended).
- **F9 Bar above Packages** (tag: panels-overlay): If yes, the box sits as a bar above Packages. Cost or catch: the bar pushes the list down, which breaks `no-layout-shift-under-pointer`. Alternative to F8. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (bar placement).
- **F10 Optional model step, with Send** (tag: ask-ledger): If yes, a later slice may use a model to read the question. Before any call, the exact text that would be sent shows with a Send button, and the sheet states that rows, prices and check-ins are never sent. Cost or catch: the mockup marks it "not recommended yet", and it sends question text off the device. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (model step, sent and never-sent panels).
- **F11 Import from the box when the ledger is empty** (tag: import-flow): If yes, with no data the box offers one control to import an order CSV, and the import opens over the same view. Cost or catch: on the phone this brings CSV import to the native app, which `csv-import-stays-web` keeps on the web. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html (no import yet, "Import an order CSV to ask").

## Also drawn
- **Six question types when unsure** (tag: ask-ledger): If yes, a question the box cannot read lists the six kinds it can answer as tap targets, and names the word that stopped it. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html.
- **Orphan questions link to Orphaned** (tag: orphaned-link): If yes, a question about an envelope with no known sender links to Orphaned and matches nothing. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html.
- **Retry when the ledger cannot be read** (tag: ask-ledger): If yes, when the ledger cannot be read, the sheet says so, offers Retry, and shows no cached answer. Seen in: docs/design/design-churn/ideas-r2/mockups/ask-box.html.
