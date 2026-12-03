# The ready Orphaned composer fails contrast on its card count and its Save

**What.** `testAccessibilityAuditOrphanedComposerReady` (the ready composer's contrast audit) failed "Contrast failed" on 2 of 2 tries in duo-ui run 42653870499, job pro-ui-a, on main `9bafcad` plus one Makefile comment line (2026-11-09). It flags two elements: the "1 card" text, which has no id, and the ready Save envelope button (`orphaned-save`). The audit skips contrast on disabled elements by owner ruling (`inactiveContrast`, decision `audit-skips-measured-flags`, the owner's ruling on named audit skips). Save is disabled in the not-ready states, so their passes say nothing about Save. The ready state is audited in full. The Cancel, Edit and Discard buttons have a named skip, and these two elements have no such ruling. Debt `native-orphaned-colours-unbuilt` covers a different finding: text with no element, which comes and goes. The gap closes when Save stays clear of the keyboard and the ready audit passes on every run. A skip leaves the control covered.

**Colours clear by the tokens.** These figures are computed from `shared/tokens.json`. They are not sampled from rendered pixels. Source: the designer's notes on branch `lane/orphaned-composer-contrast` at `99e1b30`.

- "1 card" count: `inkSoft` on `card`, 5.24:1 (floor 4.5:1).
- Ready Save text: `card` on `ink`, 12.17:1 (floor 4.5:1).
- Ready Save fill against the `card` around it: `ink` on `card`, 12.17:1 (floor 3:1).

So the colours are not the likely cause.

**Cause.** The keyboard covers Save, Cancel and "1 card", and the audit judges a covered box on whatever covers it (`audit-contrast-sampling`). A screenshot of a failing local try shows the three under the suggestion bar (iPhone 18 Pro simulator, 2026-11-29 12:25 CST). Save spans y 545 to 589. The flagged suggestion cells span y 546 to 590, and a sibling test in CI run 46242977295 read the keyboard element from y 590. `keepSaveClear` in `native/Manifest/OrphanedView.swift` is meant to hold the Save row 12 pt above the keys. It missed because the page could not scroll far enough; see Cause (measured) below.

**Route.** A named skip needs an owner grant (decision `audit-skips-measured-flags`). The coordinator sent the question to the owner as waiting-page item 84, which cites that decision. Item 84 closed at 20:18 CST on 2026-11-21, replaced by item 116: a margin above the keyboard, or a named skip on the Save frame. The designer's mockup and its size and frame picks are parked on branch `lane/orphaned-composer-contrast` at `99e1b30`. None of those picks is built, and no Mac runs are spent on them. The "1 card" count has no id, so a skip for it needs one first (designer's notes).

**Status:** fixed on branch `claude/orphaned-save-fix`, closes when its pull request merges and a green audit run follows. Ruling 138 a (owner, 13:22 CST 2026-11-29) kept the audit skipped until a fix keeps Save clear of the keyboard; this fix drops the skip.

**Cause (measured 2026-12-02, iPhone 18 Pro simulator).** The keys' reported top is the prediction strip's top, y 546, while the keyboard element reads from y 590. Save sat at y 545 to 589, under the strip and not hittable. The gauge asked for a scroll of 90, 90, 61 and 27 pt, and the page moved only 63 pt in all: Save is the page's last row, so the scroll stopped at the page's end. The colours were never the cause.

**Fix.** While the keys are up the composer pads its bottom by the keys' height, so the page can scroll. The Save row carries the 12 pt margin as its own bottom padding. The move is `scrollTo` on the Save row, no longer a relative scroll from a stale offset. Test `testSaveStaysClearOfTheKeyboard` fails on the old code (Save not hittable at y 545 to 589, keys from 590) and passes on this. `testAccessibilityAuditOrphanedComposerReady` passes and is off the skip list `UI_KNOWN_RED`.

**Accepted cost (coordinator, 2026-12-02 20:44 CST).** The Save row's 12 pt bottom padding applies with the keys down too, so 12 pt of space sits under Save then (design review of PR 431, light only; dark is not shipped, `native/project.yml` sets Light). Padding only while the keys are up moves Save when the keys hide, against invariant `no-layout-shift-under-pointer`, and failed 4 tests in one local run. Whether the page jumps or leaves a band when the keys hide, and the Duo cells, are unmeasured; a keys-down test is queued.

**Unrelated, found on the way.** `testDraggingTheListHidesTheComposerKeysAndKeepsTheDraft` and `testComposerDraftSurvivesAViewChange` fail locally on the old code too (iPhone 18 Pro simulator, 2026-12-02): the list drag leaves the keys up. They are not on `UI_KNOWN_RED`, and pro-ui-a passed on PR 422's head in runs 46299423973 and 46299461941, so the cause is likely this Mac's simulator and is unproven. Whether a list drag should hide the keys is waiting-page item 86.

**Every flag it has raised on CI.** Job pro-ui-a:

- run 42653870499 (2026-11-09), both tries: contrast on "1 card" and `orphaned-save`.
- run 46218612856 (head `7bdc0302`, 2026-11-28): the first try only "Potentially inaccessible text" with no element; the second try contrast on `orphaned-save` and that same text flag.
- run 46227314997 (head `f8b98b8e`, 2026-11-28), both tries: contrast on "1 card" and `orphaned-save`.
- run 46242977295 (head `26390562`, 2026-11-29, with the pixel checks in a call of their own and no test skipped), both tries: contrast on "1 card" and `orphaned-save`. So the fix of debt `tally-audit-contrast-flags` does not clear this one.

Local, 2026-11-29, three tries on the iPhone 18 Pro simulator: one passed. One flagged contrast on "1 card" and `orphaned-save`, and "Element has no description" on the three suggestion cells. One flagged only those three cells.

**Pull request skip list (removed by this fix).** The pro-ui pull request run left out this one test, `OrphanedUITests.testAccessibilityAuditOrphanedComposerReady` (`UI_KNOWN_RED` in the Makefile, applied with `KNOWN_RED=1`). The milestone run and local runs always ran it. Owner, page item 134 d, 2026-11-28 23:48 CST. The coordinator reads that item as covering this test (2026-11-28 23:54 CST, decision `audit-skips-measured-flags`). The coordinator keeps it listed as a real defect (2026-11-29 12:05 CST).

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01 (missed; fix in review).

**Decision:** `orphaned-colours-by-meaning` (Orphaned uses the app's colour meanings).
