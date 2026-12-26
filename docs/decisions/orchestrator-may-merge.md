# Each session merges its own pull request

Merge grant: claude-settings `standing-merge-grant`, under the session tiers (`session-tiers`, Merge duties). The owner can withdraw it in chat. A session merges to `main` without asking first. Every other rule still applies.

- Each session merges its own pull request with the claude-settings merge tool, on green checks and a done review. It never asks the owner to merge.
- A lane marks its own pull request ready after its local checks and its review. The merge tool refuses a cloud lane outside claude-settings. Such a lane sends its pull request number and head to a local session, or to the coordinator, triage or consultant, which merges it.
- A pull request merges alone, on its own green run. The owner's Nov 14 ruling (page save 2026-11-14 00:19 CST; record `own-820-c-five-repos` in claude-settings) extends per-lane merge to mailaudit, with q_max, banchi, ios-adblock and joyous. A session may still combine its own pull requests in one integration branch, and then only that pull request goes ready.
- The PR must pass the required check `all-jobs-passed`, which needs every job. A change to a rule, a guard's or check's verdict, or product code needs a fresh reviewer's pass before the merge.
- Any session may merge a Dependabot PR on green CI, through the merge tool (owner, 2026-10-27 12:26; claude-settings `standing-merge-grant`).

**Process-only, orchestrator default, 2026-10-12:** a polish merge (see `ux-house-rules-govern`) keeps the fresh-reviewer pass. The owner's polish grant covers taste, not review.

**Process-only, coordinator's choice, 2026-11-06 17:30 CST:** before a batch goes ready, the session that builds it runs `ste-changed origin/main` and `npm run check:docs` on the batch branch, and drops any pull request that fails. Three of four red batch runs that day were these checks. `npm run check:docs` takes about 309 s (1 run).

That session also runs `npm run check:records`, `npm run check:build`, and two claude-settings checks on the batch branch: silent undo (with `--strict`) and debt close.

A pull request that merges alone needs one local check: a session that deletes a debt file runs the claude-settings debt-close check before it marks the pull request ready, because nothing else here runs it. CI runs the wording, docs, records and build checks, and the merge tool scans for silent undos.

**Holds while:** the owner has not withdrawn the grant, and branch protection on `main` requires `all-jobs-passed` for every PR, admins included.

**No check:** Who merges and what a batch checks first are set by the merge tool and the owner's grants. No repo check reads them.

## See also

- `main-moves-only-by-pr` — the protection this grant works inside.
