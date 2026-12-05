# The native client has no date filter, package sort or Packages hide-received

**What.** Lane N6 built search, hide-received and the six sort keys on the Tally view. Packages has search: the Find pill, `PackagesModel.setQuery` and the card's "show all" line, which `PackagesQueryTests` pins for the query. `PackagesView` has no hide-received, and `PackagesModel` sorts with the fixed key "newest". Neither native view has a date filter. The web has all of these on its ledger views. The web also starts Showing on unreceived and resets it after a minute away. Native Tally starts with received rows shown and does not reset. Neither native view saves its sort. The stamped filter is built (step 6): the cell and its list read the bundle's `stampedPackagesOf`. The gap closes when a lane builds the rest, and a test pins each one.

Departs from: web and PR 387 share one Find query — native Packages and Tally search separately until step 8. The view-options query part (the planned ViewOptions type, draft PR 238, not on main) and its tests stay on PR 238.

**Status:** open. As of 2026-11-29, one part is in flight: a lane ports the Showing slice of draft PR 238: one Showing state for Packages and Tally with its control on the Ledger tab, a start on unreceived, the reset after 60 s away and the just-checked rows. The sort and the date filter have no lane, and PR 238 holds an unmerged version of both.

**Decision:** `native-parity-table`.

**Decision:** `date-filter-spans-ledger-views`.

**Decision:** `package-sort-swaps-with-view`.

**Decision:** `stamped-filter-on-the-pipeline`.

**Decision:** `a-refund-leaves-every-count`.
