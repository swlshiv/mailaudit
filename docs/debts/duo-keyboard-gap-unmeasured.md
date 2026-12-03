# The Duo keyboard gap is unmeasured

**What.** On the open Duo, every tab reserves the custom tab bar's height as a bottom scroll margin. The ruling keeps the bar under the keyboard, so with the keys up the margin still adds 76 pt of trailing scroll room above them. No run has measured how that looks at the end of a list. Card in Hand types a name on every card, so it shows on the main path. The keyboard panel also draws about 44 pt above the frame XCTest reports for it: 405 pt against 449 pt, read from one simulator screenshot on 2026-10-28.

**Tonight's readings (2026-12-03 01:29 CST, iPhone Duo simulator, from the Orphaned composer Save tests of PR 431).** Folded: with the keys up, the keyboard element read from y 722 in a window 678 pt high, so the keyboard frame is not in the window's space, and the Save-above-the-keys check read Save's bottom at 967. Open: after `duo-fold <udid> open` the window of a fresh launch stayed 466 x 678 pt, not the 951 x 669 pt of the flat pose, so the pose did not take. The tests are kept on origin `archive/claude/orphaned-save-tests` (`9ee8b180`). The folded Duo is the owner's daily device, so a lane for this gap follows PR 431.

**Status:** open. Measure it with the keys up at pose flat, scrolled to the end of a list.

**Decision:** `duo-card-in-hand`.
