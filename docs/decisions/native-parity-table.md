# Each feature has one scope in the native rebuild

Kind: build

Plan: docs/decisions/native-parity-table.md#rows-with-one-scope (web)

Plan: docs/decisions/native-parity-table.md#both-clients (native)

**Status:** ruled. The owner ruled on 2026-10-11 to follow Degen's D32 rule, and accepted the defaults below with "all seem fine". The native client is under way, and `native-build-lanes` names the lanes that have landed.

Every feature has one scope: both clients, web-only or native-only. A feature that both clients need has one home for its logic, and each client draws its own screen. The lanes in `native-build-lanes` name the native test for each feature.

**Holds while:** the index (CLAUDE.md and `.claude/rules/`) lists no view or control that this record does not cover, and a change to a behaviour in the audit table rewrites its row in the same pull request.

**Pinned by:** native/ManifestKit/Tests/ManifestKitTests/PhotoSyncTests.swift (its header names this rule; the native job runs it).

## Both clients

Each client draws its own screen. The logic has one home, see `rules-run-in-javascriptcore`.

- Packages, Tally and Orphaned, and the bottom bar that switches between them (`phone-nav-is-bottom-bar`).
- Search, Showing, the date filter, the six Tally sort keys and the package sort. Native has one Showing for Packages and Tally, in the Filters popover, in the place of the Tally's own hide-received toggle; `PackagesShowingTests`, `PackagesShowingAPITests` and `TallyModelTests` test it. Native has the date filter and the package sort in the same popover. Native Tally has its own search, in the Find pill at its foot, and the six sort keys, tested in `TallyModelTests` and `TallyUITests`. Native Packages has search, the Find pill, tested in `PackagesQueryTests` and `FindPillUITests`. Debt: `native-filters-tally-only`.
- Lost-mail flags, outstanding value per level, and canceled orders.
- The Packages card header: the order id is a link to the TCGplayer order search, and the header text selects. The owner ruled on 2026-10-21 that native gets it, see `order-id-button-stops-propagate`. The web app has it, and the native card has it since N15.
- Check-in and un-check, the steppers and the bulk row.
- Envelopes: record, edit, discard (a tombstone), assign, undo, and candidates with ties, with refunded packages out of every candidate. `OrphanedModel` (lane N7 (the Orphaned composer lane)) builds all of these. The photos are in the Photos section below.
- Stamps: the tombstone, a refund that leaves every count, and the stamped filter.
- Worker sync: POST, GET, the WebSocket, the press gate, resume, and the sync advisory lines. `SyncClient` (lane N4a (the sync client lane)) covers POST and GET. Lane N4b (the sync post-timer and socket lane) built the WebSocket, the press gate, resume and the POST timer after a local save. It wired the client into the app and drew the first two lines, 401 and 413 (orchestrator assignment 2026-10-21, process-only). Debts: `native-sync-live-unrun` and `native-sync-glue-unpinned`.
- Backup export, the masthead and ruled head, the palette, Cochin and monospace type, and motion with reduced motion. Lane N8 (the masthead and backup lane) built the Backup export, and the masthead with its tallies, save slot and reduced motion. It built nothing else in this line. Lane N18 (the masthead-on-every-tab lane) put the masthead on every tab. The Backup file holds no photos. Debts: `native-compose-is-one-fade` and `native-backup-has-no-photos`.
- Envelope photo capture, the 2000px downscale at JPEG 0.8, the 56pt tiles and the modal viewer. Photo sync for both clients runs through the Worker photo route, see `sync-revamp-cloudflare`. Native has the photo kit and its views (lane N10 (the photo lane)), and the HTTP photo transport (lane N4b). The Orphaned screen and the Ledger Sync panel call them.
- Milestones of local versions. Native saves them, prunes them by the same rule as the web app, lists them, and restores one. The owner ruled on 2026-10-11: "yeah list and restore". Lane N9 (the version store lane) built it, see N9 notes in `native-build-lanes`.

## Rows with one scope

| Feature | Scope | Reason |
|---|---|---|
| Public seed (`window.seed`) | web-only | It served site visitors, and visitors do not use native. It is gone: the owner ruled it out on 2026-10-11, and `82e45d4` (build: remove the public seed) (public-seed removal commit) removed it, see `worker-keeps-snapshots`. |
| GitHub mirror to the data branch, and History from the branch | web-only, until lane W3 ships | They need a GitHub token. Native never holds one. Worker snapshots replace both for both clients. |
| GitHub sync path: pull, push, sha, peek | web-only | Cloudflare retires it. The two-tap confirms left the UI on 2026-10-12. Native never had it. |
| Photo sync through the GitHub Contents API | web-only | The Worker photo route replaces it for both clients. |
| CSV import and the upload zone | web-only | A port gives `parser-filters` a second home, see `csv-import-stays-web`. |
| Restore from a backup file | web-only | The web path stays the one recovery tool. |
| Key paste field, the `#k=` link, the 16px key field | web-only | Native takes the key by URL into the Keychain, see `native-key-via-url-scheme`. |
| The `mailday:` namespace and the frozen storage keys | web-only | They are web storage. Native has its own frozen file names, see `native-files-are-frozen`. |
| check:build, check:seed, the favicon and theme-color | web-only | They are Pages artifacts. |
| Keychain key, class AfterFirstUnlockThisDeviceOnly | native-only | The rebuild ruling asks for it. |
| URL-scheme key intake | native-only | It delivers the key with no typing. |
| Ledger file in Application Support | native-only | The WebKit storage eviction rule does not apply to it. |
| scenePhase resume and the camera usage string | native-only | They are platform plumbing. The usage string is in Info.plist. |
| Photo blobs as files in the `photos` folder | native-only | The web app keeps them in IndexedDB. Native keeps one file per blob beside the ledger, see `native-files-are-frozen`. |
| Duo two-page view: Card in Hand, the tab bar and the fold layout | native-only | The two pages read the Duo fold through a native API. See `duo-card-in-hand`. |
| Refocus on Find after a check-in, and its Keep typing setting | native-only | The owner asked for it on the phone. The web refocuses nothing. See `find-refocus-after-check-in`. |

## Parity audit

The web app is the default, and the Web column is the target. The table was read from the code at main commit `037cd591` (Merge pull request #423 from swlshiv/claude/csv-double-unescape) (merge of PR #423 (Decode CSV entities in one pass, with the same output), CSV unescape) on 2026-11-29 CST. The Filters popover, Find pill, Canceled, Stamped and sort rows were re-read on 2026-12-09 CST from the Filters popover build, which is not on main yet. Nothing was built or run, so a row about runtime behaviour is unproven on a device. The three Packages search rows are the exception: they describe the Find pill, run in the simulator on 2026-11-29. The Showing, empty-message and keyboard rows were read from the code that added them, not from `037cd591`. The owner asked for it on 2026-11-29 02:41 CST: "i think in general the ios swift app is not fully built vs the website/web-app, please definitely verify that you kept a similar spine while having to pivot for whatever ios only stuff you had to".

Classes:

- **Same.** Native keeps the web behaviour.
- **Purpose.** Native differs, and the record in the last column allows the difference.
- **Open.** Native differs, and the question to the owner is open.
- **Gap.** Native differs, and no ruling or record allows it. A bare builder or orchestrator default counts as a gap.
- **Missing.** Native has no counterpart.

"On 238" means draft PR 238 (restyle step 8, branch `step8-build`) holds a version that is not on main. The branch is behind main, and its merge readiness is unread.

The last column names the record or the debt. A dash means the gap has no debt, because the owner is unlikely to hit it in normal use. That row is its home.

### App frame and masthead

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| First screen | Opens on Packages. | Same. | Same | `phone-nav-is-bottom-bar` |
| Bottom bar | Four tabs, with a count badge on Orphaned. | Same tabs and badge. | Same | `phone-nav-is-bottom-bar` |
| Bar look, icons, Duo bar | Floating glass capsule. | The system tab bar, and its own bar on the open Duo. | Purpose | `phone-nav-is-bottom-bar` |
| Light only, reduced motion, app name | Parchment only. CH Post. | Same. | Same | `design-parchment-ledger` |
| Text size | Fixed sizes. | Follows Dynamic Type. Some rows clip. | Gap | `native-axl-rows-break` |
| Letterhead, tallies, count line, missing line | One letterhead with the figures. | Same figures, no date range. | Same | `masthead-is-one-letterhead` |
| Running head | Pins the figures on scroll. | Pins them. Clips at large text and large counts. | Gap | `native-masthead-axl-clips`, `native-count-line-clips` |
| Letterhead opening motion | Ordered beats. | One fade. | Gap | `native-compose-is-one-fade` |
| Progress bar | Turns green a beat after the width, with a sheen. | Colour changes with the width. | Gap | `native-motion-unbuilt` |
| Save slot | Moves on every state change. | Skips Reset, restore and a sync reply. | Gap | — |
| Loading screen | "Opening the ledger…" | System font, no ellipsis. | Gap | — |
| Damaged ledger | Says what to do. A restore revives the app. | Raw error on three tabs until a relaunch. | Gap | — |
| Dropped-entries notice | Every view, on load and on a sync reply, with a dismiss. | Packages only, on load, with no dismiss. | Gap | `native-ledger-is-raw-json`, `native-kept-copy-has-no-route` |
| First run with no ledger | Upload zone on each tab. | Packages is blank. Tally says "Nothing to show." No setup help. | Gap | — |
| Duo two-page layout and Card in Hand | None. | Two pages on the open Duo. Packages keeps every control. | Purpose | `duo-card-in-hand` |

### Packages

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Package grouping and header figures | One card per order and seller. Pill, bar and refund pill. | Same, from the shared rules. | Same | `packages-group-by-order-seller` |
| Seller and date text | Seller ends in an ellipsis. | Selectable. The seller shrinks, then truncates. | Purpose | `order-id-button-stops-propagate` |
| Order id link | Opens the TCGplayer order search. | Same. | Same | `order-id-button-stops-propagate` |
| Collapse a card | A done card starts closed. A header tap opens or closes it. | No collapse. Every line always shows. | Missing | `native-card-no-collapse` |
| Tap an item row | The whole row checks in. | Same, Tally rows too. The stepper row and order id line take no row tap. On Card in Hand only the box checks in. | Same | — |
| Check, un-check, partial | One rule picks the count. | Same rule. The done state is worked out in Swift. | Same | `native-card-state-in-swift` |
| Stepper | One copy more or fewer. | Same. | Same | `native-sync-tally-rules-in-swift` |
| Read a Tally check-in | One shared state. | Packages counts from the store, and reads the ledger again when its tab comes back. A Tally check-in shows there. | Same | `three-views-share-one-switch` |
| Item name | Two lines at most. | No line limit. | Gap | — |
| Lost-mail flag | "may be lost" from 14 days, then "refund window closing". | Date only. | Missing | `native-card-lost-flags-unbuilt` |
| Tracked or untracked mark | On the date line. | None. | Missing | `native-card-lost-flags-unbuilt` |
| Mark All Received, Clear Check-ins | One tap, beside Stamp. | Own row. Clear takes two taps. Mark all offers Undo. | Open | `native-bulk-check-in` |
| Stamp button, band, editor | Six kinds and a note. | Same. The note holds two lines. | Purpose | `stamp-band-opens-the-editor` |
| Remove stamp | Two taps, in place, Cancel takes focus. | Two taps in a panel below. A reason is recorded, with no owner ruling. | Gap | `stamp-band-opens-the-editor` |
| First focus on Cancel | Every armed ask. | Same. | Same | `armed-reset-takes-the-row` |
| Stamped filter | A row of the Filters popover, only while a stamp exists. | The same row, on Packages only, only while a stamp exists. | Same | `stamp-band-opens-the-editor`, `stamped-filter-on-the-pipeline` |
| Refunded package leaves the lists | Yes. | Yes. | Same | `a-refund-leaves-every-count` |
| Canceled count and list | A Ledger card that opens a Canceled page. | The same card, shown at 0 and hidden on an empty ledger, and the same page. | Same | `canceled-orders-leave-the-list` |
| Failed check-in message | The save slot says it. | Save slot and a bar in the system font. | Gap | `checkin-error-bar-is-sans` |
| Everything-received message | "Everything here has been checked in." | Same, from `PackagesModel.emptyLine`. | Same | `ruled-head-showing-unreceived` |
| Card motion | Drawn tick, ordered card opening, gold sweep, landing stamps. | None. | Missing | `native-motion-unbuilt` |

### Search, filters and sort

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Search on Packages | Name, set, seller, order id, stamp. | The Find pill, through the same shared rule. | Same | `search-filters-inside-package` |
| "+N more lines" and the way back | A matched package can show all lines. | "Show All" and "Back to Matches" on a cut card. | Same | `search-filters-inside-package` |
| No-match message on Packages | "No cards match that search." with Clear Search. | The same, scrolled above the keyboard. | Same | `search-filters-inside-package` |
| Search on Tally | Floating pill above the bar. One query for both views. | The Find pill at the foot, as on Packages, hidden on an empty ledger. Its own query, apart from Packages'. | Gap | `native-filters-tally-only` |
| Search keyboard on Tally | No special handling. | Return closes it. No autocorrect. | Gap | — |
| Keyboard after a check-in | No focus call. | Find takes the keys and selects the query, if the pill held the keys when the press saved. Keep typing turns it off. | Purpose | `find-refocus-after-check-in` |
| Hide received | Packages and Tally share one state. Starts on unreceived. | Same. | Same | `ruled-head-showing-unreceived` |
| Showing resets after 60 s away | Yes, with the just-checked rows. | Same. | Same | `ruled-head-resume-is-reopening` |
| Just-checked rows stay | Until the query, filter or view changes. | Same on Packages and Tally. A Tally bulk press has its own row below. | Same | `ruled-head-showing-unreceived` |
| Orders from (date filter) | Seven ranges, months and exact dates. | The same, in the Filters popover, saved in the ledger. | Same | `date-filter-spans-ledger-views` |
| Package sort | Five keys, saved, swaps with the view. | Five keys in the Filters popover, saved in the ledger. | Same | `package-sort-swaps-with-view` |
| Tally sort keys | Six keys. | Six keys in the Filters popover, saved in the ledger. | Same | `tally-sort-keys-are-six` |

### Tally

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Product rows, figures, edge bar, counts | One row per name, with cost and what is left. | Same. | Same | `tally-pools-on-the-exact-name` |
| Search and hide never change counts | Yes. | Yes. | Same | `search-hide-keep-tally-counts` |
| Expand a row, list every copy | Newest first. | Same. | Same | `tally-row-lists-its-copies` |
| Open row after a tab change | Closes. | Likely stays open (inferred). | Gap | — |
| Copy detail line | A dash when empty. | Blank. | Gap | — |
| Lost-mail flag on a copy | Yes. | None. | Missing | `native-tally-copy-no-flags` |
| Order id on a copy | Opens the whole order in Packages. | Plain text. On 238. | Missing | `native-tally-copy-no-flags` |
| Mark all and Clear on a row | One tap. | Two-tap Clear, Undo. Rows stay shown after Mark all. | Open | `native-bulk-check-in` |
| Order of rows during check-ins | Held until the view reorders on purpose. A Packages bulk press keeps it. | Held on Tally. A Packages bulk press or stamp re-sorts. | Gap | `native-tally-resorts-on-return` |
| No-match and empty messages | "No items match that search." | Other words. An empty ledger says "Nothing to show." | Gap | — |
| Failed save message | The save slot only. | Adds a Cochin bar. | Gap | — |
| Row motion | Arrow turn, ordered opening, fades. | None. | Missing | `native-motion-unbuilt` |

### Orphaned

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Record button, composer, suggestions, add, steppers | One composer. Six suggestions. | Same. | Same | `orphan-entry-takes-one-input` |
| Card name keyboard | No autocorrect, capital words. | Same. | Same | `orphan-entry-takes-one-input` |
| "Add as typed" | Hidden when the name matches after normalizing. | Same. | Same | `envelope-names-match-normname` |
| Note value | One line, trimmed. | No line break, trimmed. The field is two lines tall. | Same | `composer-fields-two-lines` |
| Save button | "Save Changes" on an edit. Says why it is off. | Same, the reason as a VoiceOver hint. | Same | `orphan-entry-takes-one-input` |
| Two-line name and note fields | One line. | Two lines. | Purpose | `composer-fields-two-lines` |
| Drag on the list hides the keys | None. | Yes. | Purpose | `ux-house-rules-govern` |
| Save row held above the keys | None. | Yes. | Purpose | `no-layout-shift-under-pointer` |
| Cancel keeps the draft. Save checks nothing in. | Yes. | Yes. | Same | `orphan-entry-takes-one-input` |
| Composer after a tab change | Closes. Reopens only a changed draft. | Stays open. | Gap | — |
| Reset or restore and open drafts | Cleared. | Kept. | Open | `orphan-entry-takes-one-input` |
| Sync reply while composing | Held. | Applies. A later Save writes the old draft over it. | Gap | `native-apply-no-holds` |
| Envelope list | Newest first, with date, cards, note and Edit. | Same. | Same | `new-envelope-ends-an-envelope` |
| Discard ask | Second tap re-arms for 4 s. Cancel takes focus. | Second tap closes it. Cancel takes focus. | Gap | — |
| Discard panel place | Hangs below the row. | Covers the envelope header. | Gap | `native-discard-panel-covers-head` |
| Discard record left behind | Clears the note and other fields. | Keeps them. | Gap | — |
| Candidates | Ranked, ties shown, no date filter, refunded left out. | Same. | Same | `candidates-skip-date-filter` |
| Emphasis on a tied exact fit | Shown in green and bold. | No emphasis, as the invariant says. | Purpose | `orphaned-mail-never-decides` |
| Candidate meta line | One line. | Wraps. | Purpose | `native-candidate-lines-wrap` |
| Candidate seller | Ellipsis at full size. | Shrinks to half size. | Gap | — |
| Assign, recorded cards only, Undo bar | One tap, Undo in place. | Same. | Same | `assign-checks-recorded-cards` |
| Undo after the envelope changed | Refused. | Same. | Same | `undo-removes-only-its-delta` |
| Undo after Reset or restore | Cleared. | Same. | Same | `undo-removes-only-its-delta` |
| Colours, tab badge, count line, empty line | By meaning. | Same. An empty Save keeps the system disabled look. | Same | `orphaned-colours-by-meaning` |
| Composer contrast and flag audits | Checked on the web. | Open audit findings. | Gap | `orphaned-composer-contrast`, `native-orphaned-colours-unbuilt` |
| Large text header, Undo padding | Fit. | Header breaks mid-word. Undo pads less. | Gap | `native-axl-rows-break`, `native-undo-notice-padding` |
| Error bar | None. | A bar on this view. | Gap | — |
| Merge notice and damaged-load line | Shown here. | Not shown. | Missing | `native-merge-notice-unbuilt` |

### Photos

The Orphaned screen and the Ledger Sync panel reach the photo features. A row marked Missing or Gap is still open.

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Take or pick a label photo | Camera or library. | Camera by tap, library by hold, in the composer. | Same | — |
| Photos on an unsaved draft, remove a photo | Yes. | A draft strip with Remove, saved with the envelope. | Same | — |
| Downscale to 2000px | Yes. | Yes, 2000px at JPEG 0.8. | Same | — |
| Tiles and viewer | 56px tiles, modal viewer. | 56pt tiles on an envelope card and a draft, and a modal viewer over the whole window. | Same | `native-photo-viewer-unpinned`, `native-photo-strip-unpinned` |
| Lost-photo tile | After 7 days. | After 7 days, on the envelope card. | Same | `lost-photo-clock-is-envelope-age`, `lost-tile-waits-for-first-post` |
| Upload and download | After each sync, with retry. | A push after each applied reply, and a pull before each apply. A failed download is not retried. | Gap | `failed-photo-download-no-retry` |
| Progress, messages, advisory | Shown. | The Stop bar (Sending or Fetching, with a count) and the photo message show in the Ledger Sync panel. The unreadable-photos line shows on the working screens. | Same | `ruled-head-one-advisory-entrance` |
| Sweep, and Reset removes photo files | Yes. | A sweep drops unused photos. A composer draft and its photos outlive a Reset or a restore, where the web drops them. | Gap | `native-photo-sweep-unbuilt` |
| Stored-photo line, Backup with photos | Yes. | None. | Missing | `native-backup-has-no-photos` |

### Ledger tab and data

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Groups, History and Sync close each other | Yes. | Yes. | Same | `ledger-tab-holds-options` |
| Showing, Sorted by, Orders from | In the Filters popover by the Find pill. | The same. Keep typing is on the Ledger tab, in the Find group. | Same | `ledger-tab-holds-options` |
| CSV import and upload zone | Yes. | None. New orders arrive by sync. | Purpose | `csv-import-stays-web` |
| Backup export | A file download. | The share sheet, same file. | Same | `native-backup-ui-unpinned`, `native-backup-web-restore-unrun` |
| Restore from a file | Yes. | None. | Purpose | `native-parity-table` |
| Reset ask | Names the card count. Lapses after 4 s. | Same. | Same | `armed-reset-takes-the-row` |
| Restore a saved version | Two taps, 4 s lapse. | Same. | Same | `armed-reset-takes-the-row` |
| A sync reply while an ask is armed | Held. | Applies, so the shown count can go stale. | Gap | `native-apply-no-holds` |
| Reset with no saved version | Runs, with a banner. | Refuses. | Purpose | `milestones-taken-before-risk` |
| Kinds of saved version | Check-ins and milestones. | Milestones only. | Gap | `native-build-lanes` |
| History row time | Short time. | System date style. | Gap | — |
| Version detail line | Lines and check-ins against now. | None. | Missing | `native-ledger-tab-unbuilt` |
| Stored-versions line, restore success notice | Shown. | None. | Missing | — |
| Older versions from the branch | Yes. | None. | Purpose | `native-parity-table` |
| Recent actions and their Undo | A list on the Ledger tab. | The same, with rows of 72 pt and labels of 11 pt. Card in Hand logs one count entry per line. | Same | `recent-checks-can-be-undone` |

### Sync

| Feature | Web (target) | Native | Class | Record or debt |
|---|---|---|---|---|
| Automatic sync | Post on change, pull on return, socket. | Same. | Same | `native-reply-waits-generation`, `native-sync-live-unrun` |
| Server and Last sync rows | Shown. | Same. | Same | `sync-panel-is-two-column-grid` |
| Key entry | Paste box and a link. | A link into the Keychain. | Purpose | `native-key-via-url-scheme` |
| Result of a key link | Says saved or invalid. | Log only. | Gap | — |
| Refused-key and too-large lines | Tap opens the fix. | Same words. The panel offers no fix. | Gap | `native-sync-glue-unpinned` |
| No key, unreachable, refused shape, stale for a day, unreadable photos | An advisory line on every working view. | The same lines. The no-key line has no "tap to paste it", and a line waits for a press to end. | Purpose | `ruled-head-one-advisory-entrance` |
| Sync row on an unopened ledger | Shown. | Hidden, and no sync starts. | Gap | — |
| Merge notice | Says what a reply added and removed. | Text built, never shown. | Missing | `native-merge-notice-unbuilt` |
| Rows stay put when a reply applies | The view holds its place. | No anchor. The shift is unmeasured. | Gap | `native-apply-no-holds` |

### Copy that differs

| Place | Web (target) | Native |
|---|---|---|
| Check box label | "Mark as received", "Mark as not received" | "Check in" and the name, "Undo check in" and the name |
| Order link label | Says it opens in a new tab. | No such words. |
| Search label | "Search cards, sets, sellers and order ids" | "Search" |
| Tally no match | "No items match that search." | "No product matches this search." |
| Dropped entries | "the original is in History" | "the original is kept on this device" |
| Ledger will not open | Names History and Backup. | "The ledger could not be opened." and the raw error |
| Versions unreadable | "Saved versions can't be read on this device right now." | "The versions on this device could not be read." |
| Reset or restore failure | Says a Reset or restore would not be undoable. | "The ledger could not be reset." or "That version could not be restored." |
| Envelope note placeholder | Ends "mailer type…" | Ends "mailer…" |
| Envelope note label | "Envelope note" | "Note" |
| Stepper at one | "One fewer" and the name | "Remove" and the name |

## See also

- `native-swift-rebuild` — the ruling that makes this table necessary.
- `native-build-lanes` — the lanes and the tests for each row.
- `storage-keys-are-frozen` — the web rule that native-only file names mirror.
