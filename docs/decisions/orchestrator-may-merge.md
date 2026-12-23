# Each session merges its own pull request

Merge grant: claude-settings `standing-merge-grant`, under the session tiers (`session-tiers`, Merge duties). The owner can withdraw it in chat. A session merges to `main` without asking first. Every other rule still applies.

- Each session merges its own pull request with the claude-settings merge tool, on green checks and a done review. It never asks the owner to merge.
- A lane marks its own pull request ready after its local checks and its review. The merge tool refuses a cloud lane outside claude-settings. Such a lane sends its pull request number and head to a local session, or to the coordinator, triage or consultant, which merges it.
- A pull request merges alone, on its own green run. The owner's Nov 14 ruling (page save 2026-11-14 00:19 CST; record `own-820-c-five-repos` in claude-settings) extends per-lane merge to mailaudit, with q_max, banchi, ios-adblock and joyous. A session may still combine its own pull requests in one integration branch, and then only that pull request goes ready.
- The PR must pass the required check `all-jobs-passed`, which needs every job. A change to a rule, a guard's or check's verdict, or product code needs a fresh reviewer's pass before the merge.
- A Dependabot PR may merge on green CI through the merge tool (owner, 2026-10-27 12:26).

**Process-only, orchestrator default, 2026-10-12:** a polish merge (see `ux-house-rules-govern`) keeps the fresh-reviewer pass. The owner's polish grant covers taste, not review.

**Process-only, coordinator's choice, 2026-11-06 17:30 CST:** before a batch goes ready, the session that builds it runs the checks on the batch branch and drops any pull request that fails. Three of four red batch runs that day were two of these checks. The six are `ste-changed origin/main`, `npm run check:docs` (about 309 s, 1 run), `npm run check:records`, `npm run check:build`, and `check_silent_undo --strict` and `check_debt_retire` from claude-settings `lint/`. A pull request that merges alone needs no such local run: CI runs the wording, docs, records and build checks once it is ready, and the merge tool runs the silent-undo and debt-close checks.

The coordinator's temporary merge permission of 2026-11-15 13:40 CST ("for now your're just allowed to merge in mailaudit repo though ill give my verbal approval for whateveer or grant an override") is over. It stood in while the batch runner's merge command was blocked. The batch runner role ended with claude-settings ruling `own-eliminate-batch-runner` (2026-12-22 15:04 CST), and any session may now merge.

**Holds while:** the owner has not withdrawn the grant or named another session, and branch protection on `main` requires `all-jobs-passed` for every PR, admins included.

## See also

- `main-moves-only-by-pr` — the protection this grant works inside.
