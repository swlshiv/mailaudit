# A Duo UI wait times out in CI while its value is already right

**What.** In the `duo-ui` CI job, a 5 s `XCTNSPredicateExpectation` wait in `DuoHandUITests` can time out even though the label it waits for is already right. A UI query can also time out with "Failed to get matching snapshot". `testARefundStampedFromHandLeavesTally` runs first in the class, and its first check reads Tally before any Card in Hand step. Six runs show it. In three, the xcodebuild retry passed it after a first-try failure. In two, it passed on the first try. In one, it failed both tries:

- Run 42608659920 (duo-ui run, attempt 3, head b00a847), attempt 3, head b00a847 (no chip code): failed in 293.8 s on a snapshot timeout, then passed in 51.3 s.
- Run 42625642858 (duo-ui run, head 8e65045, passed), head 8e65045 (main's batch 31): passed on the first try in 146.4 s.
- Run 42631973452 (duo-ui run, head 54d49c8, failed), head 54d49c8 (merge of main into duo-held-chip): failed in 31.1 s on the label wait (the label read "3 left · $3.00", which matches), then failed in 241.4 s on a snapshot timeout.
- Run 42643271925 (duo-ui run, head deee862, failed), head deee862 (first Duo case timeout note commit): failed in 131.0 s on the label wait (the label matched), then passed in 49.3 s.
- Run 42666668781 (duo-ui run, head b59cff0, passed first try), head b59cff0 (batch 33): passed on the first try in 53.4 s. All 48 cases passed on the first try.

In run 42643271925, the new chip case `testChipClearsTheKeysAtAccessibilityXLWithTwoMatches` failed the same way. Its `assertChipSpeaks` wait at `DuoHandUITests.swift:565` timed out though the label matched (102.5 s in all). The retry passed in 48.6 s. In run 42666668781 it passed on the first try in 59.7 s. A run with a first-try failure is not a clean pass, and a debt retires only on a cited run whose pinning tests pass on the first try. In run 43753364753 (head e7b74031 (warm-up cause commit), a warm-up test ran first in its own xcodebuild and passed in 24 s), the first test failed its first try in 192.6 s with "Failed to launch dev.shivinate.manifest" at `DuoWindowSupport.swift:55`, after the launch sat about 70 s and then about 115 s. It passed on the retry in 61.7 s. `testMatchRowClearsTheKeysUnderAReleasedBox` also needed its retry. A cold start that one earlier test in another xcodebuild process clears is not supported. The cause is unmeasured: it may sit in the host or the simulator. The next step is to log simulator and host load before and during the first test. The gap closes when the cause is found and four runs in a row pass these cases on the first try.

**Status:** open. Found 2026-11-09 in lane `duo-held-chip`. Neither case is skipped or retried by hand.

**Decision:** `duo-ui-runs-on-pr-label`.
