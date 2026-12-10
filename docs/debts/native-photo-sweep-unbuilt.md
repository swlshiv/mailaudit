# The native photo sweep is built and not pinned

**What.** `PhotoSweeper` removes a blob that no envelope or draft uses, and `ManifestApp` runs it. No test in the repo pins it yet:

- The cases in `PhotoSweepTests.swift` still run on `PhotoSweeperStale`, a test-only stub, so 8 of them are red.
- No case sweeps while `PhotoCapture.stage` has written a blob and not returned. `PhotoCapture.afterWrite` is the seam for one.
- No case drives the app's triggers (`SweepWatcher` in `ManifestApp.swift`).

The gap closes when the sweep cases run on `PhotoSweeper`, the stub is gone, and a case holds the staged blob.

**Status:** open. The product code is built. A test-author owes the cases.

**Decision:** `orphan-sweep-drops-unused-photos`.
