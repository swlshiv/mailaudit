# The custom date range is picked, not typed

The custom range uses a month picker. The months come from the orders that the ledger actually contains, newest first. The iOS numeric keypad has no hyphen key. So a masked `YYYY-MM-DD` field cannot be completed on the only device this app ships to.

**Holds while:** `RANGES` in `src/view-rules.mjs` lists seven options, and `src/app.jsx` still shows an "Exact Dates" disclosure.

**Pinned in part by:** test/app.test.mjs:1162 (the date range row of the Filters popover). No test checks that the range is picked, not typed.

A month needs no keyboard. It cannot express 2026-02-31. It also makes the ~140px UA minimum width irrelevant. That width is what collapsed the date range in the first place. The native date pair survives behind an **Exact Dates** disclosure, for the rare precise case.

Reading the month off the ISO string is deliberate. `Date.parse("2026-05-01")` is UTC midnight. In any zone behind UTC, `getMonth()` rolls it back to April. Test 23.16 catches that. Older M/D/YY exports parse as local midnight, so they take the local-getter branch.

All **seven** RANGES options ship. They are laid out four to a row, so they cost two rows rather than three.

## See also

- `ruled-head-masthead-vocabulary` — the vocabulary this control keeps.
- `head-panels-carry-paper-fill` — the panel fill this control shares.
