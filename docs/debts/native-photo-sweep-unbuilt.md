# The native sweep triggers are unpinned, and drafts outlive a Reset

**What.** Two gaps stay in the native photo sweep:

- No case drives the app's triggers (`SweepWatcher` in `ManifestApp.swift`).
- Native keeps composer drafts across a Reset or a restore, where the web drops them. Only a save clears one draft in `OrphanedModel.drafts`. So a draft's photos outlive both, and an edit draft whose envelope is gone keeps its photos until the app quits.

The gap closes when a case drives the triggers, and a Reset and a restore clear the drafts.

**Status:** open.

**Decision:** `orphan-sweep-drops-unused-photos`.
