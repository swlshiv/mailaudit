# The Tally audits flagged contrast that the token pairs clear

**What.** Three Tally audits (masthead on Tally, shell Tally screen, Tally rows) reported "Contrast failed" on text whose token pairs clear 4.5:1. One audit call takes its screenshot when it starts, and its text-size checks then move the screen, so contrast was judged on the old picture. `auditPasses` now makes the pixel checks in a first call of their own (commit `3965f9c4` (Test: the audit's pixel checks run first, in a call of their own), audit pixel-check split test, measurement `audit-contrast-sampling`). CI run 46242977295 (head `26390562`, measurement-only commit, audits on CI, 2026-11-29, with no test skipped) passed all three on their first try.

**Status:** closed by the helper fix, coordinator 2026-11-29. The three audits left the pull request skip list that page item 132 a put them on "until that lane lands" (owner, 2026-11-28 20:32 CST). Kept until a pull request that deletes this file cites a passing run as `Retire-run:`.

**Decision:** `palette-tokens-contrast-floor`.
