# The Duo keyboard gap is unmeasured

**What.** On the open Duo, every tab reserves the custom tab bar's height as a bottom scroll margin. The ruling keeps the bar under the keyboard, so with the keys up the margin still adds 76 pt of trailing scroll room above them. No run has measured how that looks at the end of a list. Card in Hand types a name on every card, so it shows on the main path. The keyboard panel also draws about 44 pt above the frame XCTest reports for it: 405 pt against 449 pt, read from one simulator screenshot on 2026-10-28.

**Orphaned composer cells, measured 2026-12-03 (iPhone Duo simulator, keyboard preference `AutomaticMinimizationEnabled` false).** Folded (window 466 x 678 pt): with the keys up and a card added, Save lies above the keys' drawn top and is hittable (`DuoSpreadUITests.testClosedOrphanedComposerSaveClearsTheKeys`, passed 11:07 CST). Open (window 951 x 669 pt): the same on the left page, and Save clears the fold strip (`testFlatOrphanedComposerSaveClearsTheKeys`, passed 11:15 CST). The earlier reading of the keyboard at y 722 in a 678 pt window was not another coordinate space: 722 is the window height plus the 44 pt strip, the keys parked below the window because they were not up (the preference was true; debt `duo-keys-minimize-pref`). The earlier open-pose failure was `duo-fold open` failing in a hold script with HINGE unset.

**Status:** open. Measure it with the keys up at pose flat, scrolled to the end of a list.

**Decision:** `duo-card-in-hand`.
