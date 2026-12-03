# Native working screens show two sync advisory lines

**What.** The web shows an advisory line on its working views for no key, an unreachable server, a refused ledger shape, a backup older than a day and unreadable photos. The native line covers a refused key and a ledger that is too large: `SyncLine.swift`. The Ledger tab Sync row shows some of the other states. On a working screen, a phone that stopped syncing says nothing. The native Orphaned and working screens show no unreadable-photos line either: `PhotoRun.unreadable` is set by both photo runs, and no screen reads it. The photo message shows only in the Ledger Sync panel, as on the web. The refused-key panel also offers no fix. The gap closes when each state has its line and a test pins it.

**Status:** open. No lane is briefed.

**Decision:** `ruled-head-one-advisory-entrance`.
