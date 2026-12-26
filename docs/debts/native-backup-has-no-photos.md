# Native Backup holds no photos

**What.** `LedgerStore.backup()` exports the ledger document only, and `LedgerTab` offers one Backup row. The web app adds Backup + Photos when photos exist (`backup-files-restore-two-ways`). Lane N10 (the photo lane) owns native photos, see `native-build-lanes`. The gap closes when native Backup offers the photos form and a test pins that the file holds each photo.

**Status:** open. The photo views it waited for are on the screens.

**Decision:** `backup-files-restore-two-ways`.
