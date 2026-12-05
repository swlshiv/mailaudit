# The native Ledger tab lacks Sorted by and Orders from

**What.** The native Ledger tab holds the View group (Showing and Keep typing), the Sync row and panel, the History row, the Backup row and the Reset box, in `native/Manifest/LedgerTab.swift`. No lane builds the rest of the View group that `ledger-tab-holds-options` puts in the Ledger tab: Sorted by and Orders from. The native Tally screen keeps its sort menu. Orders from is on no native screen. Re-import CSV stays on the web (`csv-import-stays-web`). The open History version row also lacks the web's detail line, "N lines, M checked in — K against now." The gap closes when a lane lands both rows and the detail line.

**Status:** restyle lane, after step 10 (owner item 59 a, 2026-11-08).

**Decision:** `native-build-lanes`.
