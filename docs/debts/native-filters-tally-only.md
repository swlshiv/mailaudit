# The native client has no date filter or package sort

**What.** `PackagesModel` sorts with the fixed key "newest". Neither native view has a date filter. The web has both on its ledger views. Showing is built: one choice for Packages and Tally on the Ledger tab, which `PackagesShowingTests`, `PackagesShowingAPITests` and `TallyModelTests` pin. Tally has search and the six sort keys. Packages has search: the Find pill, `PackagesModel.setQuery` and the card's "show all" line, which `PackagesQueryTests` pins for the query. Neither native view saves its sort. The stamped filter is built (step 6): the cell and its list read the bundle's `stampedPackagesOf`. The gap closes when a lane builds the rest, and a test pins each one.

Departs from: web and PR 387 share one Find query — native Packages and Tally search separately until step 8. The view-options query part (the planned ViewOptions type, draft PR 238, not on main) and its tests stay on PR 238.

**Status:** open. As of 2026-11-29, the sort and the date filter have no lane, and draft PR 238 holds an unmerged version of both.

**Decision:** `native-parity-table`.

**Decision:** `date-filter-spans-ledger-views`.

**Decision:** `package-sort-swaps-with-view`.

**Decision:** `stamped-filter-on-the-pipeline`.

**Decision:** `a-refund-leaves-every-count`.
