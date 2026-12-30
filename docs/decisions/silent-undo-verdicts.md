# Verdicts for the silent-undo check

Kind: process

Home: docs/decisions/silent-undo-verdicts.md

**Status:** ruled by reading, not by the owner. One sentence was lost, and an older one covers most of it. No work that somebody still wants is gone.

**Holds while:** the claude-settings check `check_silent_undo.py --history --window 0` lists no commit that has no line here. When it lists one, read it and add its line.

Did an old merge or commit take back work that somebody still wanted? The check, read at commit 6b8440a5 on 2026-12-26, lists 498 hits on 178 commits. Each hit is a commit that took back lines which an earlier commit had added.

How each was read:

- For 130 commits an agent read the commit and its dropped lines, and looked where the content is now. A second agent read 63 of them again, and 10 sentences were put right.
- For 48 commits a script found every dropped line in the tracked files of that day, word for word or nearly. They are listed last.
- The built page `index.html` is left out. `check:build` compares it with `src/`, so a line lost there is lost in `src/` too.
- 34 merges hold lines of minified code that are thousands of characters long. For those lines the reader compared parts, not the whole line, so its measure of likeness is a close one and not the check's own.

**Pinned by:** no test. The strict run of the compliance check asks for one judged line per commit, and a session reads it.

## Read one by one

- 128e5e3df (no pull request, take back the two cite mends; 2 hits): on purpose. The commit reverts its lane's own cite change in the first-run mockup notes and the compliance page, so that both cites land on main with the stale facts beside them mended. Main holds neither old cite.
- 5c7bb3317 (no pull request, the pin check's note keeps its three skipped forms; 1 hit): on purpose. The commit puts back three gaps that are still true, which the earlier commit dropped from the note `ci-pin-listing-no-fixture`.
- 3d840303b (no pull request, join of a compliance pass lane; 2 hits): on purpose. In `DuoSpreadUITests.swift` the card count line moved into the helper `cardCountSuffix`, which both cases call. In `test/screen-tools.test.mjs` the screen-check wait test left with the repo's own screen-check script, which the shared screen check replaced. The `ci-sim.sh` wait test stays.
- c3b2a4049 (no pull request, cite two renamed debts and rename one note; 1 hit): moved. The note `native-stamp-kind-drops-error` is the note `save-kind-try-drops-error` now.
- 20b11e927 (PR 507, Native dialog ban gets its test, debt closed; 1 hit): on purpose. PR 507 (CI gap tests) deleted the debt that said nothing pinned the dialog ban. test/repo-config.test.mjs now fails on a native dialog call in src/ or extension/.
- 4f3f1b4a2 (PR 504, esbuild raised for a security alert; 1 hit): on purpose. PR 504 (security package updates) replaced the esbuild ^0.24.0 pin with ^0.28.2.
- a5a1f6113 (PR 500, Duo tests start by label or by hand; 2 hits): on purpose. PR 500 (Duo tests by label) rewrote the duo-ui.yml comments because the workflow now has a hand dispatch and no longer runs on every ready pull request. The todo line was reworded to name labelled pull requests.
- 7574cc3bb (PR 498, Time caps replaced by a hang stop; 2 hits): on purpose. PR 498 (CI hang stop) removed every step and job cap and its comments. The note about the unrecorded Chromium step cap went with that cap, and HEAD workflows hold no timeout-minutes.
- f3d4f7050 (PR 497, Dependabot security-only said in own form; 1 hit): reworded. PR 497 (Dependabot own form) replaced the ignore block with open-pull-requests-limit: 0, which still opens security fixes only.
- 915c2017e (PR 490, Batch runner role removed from merge record; 1 hit): on purpose. PR 490 (no batch runner) rewrote the record so each session merges its own pull request. The temporary coordinator merge ruling went too, because it only covered a blocked batch runner.
- 376460f08 (PR 476, Opening tab and row tap debts closed; 2 hits): on purpose. PR 476 (native Packages parity) deleted both debts because it built them. The app opens on Packages and a tap anywhere on an item row checks in.
- e1ac6e4e0 (PR 482, Assign undo moved to the shared undo; 3 hits): moved. PR 482 (native Recent log) moved the assign Undo, its changed-envelope refusal and check-in give-back into RecentUndo.swift and src/recent-rules.mjs. The other dropped lines are rewritten comments.
- 3c46d48dc (PR 462, Card in Hand query reset extended; 1 hit): reworded. PR 462 (Duo hand picks) rewrote the comment to cite the owner's item 35 a. The one-line query handler became a block that keeps the same reset and also ends the card on a blank field.
- 9306d5a2f (no pull request, Native label debt updated during main merge; 4 hits): reworded. The merge rewrote the debt line, dropping the empty Tally Clear search claim that the Find pill made false. The other hits are the generated records page and rules bundle.
- 383084ec3 (PR 461, Native controls moved into Filters popover; 12 hits): moved. PR 461 (native Filters popover) moved Showing, Tally search and sort, and the stamped row into the Filters popover and Find row, and closed that debt. Keep typing stays on the Ledger tab, and the tests and records were re-pointed.
- 48891f975 (no pull request, Old records page rows dropped in merge; 1 hit): on purpose. Only two rows of the generated records page went; the commit body names them. The debt files are their home, and the page left pull requests in 699608b0.
- a490107ea (PR 458, Two debts and a measure task closed; 3 hits): on purpose. PR 458 (four missed items) built the view-state key scan and the Tally order id check, so both debts went. The width measuring task is done in measurements/phone-form-widths.md.
- 68462d420 (PR 453, Design churn folder moved under design; 1 hit): moved. PR 453 (mockup folder move) moved the folder to docs/design/design-churn. It is part of the design layout kind there, so its own layout entry was dropped.
- b45cd4b0e (no pull request, Conflicting native tab records joined; 8 hits): reworded. The merge combined both sides of the tab debt, parity table and decision lines, and marked the scroll step debt closed after PR 452 (drag helper fix). The other hit is the generated records page.
- d5c4e1641 (PR 452, Search raise debt replaced by true cause; 2 hits): on purpose. PR 452 (drag helper fix) found the list did not slide; the test helper's short drags were taps. The old debt and its rule line were replaced by docs/debts/test-scroll-steps-tap-under-slop.md.
- 06fd02f80 (PR 451, Web head cells became a Filters popover; 10 hits): moved. PR 451 (web Filters popover) moved Showing, Sorted by, Orders from and Stamped into a popover and canceled orders to a Ledger page, per owner page items. No test case id was removed; the tests, harness and record were re-pointed.
- a3e882459 (no pull request, Records page rows rewritten by main merge; 1 hit): on purpose. Only rows of the generated records page changed. The three debts they index have their own files, and the page left pull requests in 699608b0.
- 5c7e074fa (PR 448, Running head audit comment rewritten; 1 hit): reworded. PR 448 (skip running head finding) rewrote the settle comment and added the owner-ruled skip (item 160 a) beside it. The settle call stayed.
- 4638c1ac9 (PR 446, Three stale scroll helper notes cleared; 3 hits): on purpose. PR 446 (match above keys) fixed all three faults: the ruling cite, the swipe wording and the keys-exist gate. The commit body says the stale notes were deleted.
- 8a21a173b (no pull request, Records page rows rewritten by main merge; 1 hit): on purpose. Only rows of the generated records page changed. The debts they index have their own files, and the page left pull requests in 699608b0.
- 1197dc471 (PR 445, Cancel wait debt closed; 1 hit): on purpose. PR 445 (one armed lapse length) closed the debt: UI tests now arm the ask for 30 s, so only Cancel can clear it. Its rules index line went with it.
- 1693e900c (no pull request, Generated pages rebuilt in branch merge; 3 hits): on purpose. The hits are only the generated records page and rules bundle, rebuilt in the merge.
- ec5cd0bdc (no pull request, Main's records page taken in merge; 3 hits): on purpose. The merge took main's generated records page and rebuilt the rules bundle, as its body says.
- 009b966e2 (no pull request, Duo keys debt status line updated; 1 hit): reworded. The merge took main's narrower text of docs/debts/duo-keys-minimize-pref.md whole. Commit d327d04b put the wider title and text back, and the debt is closed now.
- fc0a4ca19 (no pull request, Duo keys debt status line updated; 1 hit): reworded. Same change as 009b966e2 on the Find pill branch: the status line was rewritten and a later sighting added.
- 55b89eeb8 (no pull request, Ledger tab call gains Showing options; 3 hits): reworded. The merge body says the Ledger tab takes Showing's options and change callback beside the photo kit, so the old call line was replaced. The other hits are the Makefile line with none left to read and the generated records page.
- e1d8c2c7a (no pull request, Main's records page taken in merge; 1 hit): on purpose. The merge took main's generated records page, which the merge tool rewrites, as its body says.
- ba2143117 (PR 431, Composer Save margin moved to row padding; 1 hit): reworded. PR 431 (Save clear of keyboard) replaced the margin subtraction with bottom padding on the Save row and scrolls to that row.
- 77327c59b (PR 422, Standing red Pro tests debt closed; 1 hit): on purpose. PR 422 (Pro test fixes) closed the debt after all four Pro shards went green, so its index line went. The two audits it left open sit in their own debts.
- dddef4a61 (PR 433, Rule files trimmed to pointer lines; 6 hits): reworded. PR 433 (rules trim) shortened index lines. The details sampled from the dropped lines are still in the named decision and debt records.
- 2532070c6 (no pull request, Composer contrast cause paragraph replaced; 1 hit): reworded. The merge took the fix branch's fuller, measured cause text. The older side's facts, one local pass and a second failing flag, are still stated in it.
- 7fd0fc6c2 (no pull request, Parity rows marked built after merge; 4 hits): reworded. In-flight rows for Showing and the keyboard now read as built, and the two debts keep the date filter, package sort, Sorted by and Orders from, as the body says.
- bb37ee138 (no pull request, Both sides of filters debt joined; 3 hits): reworded. The merge joined both versions of the filters debt and changed the Packages search rows from in flight to built.
- 6bca7a19f (no pull request, Refocus and notices relaid on new field; 4 hits): moved. The merge took the pushed Find pill views and the next commit, 1b3e0c91, laid refocus, Showing's empty list and the Undo notices back. They are present at HEAD on the new field.
- b3ccea4ef (PR 408, Check-in time field closes pile debt; 5 hits): on purpose. PR 408 (check-in time field) built the field, so the pile debt, its rule line and its todo line went, and the records now say built. The pile reads checkedInAt.
- 6dc56d8f1 (PR 393, Screen checks moved to three phone forms; 2 hits): on purpose. PR 393 (three phone forms) replaced the 320, 375 and 760 px checks and old baseline history with runs at each owner-ruled form (item 109). The checks still run per width.
- fc6f2690c (no pull request, Branch suite count replaced by main's; 1 hit): on purpose. The merge took main's suite-size record, as its body says. The branch then re-measured at this merge (1777) before PR 391 (tracking stamps) landed.
- 32c4a05be (PR 386, Test pattern renamed to CH Post; 1 hit): reworded. PR 386 (CH Post rename) changed the refusal pattern from Mail Day to CH Post, per owner item 114 b.
- 1d5f07178 (no pull request, Name record and todo sides joined; 4 hits): reworded. The merge joined the masthead decision and todo text. The line saying main still used the old names went because this branch renamed them, and the mockup follow-up line was kept. The extension-name rule now names the README, not the docs and the store text.
- 68b895529 (PR 380, Open naming question replaced by ruling; 1 hit): reworded. PR 380 (owner rulings filed) replaced the not-yet-ruled todo line with the item 114 b ruling and the same file list. No Mail Day copy remains in the app at HEAD.
- 1e3ef670c (PR 370, Composer keys debt retired; 1 hit): on purpose. PR 370 (drag hides keys) retired the debt on a green Pro run, so its rule line went. The drag dismiss is in the code at HEAD.
- 100b11b06 (PR 369, Head panels get the paper fill; 1 hit): on purpose. PR 369 (panel paper fill) built owner item 63, so the no-fill comment was replaced by one explaining the paper fill.
- 72dc456b6 (PR 362, Post offer pinned as a bottom bar; 1 hit): moved. PR 362 (pinned Post bar) moved the offer and receipt to a bar at the page foot and pinned the sender, per owner item 42 b. The scroll-to-top code is no longer needed.
- 8bc4c0e02 (PR 342, Refresh tracking on CSV re-import; 1 hit): on purpose. The records row for debt reimport-tracking-unrefreshed went because PR 342 (re-import tracking refresh) fixes that fault. A new debt, reimport-refresh-stays-on-device, holds what is left.
- fab8bfbb8 (PR 345, Retire the TestFlight certificate debt; 2 hits): on purpose. Debt testflight-cert-per-run was retired because the testflight workflow now imports one stored signing identity.
- c8493b79d (PR 338, Pin received marks across a re-import; 1 hit): on purpose. Debt reimport-received-unpinned was closed by the new test group 57, which pins lines and received marks across a re-import.
- be95f7070 (PR 324, Call claude-settings actions at stable; 1 hit): on purpose. The 40-hex sha pin checks and the ste-lint exception went because PR 324 (actions at stable, owner ruling R44 part 1) calls every claude-settings action at @stable. The assertions now require @stable.
- b9c352418 (no pull request, Merge takes main's deletion of held-box debt; 1 hit): on purpose. The branch's status line went because main had already deleted the debt hand-held-box-under-keys. It was retired on green run 42666668781.
- 727a7b3c3 (PR 308, Record the first green TestFlight dry run; 1 hit): reworded. The unmeasured home-repo line was split: the clean-runner fact is now under Measured with dry run 42745528705. The certificate-per-run guess stays under Unmeasured.
- 13209747e (no pull request, Merge takes the chip side of held-box debt; 1 hit): reworded. The conflict took the hand-held-chip side, which rewrote the What line so the built chip replaces the '1 held' header idea. The debt was retired later in 98d880ce.
- 4ac67ef90 (PR 265, check:docs reads all tracked code; 1 hit): on purpose. The hand-written CODE_ROOTS list and its walk went because claim 3 now reads every file git lists (commit 8641a764), worker and extension included.
- 30322110e (PR 257, Orders move from Worker cron to extension; 2 hits): on purpose. The cron text and the todo items on closed PR 154 (the orders cron) went after the owner picked a browser extension on 2026-11-08. The facts and rulings are now in docs/decisions/sync-revamp-cloudflare.md and docs/plans/orders-extension.md.
- b6582cd14 (PR 216, Move the removal rule into the bundle; 1 hit): on purpose. Debt native-removal-rule-is-swift was closed: the rule is now removesSomething in the rules bundle, and Swift calls it.
- e24c8059b (no pull request, Merge re-measures the suite size; 1 hit): reworded. The branch's suite-size line (1624 cases) was replaced by a new measurement on the merged tree (1678 cases).
- 076143462 (no pull request, Merge keeps main's newer ste-lint pin; 1 hit): on purpose. The conflict kept main's newer ste-lint pin 967a7ea0 over the branch's 380a24b5. HEAD now calls it at @stable.
- bb6cc0122 (PR 214, Web Recent log replaces the single undo; 2 hits): moved. The check-in, stamp and envelope writes now also log an action, and the assign-only undo became one undo through undoEntry in src/recent-rules.mjs.
- 3d88c72d6 (PR 205, Pin photo-id restore and version file names; 2 hits): on purpose. Both debts were closed: a native restore now drops photo ids the device does not hold (57bb7bc8), and VersionFileNamesTests.swift pins the version names.
- 418e2b87a (no pull request, Merge drops the closed Post-offer debt line; 1 hit): on purpose. The index line of debt hand-post-scroll-hides-sender went because the debt was retired when its test passed in CI run 42577148982.
- 1f0c663d4 (PR 197, Retire the shared write budget record; 1 hit): on purpose. PR 197 (write-budget retire) removed a record about GitHub's write cap, which the web app no longer uses since it makes no GitHub writes. The stale code comments were logged in docs/todo.md in the same PR.
- 8980df185 (PR 192, Cut CLAUDE.md to an index; 4 hits): moved. Index lines and folder rules moved into .claude/rules/ files, and copied checker text became pointers (59428d50). All 87 slugs cut from CLAUDE.md are still cited there or in CLAUDE.md at the merge.
- 8cba98aa6 (no pull request, Batch merge discards the Status line lane; 1 hit): lost, and replaced. The merge took no line of pull request 191 (Status line fact), so its sentence on the Status line of a record never stood in CLAUDE.md. CLAUDE.md holds an older sentence on the same line. It covers most of the lost one, but not the word `retired`.
- 08d05f52a (PR 183, Audit skips anything touching the tab bar; 1 hit): on purpose. The more-than-half-covered skip rule went for the any-overlap rule, the owner's interim pick on item 148 (1a7be74c).
- c40fc2595 (PR 178, Make three tests able to fail; 1 hit): on purpose. Debt tests-33-35-40-45-cannot-fail was closed by rewriting tests 33.35, 33.40 and 33.45.
- 69f216f8a (PR 172, Require one rollup check, all-jobs-passed; 3 hits): on purpose. The owner's 2026-10-30 ruling for one required check retired debt draft-skip-required-unmeasured, changed requiredChecks in the stamp and retitled the index line. The decision record says why the debt's question no longer applies.
- 5b7bd9af1 (no pull request, Merge shares one hanging ask view; 3 hits): moved. Main's inline ask view and row-height state moved into AskPanel and hangingAsk, as the commit's Drops-lines say.
- b311e891e (PR 170, Compliance batch drops unused export options; 4 hits): on purpose. native/ExportOptions.plist was deleted because ios-ship writes its own export plist and nothing read this one. The four build-lane notes were only split into shorter sentences.
- d808f7937 (PR 160, Order stamps on the native cards; 2 hits): moved. The web's inline stamp helpers, stamp update and refunded label moved into src/view-rules.mjs, and the native card status gained the refund pill.
- 0f1373abd (no pull request, Merge removes duplicate stamp kind copies; 3 hits): on purpose. The second StampKind decode and the repeated STAMP_KINDS block went, as the commit's Drops-lines say; one copy of each remains.
- 11e1ccdcd (PR 158, Masthead on every native tab; 2 hits): on purpose. Debt native-masthead-packages-only was closed: MastheadScreen now draws the masthead on every tab, and the Packages view's own scroll moved into it.
- 5f4863082 (PR 157, Restyle Ledger, Tally and Orphaned tabs; 2 hits): on purpose. The Ledger tab's system-style rows were rebuilt as LedgerRow cards, with Backup and History still there. The Packages-only tab-bar skip widened to every tab by the owner's 2026-10-27 ruling.
- b2820531e (no pull request, Merge keeps step five's audit test file; 3 hits): on purpose. The commit says it keeps the step 5 side whole and ports step 4's changes next. 6556f0f5 then restored auditNamingElements on the merged helper.
- 848d8b062 (no pull request, Merge shares the Duo two-page helpers; 3 hits): moved. The inline side-by-side checks and local UI-test lookups now call DuoSpread.pages(for:), app.duoBar and app.byID.
- 536e92d85 (no pull request, Merge keeps one contrast test helper; 4 hits): moved. The ContrastSupport.swift copy was deleted, and the paint tests now call TokenContrast, as the commit body says.
- fd2633640 (PR 138, Native package card matches the web; 3 hits): moved. The web's inline order URL, item detail line and owed label moved into src/view-rules.mjs so both clients share them. The old native row was replaced by the restyled card.
- baea63c1b (PR 137, Phone install goes through ios-ship; 2 hits): moved. The make phone target and native/phone-app.json went for ios-ship install with tools/ios-ship.json.
- 37d4e7d08 (PR 131, Native masthead painted like the letterhead; 1 hit): on purpose. Debt native-masthead-system-style was closed: the masthead now takes its colours from tokens, with tests.
- 9a96718ce (PR 127, Mac-first install and native masthead counts; 3 hits): on purpose. The TestFlight app-record debt was closed because the record exists and uploads pass. The refund record's native line was rewritten for the shared LiveItems.
- a837e8a29 (no pull request, Merge of the milestones lane; 9 hits): reworded. The conflicts rewrote the debts and the reply record to include lane N9's restore and History. The ManifestApp store line now passes the clock and the version store.
- fce2f3831 (PR 120, Seven native lanes batch; 4 hits): on purpose. Debt n10-photos-unbuilt went because lane N10 landed the photo kit and views (531cd528). The LedgerStore.swift and app.jsx hits have no lines missing from main.
- 93247f685 (no pull request, Merge of the masthead lane; 12 hits): reworded. The debt on native lanes N6 to N9 was rewritten as N6 to N8 landed. The merge also lost the last step of the debt native-ui-tests-not-in-ci. Commit bbf19f12 put it back before the batch merged.
- e38e34527 (no pull request, Merge of the Orphaned lane; 9 hits): reworded. The lanes debt and the screens record's 'still open' line were rewritten once N7 landed. The missing records-page rows are generated and are back at fce2f3831.
- 88a0204a8 (no pull request, Merge of the photos lane; 3 hits): moved. Only rows of the generated records page are missing at this merge. The photo debt files and their rows are present at the batch merge fce2f3831.
- 604db2802 (no pull request, Merge of the sync client lane; 3 hits): reworded. The two 'bundle exports' lines were combined into one that names the press rules and SyncClient's use. The two records-page rows are generated and are back at fce2f3831.
- 78b62438c (PR 112, Apply remote changes unless mid-press; 6 hits): on purpose. A press guard replaced the 10-second idle gate, one open Undo bar no longer holds a reply (owner, 2026-10-21 13:30 CDT, decision auto-apply-happens-now), and the package header became selectable text with a chevron button.
- 573440b80 (no pull request, Merge renumbers a screen claim; 2 hits): reworded. The merge took the order-id branch's cost paragraph and numbered its claim 17a. The older estimate of CI time went, and measured times took its place.
- 4154e1e0e (no pull request, Merge renumbers order-id claim and test group; 9 hits): reworded. Test group 75 became 76 and screen claim 16 became 17, with all 33 case ids under 76. Three rows of the records page for standing debts went, and the batch merge 78b62438c brought them back. A fourth, for a debt whose file was already gone, stayed out.
- a38575fec (PR 109, Lost photo tile is no longer a button; 2 hits): on purpose. The commit body says the tile is now a non-button image, so the hidden span and button title went; the label is on the tile now. The two record lines were updated to five test cases and a measured height proof (PR #109, lost photo batch).
- a029ad8dd (PR 107, Test 47.6 comment rewritten for new photo line; 1 hit): reworded. Test 47.6 and its comment now require the line saying photos could not be read, and the read-as-empty mutant is still named (PR #107, small debts batch). The merge tree equals the batch head, so no conflict fix dropped anything.
- a214855c3 (PR 100, Sync switch: GitHub sync and public seed removed; 35 hits): on purpose. PR #100 (Cloudflare-only sync switch) removed the seed and GitHub sync; the listed records were rewritten, many as retired, and now sit in docs/decisions/, and retired tests carry notes naming the ruling. Main was already in the branch, and the merge tree equals the branch head. Test groups 35 and 45 were retired, each with a note that names the ruling.
- b28c7c3dd (PR 100, Seed removal merged into the sync switch; 6 hits): on purpose. The seed-shown call went with the seed, as the body says, and the record lines were updated for the removed seed and the watchdog that is off. The suite-size status line was replaced and then re-measured green in 4db47bee.
- 358c71fb4 (PR 98, Stray red-case test commit not taken; 1 hit): on purpose. The stray commit 5b270a25 still asserted that a restore keeps the file's save time. The kept tree has the later assert from 8ca073a6, by the owner's 2026-10-14 ruling that a restore stamps a new time.
- 9065a8228 (PR 98, Conflict took main's newer Worker merge status; 1 hit): reworded. The branch's older status line lost to main's newer ruled status, and the debt cite worker-merge-fix-not-deployed was kept on that line. The debt was closed later by 90aeea66 when the fix deployed.
- dfdd283db (PR 97, Save time now rides the synced ledger; 1 hit): on purpose. PR #97 (carry savedAt) reversed test 25.11 and the merge-conflict comments by the owner's 2026-10-14 ruling: the later save time now wins.
- 971e2297a (PR 96, Row-shift check now covers every check-in; 5 hits): on purpose. PR #96 (tally shift, unknown merge keys, weak tests) replaced the first-row-only probe with one that checks in every row. The one app line now clears the earlier cold-send timer before it sets a new one.
- e6419560f (PR 96, Suite size record merged and re-measured; 1 hit): reworded. The older weak-tests figures gave way to the other side's measurement, then cd052a6f re-measured the integration head and kept the history in new words.
- c07ae2728 (PR 95, Spacing moved to the 4px grid; 4 hits): on purpose. PR #95 (4px grid) changed the old paddings and measured comments, and rewrote the not-built and re-measure-pending statuses as built at 528bbde and re-measured at f97e423. The merge tree equals the branch head.
- c4eb9d5e5 (PR 94, Photo viewer became a focus-managed dialog; 3 hits): on purpose. PR #94 (accessibility floor) replaced the inline zoom handlers with a viewer dialog that returns focus to the thumbnail. The screen-check record paragraph was rewritten and extended for the new checks.
- e1ea8aca8 (PR 89, Native now mends damaged lists, not refuses; 1 hit): on purpose. PR #89 (native damaged-ledger copy and mend) built the 2026-10-12 ruling, so the record's old refuse rules and refuse tests were rewritten as mend rules and mend tests. The merge tree equals the branch head.
- 40d01c104 (PR 82, Kept main's records, shell facts added after; 2 hits): reworded. The shell branch's lines gave way to main's text, and the next commit eec68d7d added back the unbuilt CI steps and the web-only 480px note. The new-timeout requirement is in the C2 lane row (PR #82, native shell).
- e17f7fb1a (PR 86, Bottom bar added, GitHub controls left UI; 38 hits): on purpose. PR #86 (bottom bar and Ledger tab) removed the Push, Pull and key controls and moved options to the Ledger tab; retired tests carry notes and the records were rewritten, now in docs/decisions/. The merge tree equals the branch head and no numbered test group vanished.
- 915cbcb81 (PR 85, Probe results line replaced by dated update; 1 hit): reworded. The merge kept main's still-to-run lines, then d5f59f48 added that both probes ran and passed. The record now says so on each probe line (PR #85, Worker probe results).
- 483e0c8b0 (PR 80, Kept main's shell lane row, then updated; 1 hit): reworded. The ledger branch's shell lane row gave way to main's fuller row, and b9583f8e put back the ledger-store-landed mark and moved the key scan into that row (PR #80, native ledger store).
- df037880d (PR 79, Public seed question closed by owner ruling; 1 hit): on purpose. PR #79 (Worker daily snapshots) replaced the open question on the public seed with the owner's 2026-10-11 ruling that it goes. The sync record states the removal now.
- 33915a4cf (PR 72, house UX lanes: counted asks, one-tap assign; 4 hits): on purpose. One-tap assign, asks that name counts, the sort name Cost basis and a 10px floor replaced the old forms. The same change rewrote the Orphaned empty line, dropped the Merge notice's false words, and kept a composer draft across a tab change.
- ad887e5d1 (PR 73, phone bottom bar ruled, mockup record replaced; 1 hit): on purpose. The open 'phone nav waits for a mockup' record went because the owner ruled the bottom bar. PR #73 (bottom bar records) renamed it to docs/decisions/phone-nav-is-bottom-bar.md and rewrote it as the ruling.
- ac82bc7a1 (PR 71, seed guard record marked built; 1 hit): reworded. PR #71 (seed guard landed) rewrote the status line from 'not built' to 'built'. The record was later retired with the public seed.
- d73cf53b7 (PR 69, overlay panels take the paper fill; 1 hit): on purpose. PR #69 (UX rulings records) replaced the no-fill rule with a paper-fill default for overlay panels, and said the old rule is superseded. The record is now docs/decisions/head-panels-carry-paper-fill.md, and the owner later confirmed the fill.
- 44696bf5c (PR 64, tally, sort and filter rules move out; 9 hits): moved. PR #64 (second view-rules move) moved the tally, sort, filter and refund rules from src/app.jsx into src/view-rules.mjs. The records named in the hits are now under docs/decisions/.
- 049c3dbe7 (PR 63, CSV parser and grouping rules move out; 3 hits): moved. PR #63 (first view-rules move) moved the CSV helpers and parser into src/view-rules.mjs. The one helper not carried over, pickColumn, had no caller.
- f6e72eb90 (PR 62, palette moves to the shared tokens file; 5 hits): moved. PR #62 (shared palette) moved the colour table to shared/tokens.json. The reasons in its comments are in the records for the parchment palette, gold and silver, and the record pins now name the JSON file.
- b3c6be605 (PR 54, app syncs through the Cloudflare server; 6 hits): reworded. PR #54 (sync stage 4b) rewrote the push, merge, seed and advisory lines to add the Worker path. The GitHub path and seed guard stay, and the advisory cases are renumbered with the Worker case added.
- 62809dd7a (PR 53, later change wins and deletes leave tombstones; 4 hits): on purpose. PR #53 (sync stage 4a) built the timed un-check, so the open un-check record closed. The merge-only-adds record was renamed to merge-later-change-wins by owner ruling, and tests 4.5 and 20.3 now count live envelopes only.
- 8b4e4d824 (PR 47, harden the group 47 photo and grid tests; 2 hits): reworded. PR #47 (group 47 test gaps) rewrote the grid span checks to literal expected values, in the same tests 47.3 and 47.4. It also added tests 47.5 to 47.7, so the record no longer says the photo survey is unpinned.
- 81d1db802 (PR 45, split bundled records into one per ruling; 7 hits): moved. PR #45 (record split) deleted the design, feature map, test group, harness and version tier records and put their rulings into single records. A sentence comparison and spot greps found the content reworded there; dropped text was pointers, counts, condensed coverage notes and stale Sync cell lines.
- a6439c299 (no pull request, feature map merge conflict in record split; 1 hit): moved. The merge deleted the feature map, and its group 36 sentence is now in three records: armed Reset (36.1 to 36.4), History grid (36.5 to 36.7) and the 16px key field (36.8). The History grid claim was corrected from Sync.
- 4995eb15f (PR 43, invariants cited by slug and pinned by tests; 1 hit): reworded. The checker gained a sixth claim, so its header says Six. Its comment on hyphens was put right in check-records.mjs.
- 7c4b58a0d (PR 32, compliance fixes drop the full-history checkout; 1 hit): on purpose. PR #32 (compliance fixes) removed the quoted-text check that needed two old commits, so the full-history fetch and its comment went. The note that the index check was off went because the index had been written.
- 8a77174f9 (PR 24, split CLAUDE.md into records, drop stale watchdog; 7 hits): moved. PR #24 (rules into records) deleted the watchdog workflow here because it had moved to the private data repo. CLAUDE.md's text went into records, and two paragraphs that repeated the global rules were cut, as the new CLAUDE.md says.
- 5841e9eef (no pull request, keep photo ids and stop backup stalling; 3 hits): on purpose. The body says why: a push no longer waits on a draft or an undo, and the false claim that a restore is local was rewritten. Test 39.15 was flipped because an armed Reset now closes the panels.
- c01bfd19f (no pull request, fix silent sync failures and early sha write; 2 hits): on purpose. The lines were rewritten in place by the fixes the body lists: unknown remote info no longer reads as no key, being behind raises the line, and an armed Restore now blocks auto sync.
- 5934226a1 (no pull request, merge versions and silent sync into ruled head; 17 hits): on purpose. The merge wrote its work again in main's new head, and took main's side in four places with no word on it. Two later commits, 12e87218 and 963d86db, removed the notice, the Merge control and the resume merge. The fourth place, the head gate's `versionList.length > 0`, does no harm, because the web always sets `window.remote`. So nothing wanted is missing.
- b73296e87 (no pull request, sync runs itself, toggle and notice removed; 2 hits): on purpose. The body says the Auto-push toggle and behind notice are removed and the resume merges by itself. The other lines were rewritten to carry the quiet merge.
- 9f762dafa (no pull request, merge main into the order stamps branch; 3 hits): reworded. The body says the stamp group was renumbered from 36 to 37 and the old chip helper replaced. No test label from either parent is missing once numbers are ignored, and no rule sentence in CLAUDE.md is lost.
- f1a36e883 (no pull request, merge of main joins the unproven feature list; 1 hit): reworded. The merge commit edited CLAUDE.md by hand: it added the two-device merge and auto-push to the unproven list. The camera and resume caveats stayed.
- 85105facd (no pull request, two-device merge and auto-push; 1 hit): moved. The line-item union moved into mergeItems in src/merge-rules.mjs and the payload check into parseLedger in src/app.jsx. The backup, photo and status code was rewritten in place.
- fb2556bce (no pull request, rebuild the controls as the ruled head; 5 hits): on purpose. The body says the old chips, selects and three-row toolbar were rebuilt, and CLAUDE.md's toolbar section was replaced by a ruled head section. The Sync disclosure stays, and the chip width reason lives on as a code comment.
- 2100b0006 (no pull request, back the ledger up to GitHub; 2 hits): on purpose. The body says the old photo id rule on restore was replaced and Backup moved behind the Sync disclosure. Reset now arms through the shared helper.
- 416164ba6 (no pull request, rework the controls into three grouped rows; 2 hits): reworded. The body says the control region was rebuilt into rows with shared styles. The date chips, hidden count and canceled link were re-indented or rewritten and are still in the file.
- 67f9f99c2 (no pull request, add Mystery mail as a third view; 1 hit): reworded. The three lines were rewrapped or re-indented for the new view. The view switch, notice dismiss and canceled list are all still there.

## Every dropped line stands

- 3237f03b1 (no pull request, Merge origin/main into lane/mailaudit-ci-rows; 2 hits): moved.
- ef5c5c37c (PR 481, Native: show the web's sync advisory lines on the working screens; 1 hit): moved.
- 58c82710d (no pull request, Merge remote-tracking branch 'origin/main' into lane/native-sync-lines; 2 hits): moved.
- dcc6dc537 (PR 463, Name the gmail page as triage's current waiting page; 1 hit): moved.
- 110d0fa32 (no pull request, Merge title-case-build into duo-hand-picks; 3 hits): moved.
- 04678783d (no pull request, Merge hand-order-line-tests2 into duo-hand-picks; 3 hits): moved.
- fa97fc279 (PR 421, Add the Find pill and Packages search to the native app; 1 hit): moved.
- 39d73d41a (PR 440, Stamp editor: no chip stamps as Other when the note has text; 1 hit): moved.
- ac1a2c539 (no pull request, Merge main into the Find pill branch; 1 hit): moved.
- abe472e5b (no pull request, Merge main into native-data-risk; 1 hit): moved.
- 0a0a012c5 (no pull request, Merge main into the Find pill branch; 1 hit): moved.
- fc0f889fa (no pull request, Merge origin/main into the Find pill lane; 2 hits): moved.
- c83195f30 (PR 414, Repo refs move to the swlshiv org; 1 hit): moved.
- b0aedbbf8 (PR 409, Undo restores the check-in time (debt mark-all-undo-keeps-checkin); 1 hit): moved.
- 7c3c1bfef (no pull request, Merge main into screens-three-forms; 1 hit): moved.
- 5959ae75c (PR 391, Tracking updates reach every device: per-line trackingAt stamp (item 94); 1 hit): moved.
- 6947a5535 (no pull request, Merge origin/main into tracking-stamp-records; 1 hit): moved.
- 2908cc6fe (no pull request, Merge the Markdown citation re-point, and use the owner's term; 4 hits): moved.
- 752f3cd76 (no pull request, Merge remote-tracking branch 'origin/main' into duo-post-pins; 2 hits): moved.
- abbcdee54 (PR 360, Records note: bind flagged prose lines, move a debt-file note; 1 hit): moved.
- cae02e050 (PR 351, Record owner rulings for waiting items 39 and 63; 1 hit): moved.
- e3f9f9e2c (PR 356, Records note after 342 and 350; 1 hit): moved.
- 37e69e70f (PR 330, Bring rule text level with its decisions (child gap); 1 hit): moved.
- bbdf22681 (PR 323, Batch ci-shards-1; 2 hits): moved.
- 1def228c8 (no pull request, Batch 38: merge duo-held-chip-retire; 1 hit): moved.
- abc41caf1 (PR 262, Batch three-lanes-24: orders debt records, ste-lint pin, TestFlight from CI (PRs 259,; 1 hit): moved.
- f548ac22b (no pull request, Merge origin/main into pin-merge-summary; 2 hits): moved.
- 620db0dd1 (no pull request, Merge commit '481b8b7' into batch/step7-cells-18; 2 hits): moved.
- 4fe3fc030 (no pull request, Merge origin/main into step7-build; 1 hit): moved.
- 762b90b54 (PR 171, Roll mailaudit out to the shared layout; 1 hit): moved.
- 5f6a0ed9d (PR 159, Duo wave 3: spread tabs and Card in Hand; 1 hit): moved.
- 9415d53ab (no pull request, Merge remote-tracking branch 'origin/main' into duo-spine-shell-s; 2 hits): moved.
- 13e3f15b6 (no pull request, Merge remote-tracking branch 'origin/main' into step5-merge; 2 hits): moved.
- ef6c6a36d (PR 145, records: Duo round 2 answers and fold measure; 1 hit): moved.
- 698a16881 (no pull request, Merge remote-tracking branch 'origin/step4-polish' into step4-polish-b2; 1 hit): moved.
- 00957b683 (PR 141, Ship to TestFlight with ios-ship; 1 hit): moved.
- 802615c73 (no pull request, Merge native/n6-tally into batch/native-seven; 4 hits): moved.
- 3997ee9e8 (PR 109, batch: lost photo warns after 7 days (#104, #108); 1 hit): moved.
- 6a9e8ce15 (PR 98, records: debts/ holds every known gap and to-do; 1 hit): moved.
- eb482783b (PR 87, test(web): red cases for a damaged saved list on load; 1 hit): moved.
- 3bc4c60da (PR 82, test(n5): red tests for the native shell and Packages; 1 hit): moved.
- d50ab28f3 (no pull request, Merge main (W2a photo route) into W3a snapshots; 1 hit): moved.
- bde8113d4 (no pull request, Merge remote-tracking branch 'origin/test/parser-rejects-ebay' into; 2 hits): moved.
- 507ab47d2 (no pull request, Measure the backup by agreement, not by who wrote last; 1 hit): moved.
- 52ed61d87 (no pull request, Reserve the save indicator's slot, so a check-in stops moving the list; 1 hit): moved.
- 40b67e87d (no pull request, Give the sync line a way back out; 1 hit): moved.
- 576b942ec (no pull request, Keep saved versions, and a way back to one from the phone; 2 hits): moved.
- 703ec9ee9 (no pull request, Carry a search hit back to its whole order; 1 hit): moved.
