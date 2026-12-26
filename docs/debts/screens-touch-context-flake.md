# The screens check fails the touch context now and then

**What.** The nightly run 41194669903 (2026-10-31, head `69f216f` (Merge pull request #172 from shivinate7/all-jobs-passed), merge of PR #172 (CI: one required check, the all-jobs-passed rollup), all-jobs-passed) failed the `screens` job: 8 of 117 checks said "touch context does not match (pointer: coarse)". The next nightly run 41303596315 (next nightly run, passed), on the same head, passed. It came back on 2026-11-09: the batch run 42553388642 (batch run for PR 257 (Batch orders-ext-22: Worker POST /orders and the Chrome extension PR 243)) for PR 257 (head `85d2205` (Merge origin/batch/orders-ext-22 records page), merge of orders batch, records page, macos-26 runner), attempt 1, failed 2 of 135 checks the same way (grid 375px touch, Envelope composer open, Sync panel open), and attempt 2 passed. The touch contexts open with `hasTouch` and `isMobile` in `openSeeded` in `test/screens.mjs`. The cause is unknown. A media query read before the context settles is suspected, and is not measured. The gap closes when the cause is found and fixed, or when repeated runs show it does not come back. It has now come back once.

**Status:** open, cause unknown. Seen twice: 2026-10-31 and 2026-11-09.

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** `screens-checked-headless-in-ci`.
