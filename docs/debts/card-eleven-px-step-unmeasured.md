# The 11px row step at 320px is unmeasured

**What.** At `1607933` (Tally row shift fix commit) the three-button state was not reproduced, so the 11px row step at 320px is unmeasured at the grid head. The gap closes when that state is reproduced at 320px and the step is measured.

**Status:** open.

**Decision:** `card-reserved-geometry`.
