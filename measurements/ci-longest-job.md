# The CI job that ends last, by run kind

**Status:** measured 2026-12-28 from the job times of finished runs on `main` and on pull requests.

The last job of a run differs by run kind. The rollup `all-jobs-passed` and the comment job `ci-done` only wait, so they are left out.

| Run kind | Job that ends last | Seconds from the run's creation | Runs |
|---|---|---|---|
| Draft | `touched`, the one job of `lane-touched-tests` | about 250 with an app test, about 20 without | 52254838434 (draft run with an app test), 52247991078 (draft run without one) |
| Ready pull request | `native` or a `screens` part, or `docs` when no Mac has work | 205 to 283, and 181 with no Mac work | 52277909559 (ready run of the mailaudit pass), 52176054215 (ready run of the Swift waits), 52171914151 (ready run of the JavaScript waits), 52249906703 (ready run with no Mac work) |
| Merge queue | `screens` part 1 or 3, `native`, or `docs` when no Mac has work | 170 to 296 | 52278971219 (queue run of pull request 516), 52202312046 (queue run of pull request 514), 52173274960 (queue run of pull request 515), 52250581372 (queue run of pull request 517) |
| Daily | `native` or `app-build` | 269 to 285 | 52231199199 (daily run of Dec 28), 52062181602 (daily run of Dec 27), 51902316363 (daily run of Dec 26) |
| Push to `main` | `docs`, after `suite` | 143 to 176 | 52279816486 (push of pull request 516), 52202829228 (push of pull request 514), 52173819849 (push of pull request 515) |

## Why none is split

- `screens` is split in three parts, and they end within 110 s of each other.
- `native` is one `swift test` command on one package. Each extra part is a new Mac start, and Mac slots are shared.
- `app-build` is one compile.
- `docs` takes under 25 s. It waits for the three `suite` parts, which are split.
- `touched` is one call of a shared action.

## Suite shard 3

Shard 3 takes 113 to 151 s, against 84 to 105 s for shards 1 and 2. The cause is its extra steps. It runs `test:ci-wiring` (18 to 23 s), `test:tests-for` (15 to 20 s) and `test:fail-line` (4 to 6 s) beside its app part. Its app part is also the longest one (77 to 83 s, against 65 to 77 s).

## How to re-measure

Read `gh api repos/swlshiv/mailaudit/actions/runs/<run id>/jobs` for several runs of each kind. Take the job that completed last, leaving out `all-jobs-passed` and `ci-done`.

## Reader

No check reads these figures.
