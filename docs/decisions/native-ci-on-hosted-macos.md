# The native job runs on a hosted macOS runner

**Status:** ruled. The owner accepted this on 2026-10-11 with the plan. Owner ruling, 2026-11-08 16:50 CST: native work runs in hosted macOS CI. Owner ruling, 2026-11-22 about 17:45 CST, given in chat: native UI tests may also run locally on this Mac through the shared `sim-test` (`~/.claude/bin/sim-test`), which takes and gives the shared simulator lease (`~/.claude/bin/sim-lease`). A local run is proof before a PR's own hosted run. It supersedes the 2026-11-08 words "the only place" and "with no Mac simulators". `sim-test` takes the shared lock, and the lease only when it boots a device itself; `one-simulator-per-mac` holds the boot rules. Hosted macOS CI stays the required check (`all-jobs-passed`). Lane C1 (the native CI job) landed the job in PR #76 (native CI job, C1). The `all-jobs-passed` rollup needs it, so it is required, see Required check. Its unmeasured facts are debts, see Unmeasured: `native-runner-image-unverified`, `native-runner-keychain-unverified` and `native-job-hosted-time-unmeasured`.

The native job in `.github/workflows/checks.yml` runs the Swift package tests on a hosted macOS runner, and the `app-build` job compiles the app. Degen's self-hosted runner is not copied. Native builds, simulator and UI tests, and screenshots run in macOS CI jobs, see Still open.

**Holds while:** this repo is public on GitHub, so hosted macOS minutes cost nothing.

Kind: build

Plan: docs/decisions/native-ci-on-hosted-macos.md#still-open (native)

## The job

- The job is named native. With work, it runs on `macos-26`. No job and no step sets a time cap. Each `run:` step stops on a hang (claude-settings decision `hang-stop`; owner, 2026-12-13 23:30 CST).
- It uses the same concurrency group pattern as the screens job: one group per sha on main, and cancel on a PR ref.
- It has `needs: [suite, scope]`. The suite runs first on Ubuntu, and it runs `check:rules` and `check:golden`. A red suite skips the job; the rollup is red then anyway.
- The job skips draft PRs, as every job does, see `ci-skips-draft-prs`. `ready_for_review` starts a new run when a draft is marked ready.
- The job has work unless scope says `false`. So it has work when a PR changes native code, on nightly and dispatch runs, when the diff or the native path pattern cannot be read, and when scope fails or gives no output (fail safe). A push to main gives neither the native nor the screens job work: the PR's run already tested that merge tree (`orchestrator-may-merge`), and the push runs held the shared macOS slots ahead of PR runs (runs 42565350080, push run that held macOS slots and 42570138966, push run that held macOS slots, 2026-11-09). With no work, the job still runs and passes, so the rollup reads it as success, not skipped. It runs on `ubuntu-latest` and skips its steps. With work, it runs on `macos-26`. One condition picks the runner and gates the steps.
- Steps, in order: print the Xcode and Swift versions, then ST.
- ST means `swift test --package-path native/ManifestKit`, see `native-build-lanes`.
- The paths filter for native and shared files is in `ci-filters-guarantee-no-rebuild`.

## The app build

- The job is named `app-build`. With work, it runs on `xcode-27`, the hosted image that holds the iOS 27.1 SDK.
- It has the needs, draft guard, scope and concurrency pattern of the native job. So it has work when the native job has work. A draft and a docs-only change start no Mac for it.
- It installs the pinned xcodegen and runs `make app-build`, which compiles the app and its tests for a generic iOS Simulator. It boots no simulator and runs no test.

## Measured times

The job times of four full runs, from `gh api repos/swlshiv/mailaudit/actions/runs/<id>/jobs`. Each figure is the job's own run time in seconds.

| Run | Event | scope | native | app-build |
| --- | --- | --- | --- | --- |
| 51781040692 | pull request, ready | 9 | 117 | 110 |
| 51777809935 | pull request, ready | 8 | 135 | 85 |
| 51782227175 | merge queue | 7 | 86 | 114 |
| 51902316363 | nightly (schedule) | 12 | 118 | 128 |

The longer of the two jobs changes with the event. `native` is longer on the two ready runs. `app-build` is longer on the merge queue and nightly runs.

Neither job is split. Each one is one command: `native` runs the Swift package tests, and `app-build` runs `make app-build`. Both wait for `suite` (`needs: [suite, scope]`). A split of one command adds a second macOS runner start to each run and no less work. Draft runs skip both jobs (`ci-skips-draft-prs`).

## Required check

Owner ruling, 2026-10-30 15:03 CDT: branch protection requires one check, `all-jobs-passed`, and that job needs every job. The native and `app-build` jobs are among them, so a red run of either blocks a merge. This replaces the 2026-10-12 ruling that kept native not required. The 2026-10-11 ruling still holds: the scope job and the nightly run decide whether the job has work.

## Cost

- The real costs are queue time and wall time. The estimate for the full job is 8 to 15 minutes a run. It is unmeasured. Debt: `native-job-hosted-time-unmeasured`.
- The last screens job took 37 seconds (run 38169582645, last screens job, 37 seconds).
- Measured on 2026-10-12, on this Mac and not a hosted runner (Xcode 27.0, an iPhone 17 simulator on iOS 27.0): `build-for-testing` took 26 s. The N5 UI tests took 139 s wall and 78.6 s in XCTest. Five tests ran: 4 passed, 1 skipped (the 760pt case), 0 failed.
- If the repo goes private, GitHub bills macOS minutes at a multiple of Linux minutes. The rate was not checked. See `ledger-private-source-public`.

## Rejected

Degen's self-hosted runner. On a public repo, a fork PR would run on the owner's Mac.

## Unmeasured

- Whether the runner image has Xcode 27 and xcodegen. If it lacks xcodegen, the job installs a pinned version. Debt: `native-runner-image-unverified`.
- Whether the runner keychain is unlocked. The key store tests use their own service name, see `native-key-via-url-scheme`. Debt: `native-runner-keychain-unverified`.
- The hosted-runner time of the UI tests. The 139 s figure in Cost is local. Debt: `native-job-hosted-time-unmeasured`.

## Still open

- No ready pull request runs a UI test with no label. The UI tests run in other workflows: the Duo classes by label or dispatch in `duo-ui-runs-on-pr-label`, the other classes at milestones in `milestone-runs-full-suite`. Debt: `native-ui-tests-not-in-ci`.
- Owner ruling, 2026-11-08 16:50 CST: native UI tests and screenshots run in macOS CI jobs. Owner ruling, 2026-11-22 about 17:45 CST, allows a local run through `sim-test` as proof, see Status. Debt: `native-ui-tests-not-in-ci`.
- Home measured a hosted route for the Duo: the xcode-27 macOS runner image has the iPhone Duo device type, and `hinge` works there (run 42522664456, run that showed hinge works on the hosted runner and PR 588 in the home repo). `duo-ui-runs-on-pr-label` builds that route.

## See also

- `screens-checked-headless-in-ci` — the other macOS job. The native UI test (`native/ManifestUITests/PackagesShellUITests.swift`) is not in this job yet, see Still open.
- `ci-filters-guarantee-no-rebuild` — the trigger filters that the new job must respect.
- `ledger-private-source-public` — why the repo is public.
