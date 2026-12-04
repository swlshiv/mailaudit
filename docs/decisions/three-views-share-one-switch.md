# The bar's working views share one check-in state

The bottom bar replaces the top view switch at every width (`phone-nav-is-bottom-bar`). It switches between three working views: Orphaned, Tally and Packages. Tally and Packages share one `received` map, the date filter, search and Showing.

**Holds while:** `src/app.jsx` renders the bar with its three working tabs, Orphaned, Tally and Packages, after the Ledger tab. Test 62.8 pins that no in-page switch remains.

Orphaned hides the shared controls, because they apply to nothing there. That covers the date filter, the list, the canceled reference and the search pill. The bar survives an empty ledger, so pending envelopes cannot be stranded. The Orphaned tab carries a count badge while envelopes wait.

Re-import, Backup and Reset must stay reachable from Orphaned. No test pins that. Debt: `orphaned-reach-unpinned`.

Native: Packages counts each step and box tap from the store, as Tally does, and reads the ledger again when its tab comes back (`PackagesModel.catchUp`). A read that fails early keeps the retry: `catchUp` compares against the counts the last load drew, which a check-in does not move, so the next tab return reads again. A read that fails inside `refresh` does not (`native-packages-labels-stay-after-failed-refresh`).

The old Hide received control is now Showing. See `ruled-head-showing-unreceived`.

Kind: build

Plan: docs/decisions/three-views-share-one-switch.md#web-plan (web)

**Pinned by:** 21.4 (tab order), 62.8 to 62.10 (no in-page switch; four tabs on an empty ledger; the Orphaned count).

## Web plan

The bar in `src/app.jsx` holds the Ledger tab and three working tabs: Orphaned, Tally and Packages. Tally and Packages read one `received` map. Orphaned hides the shared controls.

## See also

- `recovery-control-not-state-gated` — why the bar must stay up on an empty ledger.
- `phone-nav-is-bottom-bar` — the bar that now holds these tabs.
- `ruled-head-showing-unreceived` — the Showing control the working views share.
- `orphaned-mail-never-decides` — the Orphaned view's limit on what it may decide.
