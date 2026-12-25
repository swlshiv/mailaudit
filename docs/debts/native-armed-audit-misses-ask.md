# The native armed stamp audit cannot see the ask

**What.** `PackageStampUITests.testAccessibilityAuditStampRemoveArmed` audits the editor with Remove armed. The audit runs about 4.9 s and ends about 8 s after arming, and the ask lapses after 4 s (`stamp-band-opens-the-editor`). The test now launches with a 30 s lapse, so the ask outlasts the audit; the findings below were read at 4 s and are unmeasured at 30 s. At the real 4 s, a version that asserts the ask still exists afterwards can never pass. It is parked on `archive/step6-armed-audit-live` with a shared audit helper edit whose net safety value scored zero. Since the ask hangs below the row, over the first item line, the armed audit also flags contrast on that line ("×2 · Test Set · Near Mint", y 444) and a contrast finding with no element. The run before the move had neither (2026-10-29, 1 of 1). The gap closes when one test reads the live ask once, inside the lapse, and checks its label, enabled state and 44pt frames.

**With contrast in a call of its own** (`audit-contrast-sampling`), 2026-11-29. One local run on the iPhone 18 Pro simulator raised one contrast finding with no element, after the ask lapsed during the call. CI run 46242977295 (CI run, measurement-only audits, head 26390562) ran this test twice: one try failed because the ask did not come up, and one passed. One pass does not show that the audit read the ask.

**Status:** open, 2026-10-29.

**Ruling.** Page item 133, option a, owner 2026-11-28 21:53 CST: leave `PackageStampUITests.testAccessibilityAuditStampRemoveArmed` out of the pro-ui pull request run only. The Makefile list `UI_KNOWN_RED` names it and `KNOWN_RED=1` applies it. The milestone workflow and local runs still run it. The grant covers that one test only. This is a named list outside the audit, not an audit skip, and it does not close this debt. In CI run 46218612856 (head `7bdc0302` (merge of main into pro-ui red fix), 2026-11-28, 2 tries) the ask was found 2.0 and 1.8 s after the Remove tap, and the audit started at 3.1 and 2.9 s and ended at 8.6 and 8.9 s. The audit call alone took 5.5 and 6.0 s, longer than the 4 s lapse.

**Decision:** `stamp-band-opens-the-editor`.
