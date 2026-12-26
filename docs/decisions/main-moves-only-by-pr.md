# Main moves only by pull request

Every change reaches `main` through a pull request that passes the required `all-jobs-passed` check. That job needs every other check job, `suite` among them (owner ruling, 2026-10-30 15:03 CDT). Branch protection enforces this for admins too (`enforce_admins`), so the owner cannot push past it either. Before this ruling, 17 of the last 20 commits on `main` were direct pushes, and none of them ran `suite` first. `npm run deploy` already opens a pull request, so deploys need no exception. The owner ruled this on 2026-10-10.

A merge queue sits on `main` (owner, 2026-12-22 15:06 CST: "all repos are to get merge queues yes"). GitHub tests each queued pull request on top of `main` and merges it when `all-jobs-passed` is green on that combined tree. The queue is ruleset 30304656 (merge-queue ruleset), `main-merge-queue`, with the settings of claude-settings ruleset 29362865 (claude-settings ruleset). It is separate from branch protection, so turning it off leaves the protection in place: `gh api -X PUT repos/swlshiv/mailaudit/rulesets/30304656 -f enforcement=disabled`.

**Holds while:** branch protection on `main` requires the `all-jobs-passed` check and applies to admins, and ruleset 30304656 is active. `npm run deploy` opens its pull request with `gh pr create`.

**No check:** GitHub's branch ruleset refuses a direct push to main. No repo test reads the ruleset; the compliance probe reads it only when run.

## See also

- `build-and-deploy` — the deploy script that opens the pull request.
- `ci-filters-guarantee-no-rebuild` — what `suite` runs on.
