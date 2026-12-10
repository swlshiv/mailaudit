# Some native button labels stay sentence case

**What.** The owner ruled that every button label is Title Case (waiting page item 81, option b, 2026-11-09 19:19 CST). These native labels are not: "Clear search" on the empty Packages list (`PackagesView.swift`) and the empty Tally list (`TallyView.swift`), and the spoken label of the Find pill's clear button (`FindPill.swift`); "show all" and "back to matches" in a Packages card's reveal line (`PackagesView.swift`); "Restore this version" on Ledger (`LedgerTab.swift`). The web writes "Clear Search", "Show All", "Back to Matches" and "Restore This Version" (`src/app.jsx`). The gap closes when each label is Title Case and a test pins it.

**Status:** open.

**Decision:** none.
