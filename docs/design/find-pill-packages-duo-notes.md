# Find pill on Packages: placement notes

Mockup: `find-pill-packages-duo.html` (beside this file). It draws the Find pill as PR 238 builds it, on branch `find-pill-skip` (PR 387 sits on PR 238). The source is `native/Manifest/FindPill.swift`, `FindPill`, `findPill` and `findPillOnDuo`. The pill is placed by owner item 95 b (2026-11-21 19:54 CST, decision `audit-skips-measured-flags`): it floats like the web, with no paper band, 8 pt above the bar.

## Departures

No departures. Every placement and size on the page reads from PR 238's code as built.

## Read facts

- Item 46 is answered a: owner, 2026-11-08 10:55 CST, waiting item `native-search-clear-button`, closed, pick a. A clear (x) shows only while the query has text. It is 44 x 44, and its slot is laid out while the field is empty, so the field never changes width. Source: the lane's shared brief and the doc comment on `FindPill` (`clearSlot`). No record in this repo holds item 46.
- PR 238's pill differs from the web's `.mdl-pill` (`src/app.jsx`), and these are PR 238's own choices, not this mockup's:
  - The side inset is 16 pt, where the web uses 24 px.
  - The fill is opaque paper with no shadow, where the web uses 62% paper with a blur and a shadow. The reason is in the comment on `FindPill`: list text under a see-through pill fails the contrast audit.
  - It has the 44 pt clear slot (item 46 a). The web input has no clear button.
  - The field holds two lines at rest (`lineLimit(2...3)`), so the placeholder sits on the first line, above the magnifier's centre.
- `layout.py devices <repo root>` prints `unknown`, and every device size in `~/.claude/lint/layout.json` is null. The sizes used here come from:
  - Folded Duo, 466 x 678 pt: measured, `duo-fold-and-keyboard`.
  - Open Duo, 951 x 669 pt, with the fold strip at x 455.5 to 495.5: measured, `duo-fold-and-keyboard`.
  - iPhone 18 Pro, 402 x 874 pt: Apple's size, not measured on a simulator (`test/screens.mjs`, FORMS).
- The token file is `shared/tokens.json`. The layout's `tokens` kind names `tokens/tokens.json`, which does not exist in this repo.
- The native app is held to light (`native/project.yml`, `UIUserInterfaceStyle: Light`). The dark frames use the web's dark tokens and do not ship on iOS. `greenSoft` has no dark token, so the dark done row mixes `darkGreen` 18% into `darkCard`.

## Choices

1. **Folded Duo: pill above the system tab bar.** The pill is a bottom safe-area inset (`findPill`): 8 pt, the 48 pt pill, then 8 pt. It sits at y 539 to 587, and the bar starts at y 595 (measured). The list scrolls under it. At the list end the last line stops at y 523, 16 pt above the pill. Stamp (y 326 to 378) and Mark all received (y 378 to 430) sit above the pill at rest. Gain: one thumb reach, matching the web. Loss: one 48 pt band of list is covered while you scroll. Pick: as built.
2. **Open and half-open Duo: pill on the right page.** The pill sits at x 511.5 to 935.5 and y 537 to 585. That is the right page less 16 pt on each side, and 84 pt (the bar's 76 + 8) up from the window bottom (`findPillOnDuo`, `FindPillMetrics`). The fold strip ends at x 495.5, so the pill never crosses it. The cards still cross the fold, as on main, because Packages is one page there (`DuoSpread.spreads(.packages)` is false). Gain: the pill sits over the bar it belongs to. Loss: the pill is 8 pt wider than the bar on each side, because the bar is inset 24 pt (`DuoBar`) and the pill 16 pt. Pick: as built.
3. **Open Duo list margin.** `FindPillMetrics.duoRoom` is 140 pt, so the last line ends at y 521. `DuoSystemBar` also sets a 76 pt margin on the same scroll view. It is unverified which one wins, or whether the two add. The mockup draws 140 alone. The margin also covers the left page, which has neither bar nor pill, so 148 pt of empty paper shows there at the list end. Pick: as built. This is noted for the builder, not changed.
4. **Keys up.** Folded and on the 18 Pro, the inset rides the keyboard: the pill sits 8 pt above the keyboard frame. On the open Duo, the overlay keeps its 84 pt lift above the frame, so the pill is at y 317 to 365. That is 40 pt above the drawn panel at y 405 (measured), and the bar is hidden under the keys. This is read from the code. No UI test reads this pose. Pick: as built.
5. **18 Pro parity.** It uses the same pill and the same inset as the folded Duo. The tab bar is drawn at the folded Duo's measured 83 pt, and the keyboard at its 289 pt. Both are estimates on this phone. Pick: as built.
6. **Half-open.** It takes the same side-by-side spread as open (`DuoSpread.layout`). Its window size is not measured, so it is drawn at the open size. The keyboard frame there is 801 pt wide (measured), which suggests the window differs.

## Apple pages read

All were read 2026-11-28, and each answered 200 through the `tutorials/data` JSON path:

- search-fields: places search at the bottom when there is room, and moves it above the keyboard while typing. It also names a search tab and a bottom toolbar as the system's own forms.
- tab-bars: the tab bar floats above content.
- layout: respect the safe areas.
- accessibility and buttons: a hit region is at least 44 x 44 pt.
- typography: body text is 17 pt at the default size. The app sets the field in Cochin 16, scaled relative to body (`FindPill`).

## Checks

- `check_ios_mockup.py` faults `system-font` on Cochin. The app's content type is Cochin and Menlo (`typography-cochin-and-mono`), and the system chrome on the page (status bar, tab bar, keyboard) uses `-apple-system`. The earlier mockup `duo-hand-post-sender.html` raises the same fault. This is likely a false alarm for this repo. The fault is reported; the font is not changed.
- Impeccable critique: run as a design review only, because the surface is native. No snapshot was written.
