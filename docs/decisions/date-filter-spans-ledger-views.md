# The date filter applies to both ledger views

The date filter applies to the Tally view and the Packages view. Orphaned hides it, because it applies to nothing there.

**Holds while:** `RANGES` in `src/app.jsx` lists the date options.

The options are All time, 30 days, 45 days, 60 days and 90 days. "Last…" takes a free day count. "By month" sets a custom range from the months in the ledger. The native from–to pair sits behind an "Exact dates" disclosure. Search and Showing also apply to both ledger views.

On the web, the range is the Orders from grid of the Filters popover (`ledger-tab-holds-options`). The grid is open whenever the popover is. The chosen option is the one that shows the active range. The "Last…" day box and the month picker open under the grid. Native has the same grid, and both save the range in the ledger.

## See also

- `ruled-head-range-picked` — how the custom range is chosen.
- `head-panels-carry-paper-fill` — the fill under the range grid.
- `ruled-head-masthead-vocabulary` — the wording of the Orders from heading.
- `search-filters-inside-package` — the search the date filter shares.
