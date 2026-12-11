# Some native button labels stay sentence case

**What.** The owner ruled that every button label is Title Case (waiting page item 81, option b, 2026-11-09 19:19 CST). These native labels are not: "Clear search" on the empty Packages list (`PackagesView.swift`), and the spoken label of the Find pill's clear button (`FindPill.swift`); "show all" and "back to matches" in a Packages card's reveal line (`PackagesView.swift`); "Restore this version" on Ledger (`LedgerTab.swift`); the Last stepper's spoken labels "Fewer days" and "More days" (`FiltersPopover.swift`); and the Tally sort labels in `TallySort.label` (`native/ManifestKit/Sources/ManifestKit/Tally.swift`): "Most missing", "Cost basis", "Most ordered", "$ remaining" and "Unit rate". The Orders from and Packages sort labels are Title Case on both clients, because both read them from the rules bundle (`RANGES` and `PKG_SORTS` in `src/view-rules.mjs`). The web writes "Clear Search", "Show All", "Back to Matches", "Restore This Version", "Most Missing", "Cost Basis", "Most Ordered", "$ Remaining" and "Unit Rate" (`src/app.jsx`, `ITEM_SORTS`). The gap closes when each label is Title Case and a test pins it.

**Status:** open.

**Decision:** none.
