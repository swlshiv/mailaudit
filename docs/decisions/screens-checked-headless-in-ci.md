# Screens are checked headless in CI

Each view (Ledger tab, Orphaned, Tally, Packages) is checked in a headless browser at 402px, 440px and 466px, the three phone forms.

The check runs once per change, as one CI job on macOS runners, in three parts. The required `all-jobs-passed` rollup needs it. The job has work when the scope job reports a change to a path that can change a screen, on nightly and dispatch runs, and when scope fails (fail safe). With no work, the job runs on `ubuntu-latest`, skips its steps and passes, so the rollup reads it as success. One condition picks the runner and gates the steps. Drafts skip it, see `ci-skips-draft-prs`. Cochin ships only with macOS, so a Linux, cloud or Windows machine would measure the wrong fonts. It does not run at deploy time, because one check in one place is enough, and a local check cannot be enforced.

The check fails on any sideways overflow, and on any row that moves when a card is checked in. It also scans each view for accessibility violations. At each form on touch, it checks the 44px floor of each interactive element in nine screen states. In the same states, each painted box must match the base within 0.5px. It also runs a tap probe 1px outside the midpoint of each control's side. The nine states are: Ledger; Orphaned; Tally; Tally card open; Packages; Stamp editor open; Envelope composer open; Sync panel open; Lost photo tile. Those are claims 8 to 11 of the `check:screens` header, pinned in `ux-house-rules-govern`. Claim 15 holds the lost photo tile at the 56px size of a thumbnail, at 402, 440 and 466px. Claim 16 holds a remote reply, in Packages and Tally, with a mouse at rest on a row at 402, 440 and 466px and with touch at each form. A mocked Worker pushes a rev and a ledger that adds rows above the row in view. The reply must apply within 1.5 s. Then the row must move no more than 0.5px and stay under the pointer. The claim turns native scroll anchoring off, so it measures the page's own correction, see `auto-apply-happens-now`. Claim 17 holds the order id link on Alpha's order A1, at each form, by touch and by mouse. Claim 17a sends real Chromium touches (1px and 12px contact radius) at each form, on Alpha stamped and unstamped. No tap on the drawn boxes of the seller name, the date line, the chevron or the row under the header may open the link. Measured 2026-10-21 at `3de6c03` (Packages base boxes re-record commit): 0 of 10,868 to 12,696 taps per run did. A hit test cannot see Chromium's touch adjustment, so claim 17a uses real touches. iOS WebKit is not covered, debt `ios-touch-adjust-unmeasured`. The chevron toggles on a click, a tap and Enter while the seller name is selected. With a mouse, a drag from the seller name into the date line selects text and leaves the card open. Claim 17 never clicks the link, and aborts any request to tcgplayer.com. See `order-id-button-stops-propagate`. The checks cover the named states only.

Before this ruling, every layout figure was measured by hand, and a regression showed up only when someone measured again. The owner ruled this on 2026-10-10. The axe and touch checks enforce the 2026-10-11 house rulings L8 and L6.

The cost is two pinned dev dependencies, Playwright and `@axe-core/playwright`. Locally, at `3de6c03` on a Mac, the check took 157.1 s beside a running suite. Claim 17a sends 94,116 touches in 8 runs, and the touches and their clicks take 46.8 s of that. CI time of the `screens` job, measured on `main` (4 green runs, 2026-10-18 to 2026-10-21, before claim 17a): 2 m 26 s (run 39116024269, CI run on main, 2 m 26 s), 2 m 36 s (39239789469, CI run on main, 2 m 36 s), 2 m 43 s (39405167633, CI run on main, 2 m 43 s), 2 m 28 s (39582234223, CI run on main, 2 m 28 s). Claim 17a is far slower on CI than here. Run 39672152220 (batch head `ceb20a4` (records: name the zone the batch suite ran in), batch suite zone record) logged 209.3 s for its 8 runs (37.8, 34.7, 17.4, 27.0, 32.2, 20.6, 18.6, 21.0 s). Locally, on an idle Mac, the same 8 runs took 36.3 s, and the whole check took 166.9 s. On CI, the part before the sweep took 87 s (here 62 s, ratio 1.4), the sweep 212 s (here 39 s, ratio 5.5), and the whole seen part 299 s (here 101 s, ratio 3.0). The job was cut at its 6 minute limit, 61 s after the sweep, with the later claims unfinished. Those later claims took 67 s here (45 s for the row-shift, Discard and Reset claims, 22 s for claim 16). At the pooled ratio of 3.0 they take about 200 s on CI, so the full `check:screens` takes about 500 s (8 m 20 s). No job and no step sets a time cap. Each `run:` step stops on a hang (claude-settings decision `hang-stop`; owner, 2026-12-13 23:30 CST). It is not a speed target, and the sweep is not shrunk to fit a time. On full runs `screens` then ended last: 551 s in run 51748274455 (merge queue run of pull request 503), 304 s after the next job (so did two more full runs, 51746326020 and 51731256925). So the job runs as a matrix of three parts. Each part takes every third phase of the check (`screenPhases` in `test/app-parts.mjs`), and a record run is not split. The time of a part is unmeasured. The check also costs the slower queue of a macOS runner.

**Holds while:** `.github/workflows/checks.yml` runs the `screens` job on `macos-26` when scope reports a screen change. `npm run check:screens` checks 402px, 440px and 466px, with the axe, touch and drawn-box checks. Claim 17a runs at each form too.

Kind: build

Plan: docs/decisions/screens-checked-headless-in-ci.md#the-axe-scan (web)

Plan: docs/decisions/screens-checked-headless-in-ci.md#the-native-client (native)

## The axe scan

The scan uses `@axe-core/playwright`, pinned exact at 4.13.0, published 2026-08-11. It runs axe-core's default rules with no tag filter. It also enables `label-content-name-mismatch`, an experimental rule.

The severity floor: the check fails on any `serious` or `critical` violation. It also fails on any `label-content-name-mismatch` at any impact. `moderate` and `minor` violations do not fail it. A page error during a scan also fails it.

The scan covers ten states at 402px, 440px and 466px. They are the nine screen states (Ledger, Orphaned, Tally, Tally with one row open, Packages, the stamp editor, the envelope composer, the Sync panel, an envelope with a lost photo tile) and the photo viewer.

## The native client

Lane N5 (the native shell and Packages lane) added a UI test, `native/ManifestUITests/PackagesShellUITests.swift`. It runs on the iOS Simulator at 375pt only. The native 760pt case is removed, see `native-build-lanes`. The web check no longer runs at 760px; it runs at the three phone forms. The UI test is not yet in the native job. The test fails when another row frame moves on a check-in. It guards `no-layout-shift-under-pointer` for the native client, as the web check does for the web app. Lane N6 (the Tally lane) added `TallyUITests`, which also runs at 375pt and fails when a Tally row moves as a copy completes. The native job is in `native-ci-on-hosted-macos`.

- Measured on 2026-10-12 on an iPhone 17 simulator: the 375pt case passed. The 760pt case skipped, because the test's own check found the window narrower than 760pt. The case has since been removed, see `native-build-lanes`.
- Still open: lane N7 (the Orphaned composer lane) added `native/ManifestUITests/OrphanedUITests.swift`. It runs the accessibility audit and the 44pt hit check, and it checks that tied rows have one size. It has no check that a press moves another row, see `native-discard-arm-unpinned`. Lane N8 (the masthead and backup lane) added `native/ManifestUITests/MastheadBackupUITests.swift`. Lane N9 (the version store lane) added `native/ManifestUITests/VersionsUITests.swift`. It checks the 44pt hit region and that an armed control does not move. It runs no accessibility audit.

## See also

- `native-ci-on-hosted-macos` — the job that runs the native UI test.
- `testing-jsdom-has-no-layout` — why the behaviour suite cannot catch a layout shift.
- `no-layout-shift-under-pointer` — the invariant this check guards.
- `ux-house-rules-govern` — the house rulings L6 and L8 that the touch and axe checks enforce.
