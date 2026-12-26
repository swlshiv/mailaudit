# Test suite assertion count and run time

**Status:** measured 2026-12-05 at commit `5ecaad3a` (Say that Stamped is off at 63b.22d) (Stamped-off note commit), the web Filters popover branch, by `npm test` on this Mac under `TZ=America/New_York`: 1902, all green, 232.2 s through `verdict`. The part split is unmeasured. UTC: unmeasured (one fewer by the 38.9 rule). The rise from 1828 is 74, the cases for the Filters popover and the Canceled page. The recent-rules cases run in their own script and are not in this count. Earlier figures are in git.

This record holds the assertion count and the run time for `npm test`. The suite runs 1902 assertions under a zone where 38.9 runs, and one fewer under UTC. Test 38.9 skips itself in UTC, so the UTC count is one lower. Re-measure whenever a test group is added or removed, or the suite's real-timer waits change.

The count depends on the clock's zone, so the zone is pinned to `America/New_York`. In CI, the three part steps set `TZ`, and the `docs` job names their three logs in `CHECK_DOCS_SUITE_LOG`. The part split is unmeasured since 2026-11-16 (it was 296, 530 and 893 on 2026-11-15, summing to 1719); only the total is current. `check:docs` grades the figure in this sentence. Locally, `npm run check:docs` runs the suite itself and waits for it to end.

`npm test` has no test framework. It runs `test/app.test.mjs` top to bottom. It prints `N passed, M failed`, and it exits 1 when M is not zero. Groups 30 to 31 spend a few seconds in real timers, on purpose. Groups 53 to 61 and 67 to 69 run on the harness virtual clock. Groups 62 to 66 and 70 keep real timers, see `harness-waits-past-debounces`. The sweep race can only be reached by letting the clock run. `test/harness.mjs` holds the jsdom setup, the storage mocks, the DOM helpers, and the fixture's loader. The fixture itself is `shared/fixtures/ledger.json`.

The harness bundles `app.jsx` with esbuild. It sets `platform: "node"` and `format: "cjs"`. The bundle goes to `node_modules/.mailday-test/app.bundle.cjs`. jsdom is a devDependency, and the harness runs in it. The harness is committed on purpose. Three earlier harnesses were improvised and thrown away. The same assertions were rewritten from scratch each time. The app has no exports except the component. So every behaviour worth protecting is visible. The assertions read the DOM the way the user does.

## How to re-measure

Run `npm test` and read its summary line. The count is passed plus failed. A green run prints `all green`. Time the run with the shell's own timer, or with `verdict`, which prints the elapsed seconds.

At `f956873` (L11f: GitHub-free photo, drain and restore copy; Sync row never reads Backed up without a Worker agreement; workerSyncedAt save failure is logged) (L11f GitHub-free photo commit), the New York process printed its summary and `all green`, then stayed alive with no CPU use for 13 minutes. It was killed by hand. The UTC and machine-zone processes were stopped by hand just after their summaries. Their exit codes and the cause are debt `suite-hang-cause-unmeasured`.

Measured 2026-10-15 at `e3891fe` (sync: a restore drops the photo ids this device does not hold) (restore drops photo ids commit), the head of `web/restore-drop-unheld` before the photo-id tests, which was green. Its count was 2 above `4db47be` (records: the suite is green after the drop-seed merge) (suite-green record commit), because 19.13pre and 19.13 were added in `8c23d39` (test: a restore drops the photo ids this device lacks) (restore photo-id drop test):

- New York (`TZ=America/New_York`): 1436 passed, 0 failed, exit 0. 168.3 s.
- UTC (`TZ=UTC`): 1435 passed, 0 failed, exit 0. 170.3 s.

Measured 2026-10-15 at `4db47be`, the head of `web/sync-switch`, which was green:

- New York (`TZ=America/New_York`): 1434 passed, 0 failed, exit 0. 168.5 s.
- UTC (`TZ=UTC`): 1433 passed, 0 failed, exit 0. 168.1 s.
- Machine zone (America/Chicago), measured at the drop-seed merge the same day: 1434 passed, 0 failed, exit 0. 168.2 s. Not re-run.

Measured 2026-10-15 at `49b6911` (sync: a restore sticks, a server apply keeps photo ids, a POST during a photo push is not lost) (restore and photo-id sync commit), the head of `web/sync-switch`, which is red:

- New York (`TZ=America/New_York`): 1433 passed, 1 failed, exit 1. 166.5 s.
- UTC (`TZ=UTC`): 1432 passed, 1 failed, exit 1. 166.0 s.
- The failure is 30.10, "a photo missing everywhere is dropped from the envelope". The suite reports `expected []` and `actual ["pho-a"]`.
- `npm run check:docs` cannot exit 0 while the suite exits 1, because it runs the suite and fails on its exit. This figure was checked with `CHECK_DOCS_SUITE_LOG` set to the New York run's log, which is the CI path.

Measured 2026-10-15 at `8268a67` (Photos go through the Worker; a restore stamps new change times) (photos-via-Worker commit), the head of `web/sync-switch`, which was red:

- New York (`TZ=America/New_York`): 1336 passed, 3 failed, exit 1. 157.3 s.
- UTC (`TZ=UTC`): 1335 passed, 3 failed, exit 1. 153.9 s.
- The failures are 26.13c, 73.2b and 73.2c. The photo and restore cases are in groups 26 and 73.

Measured on 2026-10-14 at `e641956` (Merge web/weak-tests-68 into web/int-2026-10-14) (merge of weak-tests-68 into integration), the merge of `web/tally-shift`, `web/merge-unknown-keys` and `web/weak-tests-68`. The count was 1312 at `b28e282` (merge: carry prototype-named unknown keys as data; incoming wins a conflict) (merge of unknown-keys carry commit). It rose by 6 because groups 68 and 69 changed in `web/weak-tests-68`. Tests 68.9 and 68.10a were rewritten, and 69.3 was added. The 1-minute load was about 8 to 10 during the runs. The times may be inflated:

- New York zone (`TZ=America/New_York`): 1318 passed, 0 failed, exit 0. 126.9 s.
- UTC (`TZ=UTC`): 1317 passed, 0 failed, exit 0. 134.5 s.

On `web/carry-savedat` at `787e822` (savedAt joins the synced ledger; a conflict over an unknown key takes the later savedAt) (savedAt sync commit), measured 2026-10-14:

- New York (`TZ=America/New_York`, the pinned zone): 1329 passed, 0 failed, exit 0. 125.1 s.
- UTC (`TZ=UTC`): 1328 passed, 0 failed, exit 0. 124.0 s.
- Machine zone (CDT, not the pinned zone): 1329 passed, 0 failed, exit 0. 126.5 s.

The rise from 1318 to 1329 is the `savedAt` cases. They are 13.7, 13.8pre, 13.8, 33.51 to 33.53, 58.N6pre and 58.N6a to 58.N6d. The rise from 1329 to 1334 is 58.N6e to 58.N6h and 58.N6g-pre. No file under `test/`, `src/` or `worker/` differs between `e641956` and `971e229` (Merge pull request #96 from shivinate7/web/int-2026-10-14) (merge of PR #96 (Integration 2026-10-14: tally-shift, merge-unknown-keys, weak-tests-68), integration 2026-10-14).

On `web/carry-savedat` at `c722dd9` (A restore stamps a new savedAt; records follow) (restore savedAt commit), measured 2026-10-14 after the restore stamp:

- New York (`TZ=America/New_York`, the pinned zone): 1334 passed, 0 failed, exit 0. 129.8 s.
- UTC (`TZ=UTC`): 1333 passed, 0 failed, exit 0. 128.3 s.
- Machine zone (CDT, not the pinned zone): 1334 passed, 0 failed, exit 0, 129.2 s. Carried from the earlier check; not re-run.

At `b28e282`, the head of `web/merge-unknown-keys`: New York 1312 passed, 130.8 s. UTC 1311 passed, 135.5 s. Group 33 gained 33.31 to 33.50 since `75a96b8` (merge: carry top-level keys the build does not know) (carry-unknown-keys merge commit).

At `75a96b8`, measured 2026-10-14 with a 1-minute load of about 3.3: New York 1292 passed, 125 s. UTC 1291 passed, 127 s. Group 33 gained 33.23 to 33.30 since `2857876` (a11y floor commit, 44px touch areas), which is the rise from 1284 to 1292. Group 70 is new since `db28eda` (app: a cold-open POST timer never arms after unmount) (cold-open POST timer commit).

Before `75a96b8`, the 2026-10-12 run at `2857876` gave these figures. New York: 1284 passed, 169 s. UTC: 1283 passed, 178 s. The 1-minute load was about 92.

Each zone ran once, so each time is one reading. Groups 67 and 68 moved to the virtual clock at `c9e4c4f` (tests: groups 67 and 68 run on the harness virtual clock) (groups 67 and 68 virtual clock commit). The New York run went from 267.2 s to 123.9 s, back to back, under a 1-minute load of about 5 to 11. Their idle and retry waits had run in real time. Take several runs before you compare a time. Groups 30 to 31 hold real-timer waits on purpose.

## Reader

`test/app.test.mjs` is the reader for the assertion count. It prints its own count and exits 1 on a failure. No reader checks the run time.
