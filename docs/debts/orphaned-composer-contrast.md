# The ready Orphaned composer fails contrast on its card count and its Save

**What.** `testAccessibilityAuditOrphanedComposerReady` (the ready composer's contrast audit) failed "Contrast failed" on 2 of 2 tries in duo-ui run 42653870499, job pro-ui-a, on main `9bafcad` plus one Makefile comment line (2026-11-09). It flags two elements: the "1 card" text, which has no id, and the ready Save envelope button (`orphaned-save`). The audit skips contrast on disabled elements by owner ruling (`inactiveContrast`, decision `audit-skips-measured-flags`, the owner's ruling on named audit skips). Save is disabled in the not-ready states, so their passes say nothing about Save. The Cancel, Edit and Discard buttons have a named skip. Owner ruling 138 a (owner 13:22 CST Nov 29 2026) keeps the ready audit, which flags these two elements, skipped until the Save fix lands. Debt `native-orphaned-colours-unbuilt` covers a different finding: text with no element, which comes and goes. The gap closes when the ready audit passes with the skip dropped, through a found cause. Owner ruling 138 a grants the skip meanwhile. A skip alone does not find the cause.

**Colours clear by the tokens.** These figures are computed from `shared/tokens.json`. They are not sampled from rendered pixels. Source: the designer's notes on branch `lane/orphaned-composer-contrast` at `99e1b30`.

- "1 card" count: `inkSoft` on `card`, 5.24:1 (floor 4.5:1).
- Ready Save text: `card` on `ink`, 12.17:1 (floor 4.5:1).
- Ready Save fill against the `card` around it: `ink` on `card`, 12.17:1 (floor 3:1).

So the colours are not the likely cause.

**The cause is unmeasured.** The likely cause is how the audit samples rendered pixels. That is the same class as debt `tally-audit-contrast-flags` (the Tally audits' contrast flags, which also clear by the tokens). The container shadow measured on Tally does not apply here. Orphaned puts its shadow on the fill, not the container (designer's notes).

**Route.** A named skip needs an owner grant (decision `audit-skips-measured-flags`). The coordinator sent the question to the owner as waiting-page item 84, which cites that decision. Item 84 closed at 20:18 CST on 2026-11-21, replaced by item 116: a margin above the keyboard, or a named skip on the Save frame. The designer's mockup and its size and frame picks are parked on branch `lane/orphaned-composer-contrast` at `99e1b30`. None of those picks is built, and no Mac runs are spent on them. The "1 card" count has no id, so a skip for it needs one first (designer's notes).

**Status:** open. Lane `orphaned-save-fix` builds the fix, stacked on PR 422 (the contrast-measurement PR), started Dec 2 2026 18:10 CST. Owner ruling 138 a (owner 13:22 CST Nov 29 2026) keeps `testAccessibilityAuditOrphanedComposerReady` skipped until a fix keeps Save clear of the keyboard; the fix PR drops the skip. No owner grant is pending: item 84 closed as replaced by item 116, which the owner answered. Tracked at roadmap step `orphaned-composer-colours`, the roadmap item for this debt. Waiting-page item 116 a, "Build the margin as drawn" (2026-11-21 20:26 to 20:28 CST), is superseded only for its 56 pt size by ruling 123 a, "Accept 12 pt" (2026-11-22 12:27 CST). Its one-move exception stands, and PR 389 built the 12 pt margin (`no-layout-shift-under-pointer`). This debt stays until a green audit run retires it.

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** `orphaned-colours-by-meaning` (Orphaned uses the app's colour meanings).
