# The native sync line moves rows when it arrives or leaves

**What.** The sync advisory line is in the list, under the masthead, as on the web. It waits for a press to end. No scroll holds the rows, so at the top of a list each row drops by the line's height when the line arrives, and jumps up when it leaves. This may break `no-layout-shift-under-pointer`. The web has the same movement. Draft PR 459 (Native: show the merge notice) holds rows for the merge notice, and the line could join that group. The gap closes when rows stay in place, or a ruling says they need not.

**Status:** open. The question of the line's place on the open Duo is with the owner.

**Decision:** `ruled-head-one-advisory-entrance`.
