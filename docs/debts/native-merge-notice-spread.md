# The merge notice moves the rows on the open Duo spread

**What.** The merge notice sits in the list. On one page, `MastheadScreen` scrolls by the notice's height when a reply lands it, replaces it or clears it, so the rows stay in place. On the open Duo spread the scroll keeps no position binding, so it does not move. There the rows on the left page of Orphaned and Tally move down by the notice's height when it lands, and up when a reply clears it. This breaks `no-layout-shift-under-pointer`. The movement is read from the code and unmeasured. The gap closes when the spread keeps the rows in place too.

**Status:** open. No lane is briefed.

**Decision:** `native-reply-waits-generation`.
