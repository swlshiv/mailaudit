# The native client has no date filter, package sort or Packages hide-received

**What.** `PackagesView` has no hide-received, and `PackagesModel` sorts with the fixed key "newest". Neither native view has a date filter. The web has all of these on its ledger views. Tally has search, hide-received and the six sort keys. Packages has search: the Find pill, `PackagesModel.setQuery` and the card's "show all" line, which `PackagesQueryTests` pins for the query. The stamped filter is built (step 6): the cell and its list read the bundle's `stampedPackagesOf`. The gap closes when a lane builds the rest, and a test pins each one.

Departs from: web and PR 387 share one Find query — native Packages and Tally search separately until step 8. The `ViewOptions` query part and its tests stay on PR 238.

**Status:** open. No lane is briefed.

**Decision:** `native-parity-table`.

**Decision:** `date-filter-spans-ledger-views`.

**Decision:** `package-sort-swaps-with-view`.

**Decision:** `stamped-filter-on-the-pipeline`.

**Decision:** `a-refund-leaves-every-count`.
