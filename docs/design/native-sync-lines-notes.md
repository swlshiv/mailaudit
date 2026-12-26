# Sync lines on the working screens

Mockup: `native-sync-lines.html`. Decision: `ruled-head-one-advisory-entrance`. It closes the debt on the missing native lines.
Designer kind: informed (the brief names no kind). This is a port: the web's behaviour is the default.

Deep links: `#s=lines`, `#s=screens`, `#s=wrap`, `#s=arrive`, `#s=ledger`. On `#s=screens`, add `&line=` with `server`, `key-refused`, `too-big`, `bad-shape`, `photos-unreadable`, `sync-key`, `stale`, `healthy` or `panel-open`, and `&tab=` with `packages`, `tally` or `orphaned`. `&t=dark` or `&t=light` sets the page chrome only. No hash shows all.

Focus ids for the waiting page: `focus-float` and `focus-inlist` (item 5).

## Build target

The line stays in the list, on every form, as the web and main draw it. Rows may move when it arrives or leaves, as on the web. No scroll hold and no floating line are built. Items 4 and 5 are proposals, sent to the owner through triage, and the mockup's float frames (`focus-float`) are not the design to review against. `focus-inlist` is. The press wait in item 4 is built.

## Sizes and sources

- `layout.py devices` gives `unknown` for this repo. The Duo sizes are from the measurement `duo-fold-and-keyboard`: folded 466 by 678 pt, open 951 by 669 pt, fold at 455.5 to 495.5 pt. The 375 pt width is the brief's and `SyncAdvisoryUITests.column`. Its frame is a crop, because no height is written for it.
- The status bar is unmeasured. It is drawn at 20 pt, as the other Duo mockups draw it. Masthead and row heights are estimates.
- Theme: light only, because the native app is held to light (`design-parchment-ledger`). The page chrome follows dark.
- Each caption prints readings from the drawing (Chromium, Cochin). They are not simulator measurements. The AX3 frame scales only the line, by an estimated factor.
- Apple pages read 2026-12-23, each answered 200: Accessibility (44x44 pt default control, 11 pt minimum text, text to at least 200 percent), Buttons (44x44 pt hit region), Typography, Layout (respect the safe areas).

## What the web does

- `syncBroken` (`src/app.jsx`) picks one cause. Order: the last call's code (`server`, `key-refused`, `too-big` or `bad-shape`), `photos-unreadable`, `sync-key`, `stale`. `syncSays` gives the words. The `mdl-adv` button closes History, opens Sync and goes to the Ledger tab.
- The line is in the page's flow, under the masthead, with 16 px below it. It has no line limit.
- **When the line arrives or leaves, the web does not hold the rows.** The scroll correction (`anchorRef`, `pickAnchor`) runs only in an effect on `[items, received, envelopes, stamps, importMsg]`, and only when an apply set the anchor. `serverDown`, `photoUnreadable`, `workerKeySet` and `syncedAt` are not in that list. `settleReply` calls `setServerDown` at once, with no press check. So at the top of the list, each row drops by the line's height, and jumps up when the line leaves. Further down, a browser may hold the rows by its own scroll anchoring. In WebKit that is unmeasured (`auto-apply-happens-now`).
- Native has the same gap today: `SyncClient.failed()` sets `advisory` with no press check, and `MastheadScreen` corrects no scroll for it.

## Items

1. **The words.** The web's, except one. The no-key line is "This device has no sync key", as the brief gives it.
   - Departs from: the web's "This device has no sync key — tap to paste it". Gain: the line is true, because native has no field to paste a key into (`LedgerTab.syncPanel`, `native-key-via-url-scheme`). Loss: nothing in the words says that the line can be tapped.
   - Pick: the brief's words. Owner grant: yes.
2. **The look.** `SyncAdvisoryLine` as built: Cochin 13.5, manilaInk on manila, a rule above and below, 44 pt minimum height. Two or more rows of text make the box grow. The photos line takes two rows at 375 pt, folded, and on the open Duo's left page. Pick: no change.
3. **Space below the line.** The web has 16 px (`marginBottom: 16`). Native has 0, so the line touches the first card. Gain of 16 pt: it matches the web. Loss: 16 pt less list. Pick: 16 pt, as drawn. One exception, on purpose: where the line floats above the Find row (item 5), the space is 8 pt, the same as between that row and the bar.
4. **Arriving and leaving, one page** (folded, iPhone, and Packages on the open Duo). The list scrolls by the line's height plus its space, with no animation, so each row stays where it was. PR 459 (Native: show the merge notice) does this for the merge notice (`holdRows`, `MergeNoticeSlot`). A change between a one-row and a two-row line holds the same way.
   - Departs from: the web, whose rows move. Gain: it keeps `no-layout-shift-under-pointer`. Loss: a line that arrives while you are down the list is above the view, as on the web. If it leaves while the list is at its top, its space stays empty until you leave the tab.
   - Also wait for `sync.pressGate?.waitClear()` before the shown line changes. Departs from: the web, which changes it at once.
   - Pick: as drawn.
5. **Arriving and leaving, open Duo, Tally and Orphaned.** `ScrollByTracking` is off on the two-page spread, so the scroll cannot hold the rows there.
   - Floating at the foot of the left page. It joins PR 459's floating group: 8 pt above the Find row on Tally, at the page foot on Orphaned. Gain: no row moves, and one mechanism serves both notices. Loss: it covers one or two rows until sync is fixed, because it has no dismiss. With a merge notice up too, the two stack and cover more. That state is not drawn. The room PR 459 keeps at the list's end lets the last row scroll clear. It is a large tap target near the thumb, so the press wait matters most here. PR 459 hides the group while the composer is open (`noticeHeld`), and the web does not hide the line.
   - In the list, as the web. Gain: the web's place, and it covers nothing. Loss: every left row moves 60 pt in the drawing, on arrival and again on leaving. That breaks `no-layout-shift-under-pointer`.
   - Pick: floating. Departs from: the web's place for the line. Owner grant: yes. The owner has not ruled on PR 459's floating place either.
6. **Hidden cases.** Nothing wrong: no line and no reserved space. No key while the Sync panel is open: no line. The panel stays open across tabs (`syncOpen` in `RootView`), so this can happen on a working screen. Pick: as the web.
7. **Ledger tab Sync row.** Stale reads "Not backed up since 2026-08-30". Photos reads "This device’s photos could not be read, so no new photos were backed up". Both show Check in manilaInk (`needsFix`). An open panel does not add "tap to close" while something is wrong. The date is the UTC day (`toISOString`), which `SyncPanel.isoDay` already gives. Pick: as the web.
8. **The fold on Packages.** Packages is one page on the open Duo, so the photos line's text runs across the fold, as the package cards do. Keeping the text on the left half would avoid that. It is not drawn, because it is a new rule. Pick: leave it.

## For the builder

- **The edit limit does not hold.** Besides `SyncViews.swift`, the lane needs: the words (`SyncLine.swift`), the row (`SyncPanel.swift` and its call in `LedgerTab.swift`), and a way for the line to read `syncOpen` (`RootView`) and `PhotoRun.unreadable` (`PhotoKit`). `SyncAdvisoryLine` sees neither today.
- **PR 459 must merge first.** Main has no `holdRows`, and main's scroll offset leaves out the top inset that PR 459 adds back.
- Smallest route on top of PR 459: draw `SyncAdvisoryLine` inside `MergeNoticeBar`'s stack, above the notice. PR 459's measuring, scroll hold, float and end room then cover both. That is about four lines in `MastheadScreen.swift`: two parameters, their call sites, and the old line removed. Unbuilt and untested.
- Pass the tab's own `sync`, which is nil on Ledger. The environment client PR 459 adds is set on Ledger too, so it would show the line there.
- **Order.** `SyncClient.serverState` checks for a missing key first. The web checks the last call's code and the photos before the key. With no key and unreadable photos, the web row reads the photos sentence with the value "Set up".
- Stale has no timer on the web: it is checked again only when another sync value changes. Do not add one.
- After a day away, the stale line can show at launch and leave when the first call succeeds. Item 4 covers it.
- On Orphaned's open spread, keep the line above the bottom safe area. That inset is unmeasured.
- The line's accessibility value is the raw code (`no-access`), so VoiceOver reads it aloud. Each new code would be read too. Move the code to a place only tests read, or accept it.

## Record facts to correct

- `ruled-head-one-advisory-entrance` shows `Not backed up since Aug 30`. The code writes `2026-08-30`.
- Its list of cases leaves out `bad-shape`, which `syncBroken` returns.

## Checks

- `check_ios_mockup.py`: one fault, `system-font`, because the page sets Cochin. The app sets Cochin (`typography-cochin-and-mono`), and the repo's other Cochin mockups show the same fault. Both Duo frames are present, folded first.
- Critique (`impeccable`), DEGRADED: single-context (no sub-agent tool). Its context loader did not run, and the repo has no PRODUCT.md or DESIGN.md at the root or in `docs/`.
  - Fixed: a selected row's border showed on one page, where native draws none.
  - Fixed: the "New" tag touched the line's text.
  - Fixed: the current section had no highlight. The fold marker had decorative stripes (the detector's one finding, an advisory).
  - Open: the shape and no-key lines do not say that they can be tapped. Both are the given words.
  - Open: a tap on the no-key or refused-key line opens a panel with no fix in it (note `native-sync-panel-no-fix`).

## Input needed

- Item 5: on the open Duo's Tally and Orphaned, float the line at the left page's foot, or put it in the list and let the rows move? Recommended: float.
- Item 1: is "This device has no sync key" right for native? Recommended: yes.
- Should the Sync panel say how to add a key on iOS, so the no-key line leads to a fix? Not drawn. Not blocking.
