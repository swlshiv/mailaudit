# Notes

One line per finding that is not likely in normal work. A note becomes a debt after a real incident.

- 2026-10-28, step 5 review round 3: test comments narrate history or are stale in `native/ManifestUITests/AuditSkippingTabBarUITests.swift` (the more-than-half rule, "no longer raises one") and `native/ManifestUITests/MastheadBackupUITests.swift` ("used to run past", "needs the owner's word", "skips only text").
- 2026-10-28, step 5 review round 3: the Orphaned composer's scroll-to-Save on focus and keyboard show has no test, and may push a focused name field out of view in a tall composer. Unverified.
- 2026-10-28, step 6 review round 1: an unknown stamp kind now shows its raw slug in the band instead of throwing, and no test pins that.
- 2026-10-28, step 6 review round 1: `LedgerStore.setStamp` is now called only by tests.
- 2026-10-29, step 6 review round 3: a failed Tally or Orphaned read after a native stamp write marks the save slot failed but drops the error text (`RootView.swift`), so the slot gives no reason.
- 2026-10-29, step 6 design review: the native refunded pill sets `.cochin(12.5)` with no text style to scale with (`PackagesView.swift`), and the stamp editor spaces its parts with child padding (`StampViews.swift`).
- 2026-10-28, Duo margin review: the Duo bar's bottom scroll margin may reach the text-view scroll inside the vertical-axis fields at `TallyView.swift` (search) and `OrphanedView.swift` (composer), and change their height or hit region. Unmeasured.
- 2026-10-28, Duo margin review: the photo strip's horizontal ScrollView in `PhotoViews.swift` (56 pt high) would take the 76 pt margin on the open Duo. It is unwired today.
- 2026-10-28, Duo margin review: whether `scrollTo(…, anchor: .bottom)` in `MastheadScreen.swift` respects the margin is unmeasured.
- 2026-10-28, Duo wave 3 design review: "3 refund window closing" has no plural form (`HandScreen.swift`, past transit).
- 2026-10-28, Duo wave 3 design review: on Card in Hand, a tap on the one match that equals the query does nothing.
- 2026-10-28, Duo wave 3 design review: on the Tally spread the ▸ arrow opens nothing, while on one page the same arrow expands the row.
- 2026-10-28, Duo wave 3 design review: the Tally copy date is set in Cochin, not monospace (`typography-cochin-and-mono`).
- 2026-10-28, Duo wave 3 design review: the stacks in Card in Hand's notice box, tie card and transit box use 2 pt spacing, off the 4 pt grid.
- 2026-10-28, Duo wave 3 design review: on the open Duo, the Ledger seal, wordmark and "LEDGER" sit on the fold; round 2 item 24 accepted Ledger at full width.
- 2026-10-28, Duo wave 3 design review: "refund window closing" shows at 181 days; the web text is the same.
- 2026-10-28, Duo wave 3 design review: the past-transit page has no track bars, no claim-by dates and no "Under 14 days" list on the left page.
- 2026-10-29, wave 3 CI race fix: `PackagesModelTests.swift` stalls its reload with a 500 ms JS busy-wait and waits with `Task.yield` until the reload ends. A fixed sleep against such a busy-wait failed HandModelTests on the hosted runner. The HandModelTests wait reaches the engine's private context through `Mirror`, and a small engine test hook would replace that.
- 2026-10-29, check-in error design review round 2: the Card in Hand error banner's text starts about 4 pt left of the envelope page's column; a 16 pt side inset would align it.
- 2026-10-29, check-in error design review: on a scrolled Card in Hand envelope page, the top error banner covers the first line rows until the next good save.
- 2026-10-29, check-in error design review: the check-in error text carries the system's `localizedDescription` (for example "The file 'ledger.json' doesn't exist."), which is technical; Packages shows the same text.
- 2026-10-28, Duo wave 3 design review: the native screens keep the web's bordered MiniLabel buttons, which the ios-apps mockup rules call web-like; kept for parity with the web.
- 2026-10-29, stamp ask review: the ask-below assert accepts an ask that covers the lower half of the row (`askBox.minY > saveBox.midY`; `>= saveBox.maxY` is stricter, unmeasured).
- 2026-10-29, stamp ask review: arming Remove with the note field focused keeps the keyboard up, so the ask may sit behind it for its 4 s (unmeasured).
- 2026-10-29, Card in Hand review: no test pins that a failed Tally or Orphaned reload marks a Hand or stamp write failed (`HandScreen.swift` `afterWrite`, `StampViews.swift` `write`).
- 2026-10-30, Post-offer review round 1: no test pins the receipt text or when it clears (`HandScreen.swift`).
- 2026-10-30, Post-offer review round 1: at accessibility text sizes a long refused line can overflow the receipt slot, and Post then sits below the keys and needs a manual scroll.
- 2026-10-30, Post-offer review round 1: `DuoHandUITests`' 20 pt status-bar floor is unmeasured, and `waitUntilStill` returns silently after 8 s.
- 2026-11-06, Post-offer review round 2: `testPostHoldsTheLinesStillWhenItsSaveFails` (`DuoHandUITests.swift`) asserts nothing about a kept `hand-post`, so a same-height receipt in the offer's place keeps it green; `HandModelTests.testFailedSaveRollsBack` pins the kept offer in the model.
- 2026-11-06, Post-offer review round 2: the receipt is keyed to its own envelope (`HandScreen.swift` `else if let r = receipt, r.offer.gk == pkg.gk`); no test pins that guard.
- 2026-11-06, Post-offer review round 2: the red refusal line on manila at 50% over paper computes to 4.60:1 from the token hex values, 0.1 over the floor, and no token test covers the pair.
- 2026-11-06, match-row mockup: Card in Hand's small labels and the notice box title are 10.5 pt (`HandScreen.swift` `micro`, `notice`), under the 11 pt iOS minimum.
- 2026-11-07, tap-shift review round 1: `HandScreen.post()` does not reset `heldNames`, so the held match rows stay after a Post, a check-in tap or a sync reply, until the next keystroke or Close. A tap on a stale row writes nothing.
- 2026-11-06, Post-offer design review: the refused receipt sets "Type the card again to post.", an instruction, in the refusal red, and its 44 pt minimum height leaves about 25 pt between the two lines.
- 2026-10-29, CI wiring review round 2: no run has shown that `cancelled()` reads true in the ci-done job after a superseded PR run is cancelled. The first double push on a PR settles it. A false value posts a false red comment.
- 2026-10-29, CI wiring review round 2: the job groups on main still key by commit, so a third run on one commit can replace a pending job, such as a nightly. The harm is one cancelled job.
- 2026-10-29, CI wiring review round 2: `ci-skips-draft-prs` names the draft state in the keys of four jobs. The workflow key carries it too.
- 2026-10-30, shoot config review: Tally, Orphaned and Ledger have no shot because no URL reaches them; a deep-link route waits for its own decision.
- 2026-10-30, all-jobs-passed review round 1: `stripComment` in `test/ci-wiring.test.mjs` cuts at a `#` after an escaped quote, and opens a false quote after `, : [ -` in plain text. No line of `.github/workflows/checks.yml` hits either case.
- 2026-10-30, all-jobs-passed review round 1: the scope job's native pattern omits `src/sync-rules.mjs`, `src/version-rules.mjs` and `src/photo-rules.mjs`, which `build.mjs` bundles into `rules.js`. `check:rules` forces `rules.js` into the same diff, and `native/` matches it.
- 2026-10-30, all-jobs-passed review round 1: just after `ready_for_review`, a draft run's skipped `all-jobs-passed` may read as passing until the new run reports it. The merge tool waits on that run, so only a merge pressed by hand in GitHub in those seconds is exposed. Unmeasured.
- 2026-11-01, claude-md-rules-d review round 1: the rule-file readers in `check-records.mjs` and `check-docs.mjs` list `.claude/rules/` without recursion, so a rule file in a subfolder of that folder is not indexed or walked.
- 2026-11-01, claude-md-rules-d review round 1: "index entry" in `check-records.mjs` and `test/check-records.test.mjs` may clash with the global glossary's Not-name `entry` for "record". Rename when a lane next edits them.

**Status:** open. Each line stays a note until a real incident.

**Decision:** `debts-hold-known-gaps`.
- 2026-11-01, claude-md-rules review round 2: no rule-file glob covers `worker/core.test.mjs`, `docs/design/`, or (for the screen rules) `test/view-rules.test.mjs` and `test/app.test.mjs`. Widen when a session misses a rule there.
- 2026-11-01, claude-md-rules review round 2: no check proves each rule-file glob matches a file, so a rename stops a rule loading with no failure. All globs matched on 2026-11-01.
- 2026-11-01, milestone-proof review round 3: if `.github/native-paths.regex` is deleted or renamed, `scope` reads native as false and the native job skips.
- 2026-11-01, milestone-full-suite review round 2: anyone with gh or the Actions API can dispatch `milestone.yml` by hand. Only decision `milestone-runs-full-suite` stops a dispatch before the known reds clear, and a red dispatch stops every merge through the merge tool.
- 2026-11-01, milestone-full-suite review round 2: k6 does not pin the `GITHUB_ENV` write of `SIM_UDID`. A renamed variable passes the suite; xcodebuild then fails loud on an empty `id=`.
- 2026-11-01, milestone-full-suite review round 2: `make ui-test` now skips the Duo classes on the owner's Mac too, and no command for the by-hand Duo run is recorded.
- 2026-11-01, ci-alarm-nightly review round 1: the alarm runs at 07:47 UTC, 2.5 hours after the nightly starts. A nightly still queued then is not judged until the next day. The margin is unmeasured.
- 2026-11-01, tci7-cannot-fail: a mutant in `carryUnknownKeys` that reads an inherited key as own also sets an own `__proto__` in the `__proto__` run. Tests 33.46 to 33.50 miss it.
- 2026-11-01, tabbar-any-element review round 1: `TallyUITests` checks the meta skip by `id=tally-meta:` only. A clipped issue that comes back with no id and sits under the bar is now skipped, so the test still passes.
- 2026-11-03, ci-pin-da8d807 review round 1: assertion 12 in `test/ci-wiring.test.mjs` (every claude-settings pin names `ACTION_PIN`) has no fixture for the workflow-file listing, so a listing that drops a file stays green. It also skips flow-style `steps: [{uses: ...}]`, a quoted `"uses":` key and a job-level reusable-workflow `uses:`. None exists in the workflows today.
- 2026-11-05, ci-alarm-pin-bump review round 1: assertion 10 in `test/ci-wiring.test.mjs` allows exactly `{actions: read, contents: read, issues: write}`. The ci-alarm input `dropped-start: true` also needs `pull-requests: read` and `checks: read` (the claude-settings ci-alarm action's inputs), so it would fail assertion 10. No caller sets it today.
- 2026-11-05, mutation-report-adopt review round 2: `scripts/tests-for.mjs` reads a regex literal that opens a template substitution as division, so `` `${/'/.test(a)}`; import y from "./x.mjs"; `` on one line loses the import. No suite has that shape.
- 2026-11-05, mutation-report-adopt review round 2: no `tests-for` row pins division after postfix `--` or after a template, or a plain character inside a template literal. Seven such mutants left the selector's output over all 20 code paths unchanged.
- 2026-11-06, recent-checks-can-be-undone review round 1: the record does not say what an open Recent panel does when its last live row goes inert and the cell hides. Decision: `recent-checks-can-be-undone`.
- 2026-11-06, pin-restore-photo-ids review round 1: on a drop, `keepingHeldPhotos` in `Versions.swift` re-serializes the ledger. `PhotoIdsRestoreTests` asserts only the photo ids, so nothing checks other fields or number text. Decision: `photo-ids-restore-keep-if-known`.
- 2026-11-06, pin move to claude-settings 380a24b, review round 1: mutation-report's known-defects step compares the head list with the tip of `origin/main`, not with the merge base. A re-run on an old merge commit, after main adds or edits a known defect, can then report MISSING or CHANGED while main passes. The fix lives upstream in claude-settings' mutate guard. Not seen in CI.
- 2026-11-06, pin move to claude-settings 380a24b, review round 1: the known-defects step runs a second `npm ci`, so a passing network fault there turns the required check red.
- 2026-11-06, recent-log-web review round 1: `sanitizeRecent` drops a malformed Recent log entry with no notice, outside the damage rule of `saved-state-shape`. A lost entry costs one undo, never a check-in. Coordinator pick, 2026-11-06 16:55 CST. Decision: `recent-checks-can-be-undone`.
- 2026-11-06, recent-log-web review round 2: `isLive` in `src/recent-rules.mjs` scans the log oldest-first and rebuilds a map per card. 200 bulk rows of 23 cards with none live took 218 ms a call; a realistic mix took 2.4 ms. A newest-first scan took 0.05 ms. Decision: `recent-checks-can-be-undone`.
- 2026-11-06, recent-log-web review round 2: `undoRecent` runs on the panel's frozen row, not the log's current copy of that id. A live apply that replaces the id while the panel is open would undo with the stale delta. Decision: `recent-checks-can-be-undone`.
- 2026-11-06, recent-log-web review round 2: a 0 → 0 count entry is labelled UN-CHECKED. The UNDO cell's `scroll-margin-bottom` does nothing for a real tap; only Playwright's pre-click scroll used it. Decision: `recent-checks-can-be-undone`.
- 2026-11-06, recent-log-web probe-wait review: claim 18 in `test/screens.mjs` passes because the masthead fill empties to zero width, and the probe skips a zero-size box. A partial undo that only narrows the fill would read as a moved box. A box that moves and returns before rest is not seen. Decision: `recent-checks-can-be-undone`.
<<<<<<< HEAD
- 2026-11-08, step 8 review round 2: the viewOpened comment in `Packages.swift` says the counts are re-read, but only the filter reads them (`refilter()`). Labels and pills stay stale until a Packages load. Debt: `native-masthead-stale-after-tabs`.
- 2026-11-08, step 8 review round 2: `CanceledList.swift` keeps its own `$%.2f` price formatter (`price(_:)`, a line total) beside `PackageCard.priceText` (one home per capability). Decision: none.
- 2026-11-08, step 8 review round 2: while the list is empty, VoiceOver reads two controls named "Clear search": the pill's button (`FindPill.swift`) and the empty state's (`PackagesView.swift`). Owner item 46 accepted both controls but did not rule on the wording. Decision: none.
- 2026-11-08, step 8 review round 2: with the keyboard up, the open Duo's pill may ride the keyboard top plus the bar room, and `FindPillMetrics.duoRoom` (`FindPill.swift`) may stack with `DuoSystemBar`'s margin. Unmeasured until the Duo run. Decision: none.
- 2026-11-08, step 8 fix check (branch step8-epoch): `refilter()` in `Packages.swift` compares `source` only, so a refilter started before a same-source reload lands (such as a setSort) can overwrite rows in the old order. Bump `filterEpoch` when the reload lands. Rare. Decision: none.
=======
- 2026-10-27, orders-scrape-spike records review: the probe scripts that the fetch-probe bullet of `sync-revamp-cloudflare` cites as evidence, the Mac probe and the Node probe, are not tracked in the repo.
- 2026-10-28, Duo wave 3 design review: on the Tally spread, the vertical-axis search field puts its placeholder at the top of the box (`TallyView.swift`). Not re-checked since the restyle.
- 2026-10-28, Duo wave 3 design review: the Tally Hide-received toggle ends about 2 pt past the search field (`TallyView.swift`). Not re-checked since the restyle.
- 2026-10-28, Duo wave 3 design review: Card in Hand shows "Type the card in hand" twice on hand-open, as the field prompt and as the empty-state line (`HandScreen.swift`). Not re-checked since the restyle.
- 2026-10-28, duo-hand-screen review round 2: `heldCopies` is derived in Swift (`HandModel.swift`, the plan's copies beyond the typed one), and `native-card-state-in-swift` does not list it.
- By 2026-10-28, duo-spine-shell review round 1: launch shows the system bar for one pass before the first geometry read. Not re-checked since the restyle.
- 2026-11-08, pin-versions-folder review round 1: no test pins that `ManifestApp.versionsURL` calls `VersionStore.folder(besideLedger:)`. A literal `versions` put back there passes. Decision: `native-files-are-frozen`.
- 2026-11-08, pin-versions-folder review round 1: `ManifestApp.init` calls `ledgerURL()` twice, once through `versionsURL()`. Under the test seed the seed is copied twice. It is harmless; the coordinator ruled to leave it. Decision: `native-files-are-frozen`.
- 2026-11-08, pin-restore-restamp review round 1: the restore probe runs `restampRestore` with empty data, so its data-side loops first run after the milestone is spent. Salvaged JSON cannot reach them with bad shapes. Decision: `a-restore-is-not-local`.
- 2026-11-08, pin-restore-restamp review round 1: native restamps the mended version, and the web restamps the raw one (`applyBackup` in `src/app.jsx`). They differ only for a damaged version. Decision: `a-restore-is-not-local`.
>>>>>>> origin/duo-hand-open-env
