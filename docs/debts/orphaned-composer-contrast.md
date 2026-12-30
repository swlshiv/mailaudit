# The ready Orphaned composer fails contrast on its card count and its Save

**What.** `testAccessibilityAuditOrphanedComposerReady` (the ready composer's contrast audit) failed "Contrast failed" on 2 of 2 tries in duo-ui run 42653870499 (duo-ui run of 2026-11-09, pro-ui-a job failed), job pro-ui-a, on main `9bafcad` (merge of PR #279 (Batch armed-discard-31: armed-discard test counts timer lapses PR 272), armed discard) plus one Makefile comment line (2026-11-09). It flags two elements: the "1 card" text, which has no id, and the ready Save envelope button (`orphaned-save`). The audit skips contrast on disabled elements by owner ruling (`inactiveContrast`, decision `audit-skips-measured-flags`, the owner's ruling on named audit skips). Save is disabled in the not-ready states, so their passes say nothing about Save. The Cancel, Edit and Discard buttons have a named skip. Owner ruling 138 a (owner 13:22 CST Nov 29 2026) keeps the ready audit, which flags these two elements, skipped until the Save fix lands. Debt `native-orphaned-colours-unbuilt` covers a different finding: text with no element, which comes and goes. The gap closes when the ready audit passes with the skip dropped, through a found cause. Owner ruling 138 a grants the skip meanwhile. A skip alone does not find the cause.

**Colours clear by the tokens.** These figures are computed from `shared/tokens.json`. They are not sampled from rendered pixels. Source: the designer's notes on branch `lane/orphaned-composer-contrast` at `99e1b30` (composer contrast design test).

- "1 card" count: `inkSoft` on `card`, 5.24:1 (floor 4.5:1).
- Ready Save text: `card` on `ink`, 12.17:1 (floor 4.5:1).
- Ready Save fill against the `card` around it: `ink` on `card`, 12.17:1 (floor 3:1).

So the colours are not the likely cause.

**Cause.** The keyboard covers Save, Cancel and "1 card", and the audit judges a covered box on whatever covers it (`audit-contrast-sampling`). A screenshot of a failing local try shows the three under the suggestion bar (iPhone 18 Pro simulator, 2026-11-29 12:25 CST). Save spans y 545 to 589. The flagged suggestion cells span y 546 to 590, and a sibling test in CI run 46242977295 (CI run, measurement-only audits, head 26390562) read the keyboard element from y 590. `keepSaveClear` in `native/Manifest/OrphanedView.swift` is meant to hold the Save row 12 pt above the keys. It missed because the page could not scroll far enough; see Cause (measured) below.

**Route.** A named skip needs an owner grant (decision `audit-skips-measured-flags`). The coordinator sent the question to the owner as waiting-page item 84, which cites that decision. Item 84 closed at 20:18 CST on 2026-11-21, replaced by item 116: a margin above the keyboard, or a named skip on the Save frame. The designer's mockup and its size and frame picks are parked on branch `lane/orphaned-composer-contrast` at `99e1b30`. None of those picks is built, and no Mac runs are spent on them. The "1 card" count has no id, so a skip for it needs one first (designer's notes).

**Status:** fixed on branch `claude/orphaned-save-fix`, closes when its pull request merges and a green audit run follows. Ruling 138 a (owner, 13:22 CST 2026-11-29) kept the audit skipped until a fix keeps Save clear of the keyboard; this fix drops the skip. No owner grant is pending: item 84 closed as replaced by item 116, which the owner answered. Tracked at roadmap step `orphaned-composer-colours`, the roadmap item for this debt. Waiting-page item 116 a, "Build the margin as drawn" (2026-11-21 20:26 to 20:28 CST), is superseded only for its 56 pt size by ruling 123 a, "Accept 12 pt" (2026-11-22 12:27 CST). Its one-move exception stands, and PR 389 (Orphaned composer: 12 pt margin above the keys item 116 a, 12 pt accepted by 123 a) built the 12 pt margin (`no-layout-shift-under-pointer`). This debt stays until a green audit run retires it.

**Cause (measured 2026-12-02, iPhone 18 Pro simulator).** The keys' reported top is the prediction strip's top, y 546, while the keyboard element reads from y 590. Save sat at y 545 to 589, under the strip and not hittable. The gauge asked for a scroll of 90, 90, 61 and 27 pt, and the page moved only 63 pt in all: Save is the page's last row, so the scroll stopped at the page's end. The colours were never the cause.

**Fix.** While the keys are up the composer pads its bottom by the keys' height, so the page can scroll. The Save row carries the 12 pt margin as its own bottom padding. The move is `scrollTo` on the Save row, no longer a relative scroll from a stale offset. Test `testSaveStaysClearOfTheKeyboard` (written by a test-author agent) fails on the old code 0999977e (Save at y 545.3 to 589.3 reaches under the keys' drawn top at y 546, and is not hittable) and passes on this. `testSaveStaysPutWithTheKeysDownAndNoRoomIsLeft` guards the keys-down state: it passes on the old code and on this (after the keys are down, a drag up moves Save 0.0 pt), and fails on a mutant where the padding sticks (a drag up moves Save 166.3 pt). It reads Save after the keys are down, not during the drop, so whether the page jumps as the keys hide is still unmeasured. Runs: iPhone 18 Pro simulator, 2026-12-03 01:00 CST, after the Pro's `AutomaticMinimizationEnabled` keyboard preference was set false (debt `duo-keys-minimize-pref`). `testAccessibilityAuditOrphanedComposerReady` passes and is off the skip list `UI_KNOWN_RED`.

**Accepted cost (coordinator, 2026-12-02 20:44 CST).** The Save row's 12 pt bottom padding applies with the keys down too, so 12 pt of space sits under Save then (design review of PR 431 (Keep the Orphaned composer's Save clear of the keyboard), light only; dark is not shipped, `native/project.yml` sets Light). Padding only while the keys are up moves Save when the keys hide, against invariant `no-layout-shift-under-pointer`, and failed 4 tests in one local run. Whether the page jumps or leaves a band when the keys hide, and the Duo cells, are unmeasured; the keys-down test reads the settled state only.

**Unrelated, found on the way.** `testDraggingTheListHidesTheComposerKeysAndKeepsTheDraft` and `testComposerDraftSurvivesAViewChange` fail locally on the old code too (iPhone 18 Pro simulator, 2026-12-02): the list drag leaves the keys up. They are not on `UI_KNOWN_RED`, and pro-ui-a passed on PR 422 (Fix the standing red iPhone 18 Pro UI tests)'s head in runs 46299423973 (pro-ui-a run on PR 422, passed) and 46299461941 (pro-ui-a run on PR 422, passed), so the cause is likely this Mac's simulator and is unproven. Whether a list drag should hide the keys is waiting-page item 86.

**Every flag it has raised on CI.** Job pro-ui-a:

- run 42653870499 (2026-11-09), both tries: contrast on "1 card" and `orphaned-save`.
- run 46218612856 (head `7bdc0302` (Merge remote-tracking branch 'origin/main' into claude/pro-ui-red-fix-2502e9), merge of main into pro-ui red fix, 2026-11-28): the first try only "Potentially inaccessible text" with no element; the second try contrast on `orphaned-save` and that same text flag.
- run 46227314997 (head `f8b98b8e` (Hold the running head's 10pt floor in points at every text size), running head 10pt floor commit, 2026-11-28), both tries: contrast on "1 card" and `orphaned-save`.
- run 46242977295 (head `26390562`, measurement-only commit, audits on CI, 2026-11-29, with the pixel checks in a call of their own and no test skipped), both tries: contrast on "1 card" and `orphaned-save`. So the fix of debt `tally-audit-contrast-flags` does not clear this one.

Local, 2026-11-29, three tries on the iPhone 18 Pro simulator: one passed. One flagged contrast on "1 card" and `orphaned-save`, and "Element has no description" on the three suggestion cells. One flagged only those three cells.

**Pull request skip list (removed by this fix).** The pro-ui pull request run left out this one test, `OrphanedUITests.testAccessibilityAuditOrphanedComposerReady` (`UI_KNOWN_RED` in the Makefile, applied with `KNOWN_RED=1`). The milestone run and local runs always ran it. Owner, page item 134 d, 2026-11-28 23:48 CST. The coordinator reads that item as covering this test (2026-11-28 23:54 CST, decision `audit-skips-measured-flags`). The coordinator keeps it listed as a real defect (2026-11-29 12:05 CST).

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01 (missed; fix in review).

**Decision:** `orphaned-colours-by-meaning` (Orphaned uses the app's colour meanings).

**Mockup:** `docs/design/orphaned-composer-contrast.html` (page item 84) draws the options that keep Save clear of the keys.
