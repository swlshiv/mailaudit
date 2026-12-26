# Phone navigation is a bottom glass bar

The owner ruled on 2026-10-11: "bottom bar D is gorgeous! yes go for it". On a phone, navigation is a floating glass capsule in the parchment palette. This is variant D. It has four tabs, from left to right: Ledger, Orphaned, Tally and Packages. The owner ruled the order on 2026-10-11: "move ledger to be most left on the bottom bar". The bar replaces the top view switch at every width.

**Status:** built in L11a, commit `250823d` (L11a: floating glass bottom bar, four tabs, search pill decision) (L11a bottom bar and four tabs). The Ledger tab is built in L11b, commit `12e8721` (L11b: Ledger tab holds the options; GitHub controls leave the Sync panel) (L11b Ledger options commit). The gear icon is built in L11c, commit `b62aebd` (L11c: armed Reset keeps its label, GitHub states go quiet, gear tab) (L11c armed Reset label commit). The owner approved mockup G on 2026-10-11: "G looks decent", and "this is the right direction go". The owner expects polish of the Ledger view and the app after the build. The orchestrator made two calls on the bar on 2026-10-12, as defaults the owner may overrule (see Defaults). The native bar is built in lane N5 (PR #82 (testn5: red tests for the native shell and Packages), native shell red tests, N5), as the system tab bar with the gear on the Ledger tab.

**Holds while:** `src/app.jsx` renders the bar as a `nav` labelled Views. It holds four tabs in the order Ledger, Orphaned, Tally, Packages. It marks the current tab with `aria-current`. The native target is iOS 26, as `native-swift-rebuild` sets it. The web palette is the parchment ledger, as `design-parchment-ledger` sets it.

Kind: build

Plan: docs/decisions/phone-nav-is-bottom-bar.md#the-web-bar-variant-d (web)

Plan: docs/decisions/phone-nav-is-bottom-bar.md#the-native-bar (native)

## The web bar (variant D)

- A floating glass capsule. It is fixed to the bottom of the screen. It is inset 24px from each side.
- It is 64px tall. It sits 12px above the bottom edge, plus the safe-area inset, so it clears the home indicator.
- It is capped at 480px wide and centred on wide screens.
- Its fill is the paper token at 62%, with blur and saturate. The fill is `color-mix` over the token, not `rgba()`. See `design-parchment-ledger`.
- A hairline border in the line token. A soft shadow.
- Each tab has a 22px line icon above its label. Each tab is at least 44px by 44px.
- The active tab sits in an inner card-colour pill, at 90% of the card token. Its icon and label use the accent colour. The build sets no transition on the active fill.
- The Orphaned tab keeps its count badge. It shows the number of pending envelopes.
- The page has bottom padding of 148px, plus the safe-area inset. The last card scrolls clear of the bar and the pill.

The web lane is L11 in `ux-house-rules-govern`.

## The native bar

Native Packages and Tally draw the Find pill (`FindPill.swift`): above the tab bar on one page. On an open Duo, Packages' pill sits on the right page above the custom bar, and Tally's sits on the left page. Native Tally's query is its own, apart from Packages' (debt `native-filters-tally-only`).

The Swift app uses the system tab bar, built in lane N5, see `native-build-lanes`. The system tab bar gives the real iOS 26 glass. Lane N6 (the shared money format lane) built Tally and lane N7 (the Orphaned composer lane) built Orphaned. Lane N8 (the masthead and backup lane) built the Backup row of the Ledger tab. Debt: `native-ledger-tab-unbuilt`.

Orchestrator default, 2026-10-12, N5: the native app is iPhone-only (`TARGETED_DEVICE_FAMILY` 1). The four tabs, left to right, are Ledger (`gearshape`), Orphaned (`envelope.badge`), Tally (`number`) and Packages (`shippingbox`). `RootView` builds them.

## The Ledger tab

The first tab is Ledger. It holds the Canceled card and a Data group, with Reset last. The native tab adds a Find group, for Keep typing (`find-refocus-after-check-in`). It shows no package. See `ledger-tab-holds-options`.

## Find

A find row sits above the bar, 8px above it. It is inset 24px from each side, capped at 480px, and 48px tall. On the web it holds two controls with 8px between them: the Filters button, a 48px circle, and the search pill, which takes the rest (owner, chat, 2026-12-03 23:32 CST). The button wears the pill's glass. See `ledger-tab-holds-options` for the popover it opens.

The pill has a magnifier icon and a 16px input, so iOS does not zoom. Its border turns accent while it has focus.

The pill replaces the in-page Find field. It filters the same way. The find row shows only on Tally and Packages, and only when the ledger holds items. It is absent on Ledger, on Orphaned, and on an empty ledger.

On both clients, neither list view has a ruled row. The stamped filter is in the Filters popover (`stamped-filter-on-the-pipeline`), and canceled orders are a page of the Ledger tab (`canceled-orders-leave-the-list`).

## Defaults and invariants

- Above phone width, the same bar and pill show, centred with a 480px maximum width. This is an orchestrator default of 2026-10-11 that keeps one layout. The owner may overrule it.
- Orchestrator default, 2026-10-12: the 480px layout applies to the web only. The native app is iPhone-only.
- Re-import CSV and Reset stay reachable on an empty ledger and from every screen. `recovery-control-not-state-gated` requires it. L11b moved both to the Ledger tab. One tap on the bar reaches that tab from any screen.
- The Ledger icon is a gear, as in mockup G. `BAR_ICONS.ledger` in `src/app.jsx` draws a gear outline around a centre circle. It replaced the circle with eight rays. Orchestrator default, 2026-10-12. Unpinned: no test reads the icon.
- The bar shows on an empty ledger, so Re-import CSV and Reset stay one tap away. Orchestrator default, 2026-10-12. It follows `recovery-control-not-state-gated`. Pinned by 62.9 (the four tabs on an empty ledger) and 63.16 to 63.20 (the Ledger tab reaches Sync, History, Re-import CSV, Backup and Reset on an empty ledger).

**Pinned by:** 21.4 (tab order, Ledger first), 62.1 to 62.10 (the nav landmark, the current tab, the Ledger tab without a package, the pill, the retired switch, four tabs on an empty ledger, the Orphaned count), 63.4 to 63.7 (the Ledger tab's options and its current tab), 63.16 to 63.20 (the Ledger tab is reachable on an empty ledger), 43.1 and 43.2 (the current tab follows the view), and `npm run check:screens` (claim 5, the geometry of the bar and the find row at 402px, 440px and 466px).

## See also

- `ledger-tab-holds-options` — the options that the Ledger tab holds.
- `design-view-switch-equal-thirds` — the retired top switch that this bar replaces.
- `motion-the-switch-is-one-object` — the retired switch's motion. The bar's motion is not ruled.
- `three-views-share-one-switch` — the three working views that the bar's tabs name.
- `ux-house-rules-govern` — the house rules that the web lane L11 cites.
- `native-build-lanes` — lane N5, which built the native tab bar.
- `no-layout-shift-under-pointer` — the invariant the bar must keep.
