# A Task.sleep in the lapse task aborted the CI native test process

**What.** On the hosted runner (Xcode 26.6), the lapse task of `VersionsModel` (`arm` in `Versions.swift`), when it called `Task.sleep`, aborted the `xctest` process (signal 6) as `PhotoIdsRestoreTests.testARestoreOnADeviceThatHoldsEveryPhotoKeepsEveryId` started. No log line names the reason, and Xcode 27.2 with the thread sanitizer on this Mac never reproduces it. Three runs pin it: 0410673a, a task that calls the injected sleep and never writes to the model, aborted (run 47060195253); 0ba24c85, a task that never calls it, did not (run 47226087600); and f5343736, the real timer on a dispatch timer instead of `Task.sleep`, passes `native` (run 47274485179). A named function in place of the default closure (9967cdd2, run 47135148177) still aborted. The dispatch timer is a bandaid: the mechanism is unknown. Other `Task.sleep` sites: `WorkerLink.swift:45` in the Kit runs under the tests and is the likeliest next abort site; the app-only sites are `BulkViews.swift:59`, `HandScreen.swift:144`, `ManifestApp.swift:135`, `OrphanedView.swift:515` and `StampViews.swift:170`. The gap closes when a run on Xcode 26.6 names the mechanism and the timer is back on `Task.sleep` or the cause is fixed where it lies.

**Status:** open.

**Decision:** `armed-reset-takes-the-row`.
