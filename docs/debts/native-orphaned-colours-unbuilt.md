# The native Orphaned composer audits flag text with no element

**What.** The native Orphaned view paints from `shared/tokens.json` through `OrphanedPaint`, and a unit test pins the meanings (`orphaned-colours-by-meaning`). Its accessibility audits passed in the full suite at `c596d83` (records: the owner's Sync labels ruling) (2026-10-27 18:50 CDT). An isolated run of 2026-10-27 15:51 CDT, on view and test files that match `c596d83`, failed all three composer audits. The "Contrast failed" flag on the Edit, Discard and Cancel mini buttons is skipped by owner ruling (`audit-skips-measured-flags`).

One finding remains open: an intermittent "Potentially inaccessible text" with no element and a zero frame in both composer audits. It is not classified. It showed in 3 of 5 runs on 2026-10-27 with the field focused by code, and in 0 of 1 with no autofocus.

On 2026-10-28, through `sim-test` on the iPhone 18 Pro simulator, the two composer audits ran 5 times each on main `1796200` (merge of PR #150 (duo-transit-model: past-transit page state), Duo transit model) and on step 4 `dc0e30b` (records: the Tally and Orphaned audit debts are open again, as an) (audit debts reopened record). `testAccessibilityAuditOrphanedComposerAfterTheKeyboardSettles` also ran 5 times on step 4 (it is not on main). Main passed 10 of 10 and step 4 passed 15 of 15, and the finding did not recur.

On 2026-11-09 it showed again on the iPhone 18 Pro hosted runner. In pro-ui-a CI run 42700362453 (pro-ui-a CI run, main b2622dd (Merge pull request #296 from shivinate7/batch/records-cites-37)), on main `b2622dd` (merge of PR #296 (Batch 37: records cites PR 295), records cites) plus test-only lane branches, `testAccessibilityAuditOrphanedComposer` and `testAccessibilityAuditOrphanedComposerAfterTheKeyboardSettles` each reported it on both tries, with the element id and frame nil. Earlier that day, pro-ui-a run 42692198265 (pro-ui-a CI run, earlier on 2026-11-09) on the same base passed both. So it showed in 1 of 2 pro-ui-a runs that day.

The gap closes when its cause is found.

**Status:** open, intermittent, seen again on 2026-11-09 in CI run 42700362453: the composer findings are unclassified and the cause is unfound. Neither tree reproduced them in the 2026-10-28 runs, so the measurement does not tie them to step 4.

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** `orphaned-colours-by-meaning`.
