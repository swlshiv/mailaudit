# The native Ledger tab lacks the View group

**What.** The native Ledger tab holds the Sync row and panel, the History row, the Backup row and the Reset box, in `native/Manifest/LedgerTab.swift`. No lane builds the native View group: Showing, Sorted by and Orders from. The web has dropped its own View group (`native-filter-popover-unbuilt`). Hide received and Sort sit on the Tally screen until a lane builds the group. Orders from is on no native screen. As of 2026-11-29, a lane in flight puts Showing in the Ledger tab. Re-import CSV stays on the web (`csv-import-stays-web`). The open History version row also lacks the web's detail line, "N lines, M checked in — K against now." The gap closes when a lane lands the View group and the detail line.

**Status:** restyle lane, after step 10 (owner item 59 a, 2026-11-08).

**Decision:** `native-build-lanes`.
