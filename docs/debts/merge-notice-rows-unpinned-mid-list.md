# The merge notice's row hold is pinned at the top of a list only

**What.** `testARowInViewKeepsItsYWhenTheNoticeLands` lands the notice at scroll offset 0. No case lands it mid-list or checks a row after Dismiss, though `MastheadScreen` moves the scroll on both paths. The gap closes when a case scrolls before the reply, and checks a row's y after it lands and after Dismiss.

**Status:** open. No lane holds it.

**Decision:** `native-reply-waits-generation`.
