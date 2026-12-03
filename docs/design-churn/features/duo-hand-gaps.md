# duo-hand-gaps: Which unbuilt parts of the Card in Hand screen should the iPhone Duo get?

**Set:** duo-hand-gaps | **Change size:** medium | **Where:** native
**Mockups:** docs/design/duo-hand-gaps.html, docs/design/duo-hand-gaps-notes.md
**Already ruled or built:**
- duo-card-in-hand: Card in Hand is built on the two-page Duo. A control at the top of Packages opens it (item 35 a).
- duo-card-in-hand: The End of mail day view is built. An empty search opens it (item 79 a).
- duo-card-in-hand: The Post bar holds the Post button alone, full width (item 103 b). Feature F4 would change that.
- duo-card-in-hand: The card line says "held", in every place the word shows (items 97 b, 113 a). The manila tint is F5.
- duo-card-in-hand: A card with no sender waits in Suspense until its cards name the account it fits. The ranking of accounts is F10.
- orphaned-mail-never-decides: Orphaned mail never decides anything. On a tie the owner presses; nothing is chosen for them (F6).

**Question:** Which of the unbuilt Card in Hand parts should the iPhone Duo build?

## Features
Each feature is one yes/no for the owner.
- **F1 Accent bar on the card you typed** (tag: card-in-hand) (ruled, unbuilt: duo-hand-mockup-gaps): If yes, the line of the card you typed gets a bar at its left edge, and the bar stays on the line after it is done. Cost or catch: the green fill was the other option and is not chosen; the bar sits in the line's existing pad, so no text moves. Seen in: docs/design/duo-hand-gaps.html (state line-now).
- **F2 Cards checked in so far under "This envelope"** (tag: card-in-hand): If yes, the envelope row lists the cards you checked in since the last New envelope, with their copies. It reads "Nothing checked in yet" when the list is empty. Cost or catch: needs a new list of checked-in cards in the Duo's screen model, cleared by New envelope. Seen in: docs/design/duo-hand-gaps.html (state this-envelope).
- **F3 "Still owed here" on the order line** (tag: money-view) (ruled, unbuilt: duo-hand-mockup-gaps): If yes, each order line shows what is still owed on it, as "N left · $Y", and reads "complete" when nothing is owed. Cost or catch: the text comes from the package pill the app already builds, so no second formatter. Seen in: docs/design/duo-hand-gaps.html (state still-owed).
- **F4 Keep held beside Post** (tag: card-in-hand): If yes, the Post bar gets a second button, Keep held. It parks the typed card on the Suspense line and shows a receipt, and nothing is checked in. Cost or catch: the bar is ruled to hold the Post button alone (item 103 b), so this departs from that ruling. Seen in: docs/design/duo-hand-gaps.html (state keep-held).
- **F5 Held cards marked on their lines** (tag: card-in-hand): If yes, a card on the Suspense line gets a manila tint, and its detail line says "on the Suspense line". Cost or catch: the word "held" is ruled, but the tint and this phrase are not. Seen in: docs/design/duo-hand-gaps.html (state held-lines).
- **F6 One Post button per envelope at a tie** (tag: card-in-hand): If yes, when two envelopes could take the typed card, each one lists its open cards and has its own Post button. You press the one you mean. Cost or catch: the app must build a posting plan for each envelope, and it chooses none for you. Seen in: docs/design/duo-hand-gaps.html (state tie-post).
- **F7 "Still missing" line under "Across all orders"** (tag: masthead-glance): If yes, the End of mail day view ends with the masthead's "still missing" line in red, under its own "Across all orders" label. Cost or catch: the masthead already computes this line, so only its place on this view is new. Seen in: docs/design/duo-hand-gaps.html (state end-of-day).
- **F8 No-match frame with "Hold in Suspense"** (tag: card-in-hand): If yes, when a typed name matches no card, the screen shows your typed answer and a Hold in Suspense button. The button keeps the name on the Suspense line. Cost or catch: needs several names on the Suspense line (F9). Seen in: docs/design/duo-hand-gaps.html (state end-of-day). Overlaps: duo-hand-gaps#F9.
- **F9 Suspense holds several names at once** (tag: card-in-hand) (ruled, unbuilt: duo-hand-mockup-gaps): If yes, the Suspense line keeps a list of names with their copies, and New envelope clears the list. Cost or catch: the app holds one name today, so this widens the held rule the model enforces. Seen in: docs/design/duo-hand-gaps.html (states suspense-rank, end-of-day), docs/design/duo-hand-gaps-notes.md (owner grant item 1). Overlaps: duo-hand-gaps#F8, duo-hand-gaps#F10.
- **F10 Suspense ranks the accounts it fits** (tag: card-in-hand): If yes, the Suspense page ranks accounts by their named copies, with the same rule Orphaned uses. The top account gets a filled Post button, and a tie falls back to the per-envelope buttons of F6. Cost or catch: needs F9, and reuses the Orphaned ranker, so no second ranker. Seen in: docs/design/duo-hand-gaps.html (state suspense-rank). Overlaps: duo-hand-gaps#F6, duo-hand-gaps#F9.
