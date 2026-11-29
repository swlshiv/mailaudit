# The native client has no date filter, package sort or Packages search

**What.** Lane N6 built search, hide-received and the six sort keys on the Tally view only. `PackagesView` has no search and no hide-received, and `PackagesModel` sorts with the fixed key "newest". Neither native view has a date filter. The web has all of these on its ledger views. The web also starts Showing on unreceived and resets it after a minute away. Native Tally starts with received rows shown and does not reset. Neither native view saves its sort. The stamped filter is built (step 6): the cell and its list read the bundle's `stampedPackagesOf`. The gap closes when a lane builds them, and a test pins each one.

**Status:** open. As of 2026-11-29, draft PR 421 builds the Packages search, and a second lane holds hide-received. Draft PR 238 holds an unmerged sort and date filter.

**Decision:** `native-parity-table`.

**Decision:** `date-filter-spans-ledger-views`.

**Decision:** `package-sort-swaps-with-view`.

**Decision:** `stamped-filter-on-the-pipeline`.

**Decision:** `a-refund-leaves-every-count`.
