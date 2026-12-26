# item-47-head-cells: Should the native Ledger tab get the View group that the web already has?

**Set:** item-47-head-cells | **Change size:** small | **Where:** native
**Mockups:** PR 241 (Mockups for waiting-page item 47, the head cells draft), docs/design/item-47-head-cells/a.html, docs/design/item-47-head-cells/b.html, docs/design/item-47-head-cells/notes.md
**Already ruled or built:**
- ruled-head-masthead-vocabulary: The head cells live in the Ledger tab's View group, not in a row under the masthead (item 47 a, 2026-11-08 15:23 CST). The row under the masthead (the mockup's b) is not chosen. Built on the web; not built on native.
- ledger-tab-holds-options: The Ledger tab holds the options, and the working screens hold none (owner, 2026-10-11). Built on the web.
- ruled-head-showing-unreceived: The Showing row is the first row of the View group. One tap toggles it.

**Question:** Should the native Ledger tab get the View group (Showing, Sorted by, Orders from), which the web already has?

## Features
Each feature is one yes/no for the owner.
- **F1 View group on the native Ledger tab** (tag: list-controls) (ruled, unbuilt: native-ledger-tab-unbuilt): If yes, the Ledger tab gets the View group with Showing, Sorted by and Orders from, as on the web. Sort and Hide received move off the Tally screen into it, and Orders from appears on native. Cost or catch: a change of sort or range takes a trip to the Ledger tab. Seen in: PR 241, docs/design/item-47-head-cells/a.html (states folded, unfolded), docs/design/item-47-head-cells/notes.md (choice 1).
