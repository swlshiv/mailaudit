# Merge notice on iOS

Mockup: `native-merge-notice.html`. Decision: `native-reply-waits-generation`.
Designer kind: informed (the brief names no kind).

Deep links: `#s=today`, `#s=landed`, `#s=top`, `#s=long`, `#s=ax3`, `#s=ledger`, `#s=regular`, `#s=open`. No hash shows all. `t=dark` or `t=light` sets the page chrome only. Each option has a Hide control.

Focus ids for the waiting page, each on the notice in the "Landed, at the top" frame: `focus-in-flow`, `focus-overlay-top`, `focus-overlay-foot`.

## Sizes and sources

- `layout.py devices` gives `unknown` for this repo. Sizes: Duo folded 466 by 678 pt, tab bar from y 595, 83 pt tall; Duo open 951 by 669 pt, fold at 455.5 to 495.5 pt (measurement `duo-fold-and-keyboard`). The open pose's bar is 76 pt (`DuoBarMetrics`). 402 by 874 pt is the brief's size. Its status bar and tab bar are unmeasured, so they are drawn at the Duo's 20 pt and 83 pt.
- The status bar is unmeasured on every device: 20 pt, the floor in `DuoHandUITests.statusBarFloor`.
- Theme: light only. The native app is held to light (`design-parchment-ledger`). Only the page chrome follows dark.
- Text: default and AX3. The notice is Cochin 13 relative to Footnote, as `UndoNoticeBar` sets it. Footnote is 13/18 pt at the default size and 33/40 pt at AX3 (Apple Typography page). In AX3 frames only the notice is scaled; the rest of the screen stays at the default size.
- Sentences are `mergeSummary`'s exact forms (`src/merge-rules.mjs`) with sample counts. Long: 14 lines, 6 check-ins, 2 envelopes and 1 stamp added, 3 cards, 1 envelope and 1 stamp removed.
- Each caption prints its readings from the drawing (headless Chromium, Cochin and Menlo): the thumb row's y before and after the reply, the notice's y and height, and the rows a floating notice covers. Treat each figure as an estimate within a few points.
- Apple pages read 2026-12-09, each answered 200: Accessibility (44x44 pt default control; 11 pt minimum text; text to at least 200 percent), Buttons (44x44 pt hit region), Typography (the Dynamic Type tables), Layout (respect the safe areas).

## Items

1. **Where the notice sits.** One variable changes. Every other part is the same in each frame.
   - In the list, the web's place. The notice goes in `MastheadScreen`'s scroll under `SyncAdvisoryLine`, above the tab's content. The web draws `Notice` above every view (`src/app.jsx`, the `importMsg && <Notice …>` render). Gain: it matches the web, it moves no row (item 2), and a long sentence or AX3 text scrolls with the page. Loss: when you are scrolled down, the notice lands above the view, and you see it only when you scroll up. The web has the same loss.
   - Floating at the top. An overlay drawn once in `RootView`, under the running head's slot. Gain: you see it at once on every tab. Nothing moves. Loss: it covers one or two rows until you dismiss it. At AX3 with the long sentence, it covers about half the folded screen (308 pt). On the open Duo it must stay on one page and never cross the fold.
   - Floating at the foot. The same overlay, 8 pt above the Find pill (`findPill`, `FindPillMetrics`) or the tab bar. Gain: it is in the thumb's reach to dismiss. Loss: it covers the rows nearest the thumb, where the next tap lands. At AX3 it covers every row in view.
   - Pick: in the list. Departs from: nothing. The overlays depart from the web's in-flow `Notice`. Owner grant: yes, only if an overlay is picked. As built, the open Duo's spread floats the notice (item 2). Departs from: this pick's open frame. Coordinator ruling, 2026-12-10: keep it floating there, not in the list. The owner has not ruled on it.
2. **The row under the thumb does not move** (`no-layout-shift-under-pointer`). The native gate holds a reply while a finger is down and for its tail (`PressGate`, `auto-apply-happens-now`), so the notice never lands under a press. When it lands, the scroll moves down by the notice's height, so each row in view stays where it was. That is the web's `anchorRef` and `pickAnchor`. Every caption reads the same y before and after. As built (`MastheadScreen`; coordinator ruling: the notice moves no row): on one page as drawn, with scroll room added for a short list. Where a reply or Dismiss takes the notice away and the scroll cannot move back that far, its place stays empty until the tab is left. On the open Duo's spread the notice floats on the left page, not in the list as the open frame draws it. Tally draws a find row over that page (`FindRow`, 48 pt, its top `FindPillMetrics.duoTop` = 132 pt above the page foot), so there the notice floats just above the row (`MastheadScreen.noticeLift`, set by `TallyView`), and the error bar stays at the foot, below the row. Orphaned draws no find row, so its notice floats at the foot and its error bar moves up above it. The left list holds room at its foot for the notice before one lands (`MergeNoticeBar.shortHeight`, 72 pt, added to the list's scroll margin: `FindPillMetrics.duoRoom` on Tally, `DuoBarMetrics.height` on Orphaned), so every row can scroll clear of it. A taller notice adds to that room, and the room never shrinks. The notice's height on screen is unmeasured. Neither the notice, the find row nor the error bar covers another. On Packages and Ledger the spread is one page and the notice is in the list (`DuoSpread.spreads`), whether or not the find row shows. This keeps only the notice from moving rows. Rows the reply itself adds above the view still move: that is debt `native-apply-no-holds`, which this change does not close. Pick: as drawn.
3. **The notice's look.** `UndoNoticeBar`'s box and paint with no Undo: `noticeFill` (greenSoft), `noticeBorder` (green), `noticeText` (ink), radius 8, 12 pt leading pad, Cochin 13 Footnote, and a 44 by 44 pt dismiss in `dismiss` (inkSoft). The web's `Notice` has the same fill, border, radius and size. Gain: one notice view on iOS, no new tokens. Builder note: let `UndoNoticeBar` take no Undo, rather than build a second notice view. The web's ✕ has no padding; the native target is 44 pt (Apple Buttons page). That is a target size, not a behaviour change. Pick: as drawn.
4. **How long it stays.** It shows `SyncClient.mergeNotice`. Dismiss clears it. A later reply replaces it, and a later reply that changed nothing clears it. The web does the same (`applyBackup` sets `importMsg` from the apply's sentence, where an empty sentence says nothing; Dismiss sets it to ""). No timeout. Builder note: `mergeNotice` is `private(set)`, so Dismiss needs one method on `SyncClient`, such as `dismissMergeNotice()`, in ManifestKit. iOS has no CSV import notice, so there is no import sentence to keep in front of the merge sentence. Pick: as drawn.
5. **Every tab, Ledger too.** The web shows the notice above every view. `MastheadScreen` gets `sync` on Packages, Tally and Orphaned, but not on Ledger (`LedgerTab.swift`, `MastheadScreen(masthead:tab: .ledger)`). Two routes need no LedgerTab edit: `RootView` puts the client in the environment and `MastheadScreen` reads it there, or the notice is a `RootView` overlay. The sync advisory line stays off Ledger (`ruled-head-one-advisory-entrance`). The notice does not follow that rule, because it is not the way into the Sync panel. Pick: show on every tab.
6. **Long sentence and large text.** No line limit, as on the web. The notice grows with Dynamic Type. In the list at AX3, at the top of the list, the rows hold, so the first lines of the sentence sit under the running head until you scroll up. Pick: as drawn.
7. **VoiceOver.** The mockup marks the notice as a status. The web's `Notice` has no live region, so a screen reader is not told when it lands. Suggest that iOS post an announcement with the sentence when a new one lands. Departs from: the web's `Notice` (no announcement). Not blocking. Owner grant: yes.

## Checks

- `check_ios_mockup.py`: one fault, `system-font`, because the page sets Cochin. The repo rules Cochin for words (`typography-cochin-and-mono`), and the native views use `.cochin(...)`. The frames keep the app's real type. This reads as a false alarm of the check for this repo. Both Duo frames are present in the static HTML, folded first.

## Critique (impeccable, design review only: a native screen, and a designer has no sub-agent tool)

- Fixed: the in-flow option's main frame put its focus on a notice above the view. Each option's focus is now on the "at the top" frame, where the notice shows.
- Fixed: a dashed "New: merge notice" tag now marks the notice in each option's main frame.
- Fixed: the thumb row at the top of the list was under the tab bar. It is now a row in view (Dark Ritual).
- Open (item 1): in the list, a notice that lands while you are scrolled down is not seen until you scroll up. A cue in the running head could fix that, but the web has none, and it is not drawn.
- Open (item 6): at AX3 the overlays cover most of the screen. A line limit with a way to read more would fix that, and it is not drawn.

## Departs from the web

- Orphaned composer: the web puts the notice in flow above the composer (`src/app.jsx`, the `importMsg` Notice at line 7032). On the open Duo the notice floats and is not drawn while the composer is open, so it never covers Save, Cancel or the card count; it shows again when the composer closes. No row moves when a notice lands while the composer is open; the tab's error bar stands at the foot while the composer is open and rises above the notice when it closes (coordinator, 22:30 CST Dec 10).

## Input needed

- Item 7: should iOS announce the sentence to VoiceOver when it lands? Not blocking.
- Item 1, open: should a notice that lands while you are scrolled down show a cue in the running head? Not blocking. Not drawn.
