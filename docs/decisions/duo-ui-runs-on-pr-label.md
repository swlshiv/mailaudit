# The Duo UI tests start by label or dispatch, and the Pro ones by label

The workflow `.github/workflows/duo-ui.yml` runs the UI tests that need a simulator the milestone run does not cover, on GitHub's `xcode-27` runner. On a pull request the Duo tests start only with the label `duo-ui`.

**Status:** ruled. Owner, 2026-12-24 16:04 CST: "ok u have my permission to loosen it up then have it bend to ours". It answered that mailaudit "tests its iPhone Duo screens more often than the shared rule asks: on each ready pull request that touches the app, where the shared rule waits for a milestone." It replaces, for when they run, his choice of 2026-11-08 15:23 CST on page item 54 ("Build a CI path for the Duo tests"). It does not change the hosted Mac path, the split over eight jobs or which tests exist. The shared rule is claude-settings decision `swift-tests-at-milestones`. The workflow's shape is a coordinator pick, 2026-11-08 (the parent session of lane `duo-ci-path`), reversible and process-only.

**Holds while:** this repo stays public, so hosted macOS minutes cost nothing. The shared reusable macOS workflow in claude-settings does not exist yet. When it lands, these jobs move to it.

Kind: build

Plan: docs/decisions/duo-ui-runs-on-pr-label.md#what-runs (native)

Plan: docs/decisions/duo-ui-runs-on-pr-label.md#gate (native)

## What runs

- `duo-ui` runs the Duo classes on an iPhone Duo simulator. The list is `DUO_UI_TESTS` in the Makefile. Each job folds the simulator with `hinge`, a simulator-folding tool pinned at commit `afb8f0bd` (hinge pin commit). It runs a flat pass, then a closed pass, then the laptop and held-tall passes. The closed pass runs the methods in `DUO_CLOSED_TESTS`. The stacked passes run the methods in `DUO_STACKED_TESTS`, and are skipped while that list is empty.
- `duo-ui` is a matrix of eight jobs (owner, 2026-12-23 13:53 CST, lane `duo-ui-split`). Job `n` runs every eighth test of the sorted list of all Duo test methods, which the Makefile reads from the sources, so a new test needs no list edit. `test/duo-ui-wiring.test.mjs` fails on a test in no job or in two, and on a job with no test. Eight jobs do not queue: the organization's plan allows 50 macOS jobs at once (GitHub's limits page, read 2026-12-23), and 25 ran at once that day.
- `pro-ui-a`, `pro-ui-b`, `pro-ui-c` and `pro-ui-d` run `make ui-a`, `make ui-b1`, `make ui-b2` and `make ui-b3` on an iPhone 18 Pro simulator. Together they cover the classes `milestone-runs-full-suite` runs, without the Duo classes. `ui-b1` runs PackageBulk, PackageCard and PackagesShell. `ui-b2` runs PackageStamp. `ui-b3` runs every other class that is not in A or Duo. `make ui-b` still runs all of B for milestone. Here all four run with `KNOWN_RED=1`, which skips the tests in `UI_KNOWN_RED`: the armed Remove audit (page item 133 a, debt `native-armed-audit-misses-ask`) and the ready Orphaned composer audit (page item 134 d as the coordinator reads it, debt `orphaned-composer-contrast`).
- `ci-done` runs after the five jobs. A red run posts one comment on the pull request. The comment wakes the session that watches the pull request (claude-settings rule `git-ci-done-comment-wakes`).
- Each job builds once with `make app-build`. The tests then run without a build step.
- No job and no step sets a time cap. Each `run:` step stops on a hang (claude-settings decision `hang-stop`; owner, 2026-12-13 23:30 CST). The split jobs took 927 to 2365 s (16 jobs, run 51467170623, duo-ui run of 16 split jobs, attempts 1 and 2). PackageStamp alone took 22 to 35 or more minutes and PackageBulk 15 to 17. Before the split, the one duo-ui job took 43.5 min (run 42625642858, duo-ui run, head 8e65045 (Note three duo-ui findings from lane armed-discard-clock), passed), 58.0 min (run 42643271925, duo-ui run, head deee862 (Notes: the first DuoHandUITests case times out cold in CI), failed), and was cancelled over 60 min (run 42653789986, duo-ui run cancelled after 60 min). A passing run took 77 min, 62 of them in the flat pass (run 48544529391, passing duo-ui run, 77 min). Another run was cut at the old 90-minute cap with its flat pass at 80 min, 71 of 73 flat cases passed and one UI query hang cost 353 s (run 48690808126, duo-ui run, flat pass at 80 min). The merge deadline in `.github/stamp.json` is 360 min, which equals GitHub's limit for a hosted job. The Pro jobs are already sharded: in run 43780159138 (pro-ui-b run, sharded jobs) `pro-ui-b` took about 36 min, `pro-ui-c` about 52 min and `pro-ui-d` about 43 min. Two split jobs have stuck with no log, see debt `duo-ui-job-hang-unexplained`.

## Start the Duo tests

- On a pull request, add the label `duo-ui`. A change to a Duo screen adds it (`.claude/rules/native.md`).
- By hand, run `gh workflow run duo-ui.yml --ref <branch>`. A dispatch starts the Duo jobs only. GitHub takes it only once the `workflow_dispatch` trigger is on `main`.
- The milestone run starts no Duo test. To cover a milestone, dispatch both: `gh workflow run milestone.yml --ref main`, under the rule in `milestone-runs-full-suite`, and `gh workflow run duo-ui.yml --ref main`.
- The automatic milestone dispatch is off and has never run on `main`. Until it is on, only the label or a hand dispatch starts the Duo tests. `scripts/milestone-due.mjs` dispatches `milestone.yml` alone. So one condition of the pull request that switches it on is that it dispatches both workflows. `milestone-proof` reads `milestone.yml` only.
- A red Duo run on `main` makes `main` read red, and the nightly CI alarm opens an issue. The merge tool still merges onto a red `main` (claude-settings decision `no-merge-onto-red-main`), and the red becomes the top lane. A cancelled run on `main` with no red job can read UNKNOWN, which refuses merges. The suite has a known flake, debt `duo-hand-first-case-timeout`.

## Trigger

- `pull_request`, with the types `opened`, `synchronize`, `reopened`, `ready_for_review` and `labeled`, and `workflow_dispatch`.
- Never `push` or `schedule`, and never the pull-request-target trigger, which runs with the base repo's secrets. The workflow reads no secrets.
- A newer push to the same pull request cancels the older push run. A label event is in its own group by run id: it cancels no run, and no run cancels it. So its run goes on beside the first one, on free runners. Every run runs each job that the pull request's labels call for, so no job is lost. A dispatch is also in its own group by run id. A label event that ran only the newly labelled job could pass while an earlier run on the same head was red, and the merge tool judges the newest run. So any label added to a pull request that touches these paths, even an unrelated one, starts the whole job again.
- A dispatch on `main` is a `main` run, which the merge tool and the CI alarm judge.

## Gate

- The trigger's paths filter: `native/**`, `Makefile`, `shared/**`, `.github/workflows/duo-ui.yml` and `scripts/ci-sim.sh`. A pull request that touches none of them starts no run.
- `duo-ui` runs on a pull request that carries the label `duo-ui`, draft or ready, and on a dispatch. A ready pull request with no label starts no Duo job.
- The `app-build` job in `checks.yml` still compiles the app on each ready pull request that changes native code, see `native-ci-on-hosted-macos`.
- The four Pro jobs run only when the pull request carries the label `pro-ui`. A draft runs them too.
- The Pro jobs need a label. The non-Duo suite has known reds, named in `milestone-runs-full-suite`. An automatic run would turn every native pull request red.

## Departs from `ci-skips-draft-prs`

- That decision skips drafts in every job of `checks.yml`. This workflow is another file. A labelled draft runs its jobs on purpose.
- A lane needs a run of the Duo classes while its pull request stays a draft. GitHub refuses to merge a draft (GitHub docs, not measured here). So a draft run is evidence, not a merge check.

## Outside the rollup

- `all-jobs-passed` does not need these jobs. Joining it needs an edit to `checks.yml`, which another lane owns.
- The milestone proof stayed out of the rollup until it had green runs (`milestone-runs-full-suite`). These jobs follow that order.
- The merge tool counts every check on a pull request, required or not. A red run here still blocks its own pull request.

## Guards

- False-green guard: each pass reads the executed count from its result bundle. The step fails unless the count equals the count `duo-counts` scans from the Swift sources. Each pass of a `duo-ui` job expects the number of ids that job selects for it. A skipped Duo test fails the pass. The Pro jobs check only that at least one test ran.
- Retries: each test runs up to two attempts. A test that needed a second attempt is listed in the step summary with its attempts. A pass on retry is green.
- Screenshots: the export step writes each bundle's attachments into the job's out folder, which the job makes at run time. The pose step writes `simctl io` captures of the outer and inner display for each pose into its pose subfolder. Each job uploads that folder as an artifact, `duo-ui-<n>` for Duo job `n`.
- Each Duo test keeps one `.keepAlways` screenshot of the app window: `DuoShot` in DuoWindowSupport.swift, called from each Duo class's tearDown. It does not depend on `keepShot`, which stays off unless `DUO_SHOTS` is set. XCTest window shots may come back black on the Duo simulator; the exported images show whether they do.

## Not built

- No debt closes here. The Duo debts that wait for a CI path close on a green `duo-ui` run, cited in that debt. No check asks for the label on a change to a Duo screen. A check would have to see a changed Duo screen file and a missing `duo-ui` label on the same pull request. Pinned in part: test/duo-ui-wiring.test.mjs checks that the gate runs on the label, not that the label is present on a Duo change.

## Runs so far

- Run 42549989429 (duo-ui run, head 6a59dd5 (test: pass only the test name to DuoShot.keep, for Swift 6 isolation), 2026-11-08), head 6a59dd5 (DuoShot.keep test-name fix), 2026-11-08: Xcode 27.1, Duo runtime iOS-27-2-iPhone19-4 (the owner's Duo runs iOS 27.1). The job ran 35 min after 12 min queued: build 1 min, simulator boot 4 min, flat pass 26 min, closed pass under 1 min. Closed 2 of 2 green; flat 37 of 39 green on the first attempt. One sample, so the time is not a cap basis.
- Flaky timing: `testMatchRowClearsTheKeysUnderAReleasedBox` timed out on a UI query (201 s) on its first attempt and passed on retry. A pass on retry is never a debt citation (coordinator, 2026-11-08 21:05 CST).
- `testFlatPackagesLastRowClearsTheBar` failed both attempts. The cause was its movement measure on a lazy list, not the app: the measure now follows one row that exists before the first drag.
- Run 42561443103 (duo-ui run, flat tally case failed): `testFlatTallyLastRowClearsTheBar` failed from the scroll helper's `isHittable`; fixed at 3a4863d (scrollToEnd frame test). The refund test failed on a host I/O stall (the spindump shows accessibility writes blocked in the kernel). Armed discard went over its 3.5 s budget on a slow runner.
- Run 42577148982 (duo-ui run, head 3a4863d, green), head 3a4863d, 2026-11-09: green. Flat 39 of 39 and closed 2 of 2 passed. The job ran 44 min after 14 min queued; the flat pass took 35 min.
- `testFailedLineCheckInShowsInHand` timed out on a UI query at 311 s on its first attempt in run 42577148982 and passed on retry. A pass on retry is not a first-attempt pass.

## Unmeasured

- The hosted time of the Duo passes beyond the two runs measured here: CI runs 42549989429 and 42577148982. Debt `native-job-hosted-time-unmeasured` covers the hosted time of the UI tests.
- An all-skipped run of this file, on a pull request with neither label. By a read of the run judge in claude-settings at 84eae56e (claude-settings run judge commit), not a measured merge, it is red only when every run of the head skipped. The `checks.yml` run of a ready pull request does not skip.

## Unproven

- One run of this workflow has passed (42577148982, head 3a4863d). Until more do, a green check proves only its wiring (the rule `verification-green-proves-only-its-fixtures`).
