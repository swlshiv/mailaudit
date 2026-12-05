# A search raise slides the list after Return

**What.** The raise that puts a typed search's first match above the keys runs on every keystroke. PR 446 (search match above the keys, merged as commit 4638c1ac) added it. In `native/Manifest/PackagesView.swift`, `find()` ends with `raise += 1` whenever a query is set and rows exist. `RaiseFirstMatch` then calls `scrollToUpper(firstRow)`, anchored at 0.35 (`upperAnchor` in `MastheadScreen.swift`). Typing "Lightning" raises nine times. After Return puts the keys away, the short list clamps back and slides, so a quick check-in tap on a check box can miss. The web does not scroll on find. `src/app.jsx` sets the query on change (`onChange={setQuery}`) and does nothing else. The raise is the draft fix that `search-match-under-keys` describes.

**Evidence.**
- Local: `FindPillUITests.testKeepTypingOnLeavesTheKeyboardAwayAfterReturnAndACheckIn` (added with PR 426) fails at `FindPillUITests.swift:177` on the merged head, commit 92dd9bbe. It passes on commit 9556bd08, before PR 446.
- Hosted: it fails 2 of 2 on job `pro-ui-d` of CI run 47483404414. A duplicate run, 47483373881, on the same head passes.

**Status:** open, as of 2026-12-05 01:02 CST. No fix lane starts before the weekly usage reset, Wed 2026-12-09 13:00 CST, per the coordinator.

**Fix path.** Test first, then fix.
- Raise once per query, or skip the raise once `finding` is false.
- The test waits for the list to hold still before it taps, or it asserts that the list does not slide after Return.
- The existing test is red on the merged head. The fix must turn it green.

**Decision:** `search-filters-inside-package`.
