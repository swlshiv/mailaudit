# The ready Orphaned composer fails contrast on its card count and its Save

**What.** `testAccessibilityAuditOrphanedComposerReady` (the ready composer's contrast audit) failed "Contrast failed" on 2 of 2 tries in duo-ui run 42653870499, job pro-ui-a, on main `9bafcad` plus one Makefile comment line (2026-11-09). It flags two elements: the "1 card" text, which has no id, and the ready Save envelope button (`orphaned-save`). The audit skips contrast on disabled elements by owner ruling (`inactiveContrast`, decision `audit-skips-measured-flags`, the owner's ruling on named audit skips). Save is disabled in the not-ready states, so their passes say nothing about Save. The ready state is audited in full. The Cancel, Edit and Discard buttons have a named skip, and these two elements have no such ruling. Debt `native-orphaned-colours-unbuilt` covers a different finding: text with no element, which comes and goes. The gap closes when Save stays clear of the keys and the ready audit passes on every run. A skip does not uncover a covered control.

**Colours clear by the tokens.** These figures are computed from `shared/tokens.json`. They are not sampled from rendered pixels. Source: the designer's notes on branch `lane/orphaned-composer-contrast` at `99e1b30`.

- "1 card" count: `inkSoft` on `card`, 5.24:1 (floor 4.5:1).
- Ready Save text: `card` on `ink`, 12.17:1 (floor 4.5:1).
- Ready Save fill against the `card` around it: `ink` on `card`, 12.17:1 (floor 3:1).

So the colours are not the likely cause.

**Cause.** The keyboard covers the elements. On 2026-11-29, on the iPhone 18 Pro simulator, screenshots of the failing screen showed Save, Cancel and "1 card" under the keys. The audit judges a covered box on whatever covers it (`audit-contrast-sampling`). `keepSaveClear` in `native/Manifest/OrphanedView.swift` is meant to hold the Save row 12 pt above the keys. Why it misses is unmeasured. Running contrast in a call of its own does not clear this flag: CI failed 2 of 2 (run 46242977295). One local run passed.

**Route.** A named skip needs an owner grant (decision `audit-skips-measured-flags`). The coordinator sent the question to the owner as waiting-page item 84, which cites that decision. Item 84 closed at 20:18 CST on 2026-11-21, replaced by item 116: a margin above the keyboard, or a named skip on the Save frame. The designer's mockup and its size and frame picks are parked on branch `lane/orphaned-composer-contrast` at `99e1b30`. None of those picks is built, and no Mac runs are spent on them. The "1 card" count has no id, so a skip for it needs one first (designer's notes).

**Status:** open. The test stays red under this debt, by coordinator ruling (2026-11-09 12:01 CST). No owner grant is pending: item 84 closed as replaced by item 116, which the owner answered. Tracked at roadmap step `orphaned-composer-colours`, the roadmap item for this debt. Waiting-page item 116 a, "Build the margin as drawn" (2026-11-21 20:26 to 20:28 CST), is superseded only for its 56 pt size by ruling 123 a, "Accept 12 pt" (2026-11-22 12:27 CST). Its one-move exception stands, and PR 389 built the 12 pt margin (`no-layout-shift-under-pointer`). This debt stays until a green audit run retires it.

**Every flag it has raised on CI.** Job pro-ui-a:

- run 42653870499 (2026-11-09), both tries: contrast on "1 card" and `orphaned-save`.
- run 46218612856 (head `7bdc0302`, 2026-11-28): the first try only "Potentially inaccessible text" with no element; the second try contrast on `orphaned-save` and that same text flag.
- run 46227314997 (head `f8b98b8e`, 2026-11-28), both tries: contrast on "1 card" and `orphaned-save`.
- run 46242977295 (head `26390562`, 2026-11-29, two audit calls), both tries: contrast on "1 card" and `orphaned-save`.

**Pull request skip list.** The pro-ui pull request run leaves out this one test, `OrphanedUITests.testAccessibilityAuditOrphanedComposerReady` (`UI_KNOWN_RED` in the Makefile, applied with `KNOWN_RED=1`). The milestone run and local runs still run it. Owner, page item 134 d, 2026-11-28 23:48 CST (decision `audit-skips-measured-flags`).

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** `orphaned-colours-by-meaning` (Orphaned uses the app's colour meanings).
