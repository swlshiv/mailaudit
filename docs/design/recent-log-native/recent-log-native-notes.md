# Native Recent list, Ledger tab: design notes

Mockup: `recent-log-native.html`. Designer kind: informed. Sample data only. Model: the web's `RecentPanel` and `toggleRecent` in `src/app.jsx`. Decision: `recent-checks-can-be-undone`.

Deep links: `#s=closed`, `none`, `open`, `kinds`, `long` or `empty`. Add `&d=folded`, `open` or `pro` for the device, `&o=scroll` or `still` for the option, `&l=off` to drop the labels, `&t=dark` for the page around the frames. The frames are light only: the app is held to light.

## Sizes

| Device | Size | Tab bar top | Source |
| --- | --- | --- | --- |
| Duo folded | 466 x 678 pt | y 595 | `duo-fold-and-keyboard`, measured |
| Duo unfolded | 951 x 669 pt, fold x 455.5 to 495.5 | y 593 | width and fold measured, same record; height from `native-filter-popover-notes.md`; bar from `DuoBarMetrics` |
| iPhone 18 Pro | 402 x 874 pt | y 791 | size from `phone-form-widths`; the bar is an estimate |

The status bar foot is drawn at 20 pt and is unmeasured. Masthead and row heights are estimates from `MastheadView` and `LedgerRow`, so the y figures under each frame are the mockup's, not the app's. Read them again in the build.

## Ported as it is

1. **Row.** A `LedgerRow` titled Recent, directly above History, with the "›" that turns. Its value is `Undo a tap` or `Nothing to undo`. From: the Recent `LedgerRow` in `src/app.jsx`.
2. **When it shows.** `isLive` is read when the Ledger tab is entered (`recentShown`), never while the tab is on screen. A return from the pushed Canceled page is not an entry, so read it on the tab change, not on `onAppear`.
3. **Value.** It holds while the panel is open (`recentOpenLive`) and is read again on close.
4. **One panel at a time.** Recent, Sync and History close one another (`toggleRecent`; native `closeHistory`). The advisory line's route into Sync closes Recent too.
5. **Panel.** In the page flow, paper fill, 4, 8 and 12 pt padding (`panelWrap`). The list is at most 360 pt tall and scrolls inside (`.rp-list`). Rows freeze on open (`recentFrozen`).
6. **Rows.** 72 pt each, with the words of `rowLabel` and `rowView`. Day headings are 28 pt, stick to the top of the list, and come from `groupByDay`. Times are 24-hour (`hhmm`).
7. **Right cell.** 72 pt wide in every state. UNDO is the row's only control, 72 by 72 pt, and its spoken name is `undoName`'s. End states are plain text from `rowState`. An undone subject is struck through. `Photo not restored` takes the third line.
8. **Empty.** `Nothing logged yet.` It is rare: the row shows, but no logged row can be listed (`rowListed`).

## Departures

9. **The page scrolls on open when the tab bar would cover the first UNDO** (`#s=open&d=folded&o=scroll`, focus `data-open-folded`).
   - Departs from: the web, which stays put (`recent-log-notes.md`, item 9), and `no-layout-shift-under-pointer`. Reason: the brief says that the bar must not cover the first UNDO. Staying put, that UNDO ends near y 674 on both Duo poses, wholly under the bar (`&o=still`).
   - What: scroll until the panel's foot meets the bar's top. `scrollTo` in `MastheadScreen` does this with the panel's id. When the first UNDO is already clear, as on the 18 Pro, nothing scrolls.
   - Hold: the scroll can bring an UNDO under the finger, and there is no redo. So the list takes no tap for 0.5 s after a scroll on open. The 0.5 s is a choice, not a measurement.
   - Close: the page keeps its foot room until the tab is left. Without it, the shorter page slides down under the finger.
   - Gain: the whole panel shows on both Duo poses. Loss: the Recent row moves up about 350 pt after the tap.
   - Pick: scroll. It needs an owner grant, as an exception to the invariant. None is given, and the build does not scroll.
10. **Labels, headings and end states are 11 pt, not 10.** Departs from: the web's `.rp-dh`, `.rp-rr .k`, `.end` and `.s.lost`. Reason: Apple's 11 pt minimum. The same step was taken in `native-filter-popover-notes.md`, item 3.
11. **On the unfolded Duo, a long name ends 12 pt before the fold.** Departs from: the web, where the name runs up to the figure. Reason: the words would cross the fold. The time, the figure and UNDO sit on the right page. The tab stays full width (`DuoSpread.spreads`). Read the page width from `duoSpread`.
12. **Paper fill, where native History has none.** This follows the web and departs from native `LedgerTab.history`. Reason: the sticky headings need an opaque fill. Loss: the two native panels differ until History takes the fill.

## Open

- **Large text.** The rows are drawn at the default size only. Suggested: scale the 72 pt with Dynamic Type, equal for every row, and stack the right cell under the text at accessibility sizes, as `versionRow` does.
- **Scroll in a scroll.** On iOS, how a swipe passes from the list to the page is unmeasured.
- **Open Duo.** Whether `scrollTo` honours the custom bar's scroll margin is unmeasured.
- **Not built in the mockup.** Sync and History do not open here, so item 4 is written, not shown.

## Checks

- `check_ios_mockup.py`: one fault, `system-font`, because the app's type is Cochin (`typography-cochin-and-mono`). The safe-area and Duo frame checks pass.
- Contrast on paper: `inkSoft` 4.68, `accent` 4.64, `manilaInk` 5.73.
- Apple pages read 2026-12-23, each 200: layout, typography, accessibility, buttons, lists-and-tables, tab-bars, disclosure-controls.
