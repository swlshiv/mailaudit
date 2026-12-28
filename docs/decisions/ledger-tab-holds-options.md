# The options live in the Ledger tab and the Filters popover

Kind: process

Home: docs/decisions/sync-revamp-cloudflare.md

The owner ruled on 2026-10-11: "E for sure". The bar in `phone-nav-is-bottom-bar` has a fourth tab, Ledger, and the working screens hold no option rows. On the web, the owner ruled on 2026-12-03 at 23:29 and 23:32 CST, and on page items 153 to 158: the list's options sit in a popover behind a Filters button on Tally and Packages, and the Ledger tab holds the data actions and the way to the canceled orders.

The owner ruled on 2026-10-12, on GitHub sync: "i thought we are eliminating push and pull". The GitHub controls leave the UI. This follows the 2026-10-11 ruling "Cloudflare does it all" (`sync-revamp-cloudflare`).

**Status:** built in L11b, commit `12e8721` (L11b Ledger options commit), on `web/l11-bottom-bar`, and carried by L11c, commit `b62aebd` (L11c armed Reset label commit). The look of the Ledger screen is not ruled.

**Holds while:** `src/app.jsx` renders the Ledger tab as a `section` labelled "Ledger options", with no View group, and renders Showing, Sorted by and Orders from only inside the `dialog` labelled "Filters", which is shut until the Filters button opens it. The advisory line stays on the working screens. `native/Manifest/LedgerTab.swift` draws the Canceled card and the Find group (Keep typing) only while the ledger holds items, and no View group. The native Filters popover holds the same rows, with Stamped on Packages only.

## The Ledger tab

**Canceled.** A card of its own under the heading. Shows when the ledger holds items. See `canceled-orders-leave-the-list`.

Neither client has a View group. Keep typing is native only, in its own group, Find, after Data (`find-refocus-after-check-in`).

**Data.**

- Sync. Shows when this device has a remote or a Worker.
- History. Shows when the versions adapter or the remote exists.
- Re-import CSV.
- Backup. Backup + Photos shows as well when photos exist.

**Reset.** Sits last, in its own box, in red. It arms in place (`armed-reset-takes-the-row`). It shows on an empty ledger.

The Find pill is not on the Ledger tab. It is a floating search field above the bar, as `phone-nav-is-bottom-bar` rules.

## The Filters popover

On both clients, Showing, Sorted by and Orders from are not on the Ledger tab. The owner ruled a filter button by the search pill (chat, 2026-12-03 23:29 and 23:32 CST), and chose to drop the View group (page item 158 a). Native Tally has no top search field or sort menu. Its find row sits at the foot, as Packages' does.

- The panel is a popover (page item 153 b). It is a card 8px above the find row, with a tail on the button and a darker hairline, the `edge` token. It has no scrim and no Done. The button is lit while it is open, and shuts it. Escape and a change of tab shut it. A tap outside shuts it and never reaches a row. A pick keeps it open.
- Rows, in order: Showing, Sorted by, Orders from, Stamped. The Sorted by and Orders from grids stay open under plain headings.
- The popover is on Tally too, with no Stamped row, and Sorted by lists Tally's sorts (page item 155 a).
- The button shows an accent dot while a filter is off its load default: Orders from not All Time, or Stamped on. Showing and the sort never count (page item 154 a). Its label then says how many are on. Stamped counts on Packages only: it narrows nothing on Tally, though the filter stays on across the two tabs. The dot shows in forced colors.
- Showing and Stamped are not saved: each launch starts Unreceived and Stamped off. Sorted by and Orders from are saved in the ledger. A merge never moves them, so each device keeps its own. Where the popover cannot fit above the find row, its body scrolls and the "Filters" heading stays put.

## The Sync group

The Sync group shows three things:

- The server status, from the last Worker call.
- The last sync time.
- The device key box, with `Save Sync Key`.

It holds no GitHub control. It has no Pull, no Push, no Merge, and no armed ask.

The GitHub mirror left the build with the switch, so nothing runs in the background. `worker-keeps-snapshots` replaces its backup. The GitHub adapter code stays in `entry.jsx` until slice S3. No button resolves a GitHub conflict.

## Defaults and invariants

- Backup sits in the Data group, after Re-import CSV. This is an orchestrator default of 2026-10-11, because Backup is a data action. The owner's mockup G, approved on 2026-10-11, has no Backup row.
- The Ledger tab, Re-import CSV and Reset stay reachable on an empty ledger. `recovery-control-not-state-gated` requires it. Orchestrator default, 2026-10-12: what describes a list of items hides on an empty ledger. That is now the Canceled card, the Filters button and the Find pill. Pinned by 23.4 and 23.5 (search and sort stay hidden with no items).
- The Ledger tab holds the Sync and History rows inside the Data group, after the Canceled card. Pinned by 63.4, which checks the ruled order.
- The count and Cancel default for Pull's ask and Push anyway's ask no longer applies. Both asks left the UI on 2026-10-12.
- The advisory line goes to the Ledger tab. It opens the Sync group and closes History (`ruled-head-one-advisory-entrance`).

**Mockups:** `docs/design/filter-blind-1.html` and `docs/design/filter-informed-1.html` drew the choices for the web Filters button and panel. `docs/design/native-filter-popover.html` drew the native popover.

## See also

- `phone-nav-is-bottom-bar` — the bar that holds the Ledger tab.
- `recovery-control-not-state-gated` — the rule that Reset and Re-import stay reachable.
- `ruled-head-showing-unreceived` — the Showing row, now in the Filters popover.
- `canceled-orders-leave-the-list` — the Canceled card and its page.
- `history-sync-close-each-other` — History and Sync, both in the Ledger tab.
- `armed-reset-takes-the-row` — how Reset arms in place.
- `sync-panel-is-two-column-grid` — the Sync group's panel.
- `worker-keeps-snapshots` — the Worker that replaces the GitHub mirror.

**Pinned by:** 63.1 to 63.26 (group 63: the Ledger tab's groups, its gates on an empty ledger, the armed Reset, and the advisory line's route), group 63b (the Filters popover, its dot and the Canceled page), 64.1 to 64.8 (group 64: the Sync group holds no GitHub control), and `npm run check:screens` claims 6 and 20.
