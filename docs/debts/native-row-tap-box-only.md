# Only the box checks in a native item row

**What.** A tap anywhere on a web item row checks the line in. The native row takes the tap on its 45pt box only: `ItemLine` in `native/Manifest/ItemLine.swift`. Packages and Tally copies share it. The gap closes when a tap on the row checks in, the order id and stepper keep their own taps, and a test pins each.

**Status:** open. No lane is briefed.

**Decision:** `native-parity-table`.
