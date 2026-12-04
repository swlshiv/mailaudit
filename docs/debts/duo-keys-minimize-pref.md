# A simulator keyboard preference fails the keys-up tests

**What.** The keys-up tests (DuoHandUITests, and the "Clear search" cases in FindPillUITests and DuoFindPillUITests) wait for the system keys and read their frame through `ScreenKit.requireKeysUp`. When the simulator's keyboard preference `AutomaticMinimizationEnabled` (domain `com.apple.keyboard.preferences`) is true, the keys come up minimized and the tests fail. On 2026-11-06 at 17:47 CST and 2026-11-07 at 13:02 CST, 7 of 21 DuoHandUITests failed this way on Duo 1. On 2026-11-29 the 18 Pro had it true: the keys sat below the window. Nothing in the repo sets the preference. Only the lane's run scripts and the gatekeeper's reset write it false, so a fresh session meets the failure. The gap closes when the test setup or the run command sets the preference false before a run, and a fresh run passes.

**Seen again 2026-12-03.** The iPhone 18 Pro (86F9268A) and iPhone Duo 3553660D both had `AutomaticMinimizationEnabled` true. With it true the keys sat parked under the window (keyboard element at the window's height plus 44 pt: y 918 in 874 pt, y 722 in 678 pt), so Pro and Duo keys-up tests failed or proved nothing. The Sim Manager session set it false on both while the devices were shut down. A fresh simulator may still carry it.

**Seen again 2026-12-04.** On the iPhone 18 Pro, `ScreenKit.requireKeysUp` failed on unmutated code in the PR 426 lane ("keys are not up", hardware keyboard seen), measured 01:17 CST. The Pro's `AutomaticMinimizationEnabled`, set false on 2026-12-03, had reverted to true. After it was set false again and the simulator's Connect Hardware Keyboard setting turned off, the rerun at 01:18 to 01:30 CST had the keys up (mutant red, restored green). So the Pro carries this gap too, and the preference does not stay set. The claude-settings step `sim-keys-up-pref-check` is queued to check and set both preferences before a keys-up test, and its plan finds what resets the preference.

**Status:** open. The hint at `requireKeysUp` now names the preference (2026-11-08); nothing sets it yet.

**Decision:** `duo-card-in-hand`.
