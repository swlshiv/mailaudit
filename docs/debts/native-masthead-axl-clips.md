# The native masthead wraps and clips at accessibility text sizes

**What.** At accessibility text sizes two masthead lines break. The empty save-slot reserve (`SaveSlot`, 13 characters wide, in `native/Manifest/MastheadView.swift`) takes about half the foot row, so "14 still missing · $67.50" wraps over 3 lines where the web keeps one. The pinned running head (`native/Manifest/MastheadScreen.swift`, `RunningHead`) shrinks its title and figure to a 10pt floor, so the shrink factor is 10 over the scaled size (2026-11-28). Whether that clears the 375pt "Text clipped" flags, or shows the whole figure at accessibility sizes, is unmeasured. The web always shows the whole figure. Default sizes are fine. The step 5 design review of 2026-10-28 found them. The gap closes when both lines keep their full text at accessibility sizes with the slot still reserved (`masthead-save-slot-reserved`), and an audit at that size passes.

**Status:** open. Step 5 merges with it open.

**Decision:** `masthead-running-head-sticky`.
