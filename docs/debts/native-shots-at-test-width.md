# A screenshot can be taken at the tests' 375 pt width

**What.** `ScreenKit.launch` passes `-ManifestUITestWidth 375` unless told otherwise, so a screenshot taken through it shows a 375 pt column that the shipped app never draws. On 2026-11-29 a design review judged such shots of the 18 Pro (402 pt) and the folded Duo (466 pt) and failed a layout fault that was the test's own. Nothing stops the next screenshot run doing the same. The gap closes when a screenshot for review launches at the device's own width by a shared helper, or a check refuses the width argument in one.

**Status:** open.

**Decision:** `duo-ui-runs-on-pr-label`.
