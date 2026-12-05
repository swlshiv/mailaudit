# The ruled head continues the masthead

Kind: build

Plan: docs/decisions/native-build-lanes.md#still-open (native)

The control region uses the masthead's own vocabulary. It has hairline rules and uppercase mono micro-labels over Cochin values. It has no boxes and no fills. The only fill is the accent that means "active" everywhere else in the app.

**Holds while:** `src/app.jsx` renders Showing, Sorted by and Orders from as `LedgerRow` rows in the Filters popover, labels "Orders from" and shows a count of lines outside the range.

On the web, the three controls are rows of the Filters popover on Tally and Packages (`ledger-tab-holds-options`, page item 158 a). The native app has no home for all three yet. Owner item 59 a, 2026-11-08, queued its build for the restyle lane, after step 10.

The rows report the state and say what changes it:

- **Showing** flips between `● Unreceived` and `○ Everything` on one tap.
- **Sorted by** heads a grid of options that is always open. The app has no `<select>`.
- **Orders from** heads the range grid. It also holds the only figure line of the three, `N lines · M outside`. The other two carry no figure. They would restate the masthead's own tallies.

## See also

- `ledger-tab-holds-options` — the record that holds the Filters popover.
- `native-filter-popover-unbuilt` — the debt for the native popover that is not built.
- `native-ledger-tab-unbuilt` — the debt for the native View group that is not built.
- `head-panels-carry-paper-fill` — the same vocabulary applied to disclosure panels.
- `ruled-head-one-advisory-entrance` — the one line that carries sync vocabulary instead.
