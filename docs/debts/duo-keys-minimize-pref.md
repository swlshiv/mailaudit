# A simulator keyboard preference fails the keys-up tests

**What.** The keys-up tests (DuoHandUITests, and the "Clear search" cases in FindPillUITests and DuoFindPillUITests) wait for the system keys and read their frame through `ScreenKit.requireKeysUp`. When the simulator's keyboard preference `AutomaticMinimizationEnabled` (domain `com.apple.keyboard.preferences`) is true, the keys come up minimized and the tests fail. On 2026-11-06 at 17:47 CST and 2026-11-07 at 13:02 CST, 7 of 21 DuoHandUITests failed this way on Duo 1. On 2026-11-29 the 18 Pro had it true: the keys sat below the window. Nothing in the repo sets the preference. Only the lane's run scripts and the gatekeeper's reset write it false, so a fresh session meets the failure. The gap closes when the test setup or the run command sets the preference false before a run, and a fresh run passes.

**Status:** open. The hint at `requireKeysUp` names the preference; nothing sets it yet.

**Decision:** `duo-card-in-hand`.
