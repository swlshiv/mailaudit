# Controls earn their place, and the End of mail day view opens from the empty query

Kind: build

Plan: docs/design/duo-hand-gaps-notes.md#the-eight-parts (native)

**Status:** ruled 2026-11-19 23:23 CST (page item 79 a). Built in PR 390 (the Hand end-of-day build, `HandScreen.swift`): the empty query opens the End of mail day view once one card is in today. Its two missing pieces are part of debt `duo-hand-mockup-gaps`.

The house rule `ux-control-earns-place` is in the claude-settings record `ux-house-rules`, rule P. Its text stays there. This record holds how this repo applies it.

Owner ruling, page item 79 a, 2026-11-19 23:23 CST: the End of mail day view opens from the empty query. Once one card is in today, an empty query shows the day's pile and what is not normal. Option b, a Day's end control in the header, is not chosen. Gain of a: no new control. Loss: the view appears without being asked for.

Departs from: before item 79 a, main's empty query showed the start hint (`HandScreen.answer`). The build keeps that hint until one card is in today; then the empty query shows the day's pile and what is not normal. The design notes for this part are `docs/design/duo-hand-gaps-notes.md`, part 7.

**Holds while:** the empty query is the way into the End of mail day view. Option b stays unbuilt.

**Pinned in part by:** `testEmptyQueryShowsTodaysPileAndNotNormalOnceACardIsInToday` and `testEmptyQueryKeepsTheStartHintBeforeAnyCheckInToday` (duo-ui, on a labelled pull request). No test checks that no header control exists.
