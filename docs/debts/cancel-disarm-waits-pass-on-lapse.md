# The "Cancel disarms" waits also pass when the ask simply lapses

**What.** Four native UI tests tap Cancel on an armed ask, then wait for the ask to be gone: `PackageBulkUITests` (the width case at line 177, the Packages Clear case at 275, the Tally Clear case at 485) and `PackageStampUITests` (the Remove case at 262). Each wait reads `exists == false` on the ask's confirm button. The ask also goes away by itself 4 seconds after the arming tap (`BulkViews.swift`, `StampViews.swift`). On a slow runner a query takes 1 to 3 seconds, and each wait now allows 15 s, so a Cancel that did nothing would pass once the 4 s timer ran out. The tests cannot tell Cancel working from the timer, so they would stay green if Cancel broke. Found by the round 4 reviewer of PR 422 (2026-12-02); read from the code, not shown by a run.

**Close.** Read the disarm before the timer can fire: take one snapshot right after the Cancel tap and assert the ask is absent in it, or assert a state only a working Cancel leaves, and prove the new check red against a build whose Cancel is a no-op.

**Status:** open. Not seen failing; nothing skipped.

**Decision:** `native-bulk-check-in` (it owns the Clear ask; the Stamp case at 262 follows `stamp-band-opens-the-editor`).
