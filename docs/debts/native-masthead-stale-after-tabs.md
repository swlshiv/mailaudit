# The native masthead and Packages go stale after another tab writes

**What.** `MastheadModel.refresh()` now runs at boot, after a check-in on Packages or Tally, after each Orphaned write and after a Ledger reset or restore. `PackagesModel` reloads at boot, after its own check-in and after an Orphaned write (the `onChange` of the Orphaned tab in `RootView.swift`). A Tally check-in does not reload Packages. The Packages rows read old data until a Packages bulk press or check-in, an Orphaned write, an adopted sync reply, a Reset or restore, or a restart. A Packages stepper tap in that window counts from the old figure (`step` in `Packages.swift`), so it overwrites the Tally check-ins on that line. A box tap also picks its count from the old figure (`toggle`), so it can replace the Tally count. The overwrite is read from the code and not reproduced. The web views read one check-in state (`three-views-share-one-switch`). The gap closes when every write that moves a check-in reloads `PackagesModel`, and a test pins each write path. `MastheadModelTests` pins the masthead side.

**Status:** open.

**Decision:** `native-parity-table`.
