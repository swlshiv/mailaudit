# The native photo sweep is built and not pinned

**What.** `PhotoSweeper` removes a blob that no envelope or draft uses, and `ManifestApp` runs it. No test in the repo pins it yet:

- The cases in `PhotoSweepTests.swift` still run on `PhotoSweeperStale`, a test-only stub, so 8 of them are red.
- No case sweeps while `PhotoCapture.stage` has written a blob and not returned. `PhotoCapture.afterWrite` is the seam for one.
- No case drives the app's triggers (`SweepWatcher` in `ManifestApp.swift`).

One behaviour also differs from the web. A Reset or a restore clears the web's composer drafts, and nothing clears `OrphanedModel.drafts`. So a draft's photos outlive both, and an edit draft whose envelope is gone keeps its photos until the app quits.

The gap closes when the sweep cases run on `PhotoSweeper`, the stub is gone, a case holds the staged blob, a case drives the triggers, and a Reset and a restore clear the drafts.

**Status:** open. The product code is built. A test-author owes the cases.

**Decision:** `orphan-sweep-drops-unused-photos`.
