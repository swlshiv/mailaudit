# The stamped filter sits on the normal pipeline

The stamped filter narrows the Packages view to stamped packages. The filter sits on top of the normal pipeline.

**Holds while:** `stampedPackages` in `src/app.jsx` calls `stampedPackagesOf` in `src/view-rules.mjs` (V12.21), and it reads `rangedActive`, which holds the in-range items before the refund exclusion.

**Pinned by:** native/ManifestKit/Tests/ManifestKitTests/StampRulesTests.swift:261 (the stamped list holds a refunded package) and PackagesShowingTests.swift:106 (it obeys Showing).

The date range, Showing and Find all still apply. So a stamped package that is fully received stays hidden under Unreceived. The count can read higher than the list. `N lines` can do the same.

On the web, the filter is the Stamped row of the Filters popover (owner, page item 153 b). The row reads `○ N`, or `● N` while on, with `aria-pressed`. A filter is a state, not a disclosure. The row is absent at 0 stamped, and it is absent on Tally (page item 155 a). While the filter is on, the Filters button counts it and shows its dot (page item 154 a).

Refunded packages come back while this filter is on. `stampedPackages` reads `rangedActive`, which holds the in-range items before the refund exclusion. Each one shows a manila `N left · refunded` pill, in place of the red figure.

Both clients keep the Stamped row in the Filters popover. The popover lies over the list, so the first stamp pushes nothing (`no-layout-shift-under-pointer`). The filter turns itself off when the count reaches 0, on both. It is not saved: each launch starts it off.

This is the only place a refund can be found and un-stamped. `packageOrder` ranks whichever source is live. Otherwise a refunded package would sort last under every order.

The filter works in the Packages view only. Tally has no package to filter.

## See also

- `a-refund-leaves-every-count` — the exclusion this filter reads past.
- `one-stamp-per-package` — the stamp that sends a package here.
- `package-sort-swaps-with-view` — the sort that ranks these packages.
- `ruled-head-showing-unreceived` — the Showing control the Stamped row copies.
