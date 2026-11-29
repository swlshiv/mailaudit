# The native assign Undo acts on stale data

**What.** Two faults, found by reading. First, `undoAssign` in `OrphanedModel.swift` writes the held envelope back with a new time, and does not check for a change since the assign. An edit or a discard after the assign, local or synced, is overwritten, so a discarded envelope can return. The web refuses that Undo. Second, a Reset or a restore does not clear the held Undo: `reloadAll` in `native/Manifest/ManifestApp.swift` ends the bulk Undo only. `undo-removes-only-its-delta` says a restore and a Reset clear the bar. Neither fault is reproduced on a device. The gap closes when both are fixed and a test pins each.

**Status:** open. No lane is briefed.

**Decision:** `undo-removes-only-its-delta`.
