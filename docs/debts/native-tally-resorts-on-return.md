# Native Tally re-sorts after a Packages bulk press or stamp

**What.** The web holds the Tally row order after a Mark all or a stamp on Packages. The native app reloads Tally after either one (`PackagesTab` change handler in `native/Manifest/RootView.swift`), and a reload sorts again, so rows can sit elsewhere on the next visit. Found by reading. The gap closes when a reload keeps the held order, as the web does, and a test pins it.

**Status:** open. No lane is briefed.

**Decision:** `native-parity-table`.
