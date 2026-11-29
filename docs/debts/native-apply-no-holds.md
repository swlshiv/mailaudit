# A native sync reply holds for a press only

**What.** The web holds a sync reply while an envelope draft is open or a Reset or Restore ask is armed, and keeps the row in view in place when the reply lands. The native gate (`PressGate`) holds for a press only. So a reply can change the count an armed ask shows, a later Save can write an old draft over a synced envelope, and rows can move with no anchor. The movement is unmeasured and may break `no-layout-shift-under-pointer`. The gap closes when the native client holds and anchors as the web does, or a ruling says it need not.

**Status:** open. No lane is briefed.

**Decision:** `auto-apply-happens-now`.
