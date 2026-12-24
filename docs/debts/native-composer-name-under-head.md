# The card name field scrolls out of view while the keys are up

**What.** The composer keeps its Save row above the keys, and the card name field then leaves the screen: whole or in part on the open and closed Duo at the default text size, and at AccessibilityXL on the iPhone 18 Pro, where the suggestions go with it. At AccessibilityXL the note placeholder is also cut off. On the closed Duo at AccessibilityXL, the edit composer also leaves the card count, Cancel and Save behind the keys in the picture, taken as the composer opens. Seen in the CI pictures of runs 51320093236 and 51349876690 ([PR 478](https://github.com/swlshiv/mailaudit/pull/478)). On the closed Duo at AccessibilityXL, a tap on Record after Cancel also opened no composer in CI. The button was under the pinned head (y 89 to 141 under a head ending at 128, run 51391517294), so the tap landed on the head. The gap closes when the focused field and its suggestions stay on screen. Keeping them there when both cannot fit moves the Save row, which `no-layout-shift-under-pointer` does not allow without the owner.

**Status:** open.

**Decision:** `no-layout-shift-under-pointer`.
