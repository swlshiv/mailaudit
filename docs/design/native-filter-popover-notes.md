# Native Filters popover and Canceled page: design notes

Mockup: `docs/design/native-filter-popover.html`. Designer kind: informed. Sample data only.

The web is the model: `src/app.jsx` `.mdl-pop`, `.mdl-fbtn`, `.mdl-dot`, `LedgerRow`, `canceledOpen`, `.mdl-cx-top`.
The owner's picks 153 b, 154 a, 155 a, 156 c, 157 and 158 a are settled. They are drawn as ruled, with no alternatives.
Governing records: `ledger-tab-holds-options`, `canceled-orders-leave-the-list`, `find-refocus-after-check-in`.

## Sizes

| Device | Size | Source |
| --- | --- | --- |
| Duo folded | 466 x 678 pt, tab bar from y 595 | measured, `duo-fold-and-keyboard` |
| Duo open | 951 x 669 pt, fold x 455.5 to 495.5, custom bar y 593 to 657 | measured; bar from `DuoBarMetrics` |
| iPhone 18 Pro | 402 x 874 pt, tab bar from y 791 | Apple point size, unmeasured; the bar is an estimate |

`layout.py devices` gives no size for any device (`not written`), so the sizes come from the repo's measurement record and the earlier mockup `find-pill-packages-duo.html`. The status bar foot is unmeasured and drawn at 20 pt.

Popover room, from the status bar foot plus 8 pt down to 8 pt above the find row: folded 503 pt, open Duo 501 pt, 18 Pro 699 pt. The Packages card needs about 553 pt with the grids open. So it scrolls under the fixed "Filters" heading on both Duo poses, and fits on the 18 Pro until a sub-row opens.

## Apple pages read

All were read on 2026-12-09, from `https://developer.apple.com/tutorials/data/design/human-interface-guidelines/<page>.json`, and each answered 200.

- popovers: "Avoid displaying popovers in compact views". Also: never cascade popovers, and show nothing over a popover.
- accessibility: the default iOS control size is 44 x 44 pt and the minimum text size is 11 pt.
- buttons: a hit region is at least 44 x 44 pt.
- typography: the default Dynamic Type sizes, from Large Title 34 to Caption 2 11.
- steppers: pair a stepper with a field when large changes are likely.
- pickers: the compact date picker opens its own modal view.
- text-fields: show the right keyboard type.

## Choices

1. **The app draws the popover, not SwiftUI `.popover`.**
   - What: a paper card with the `edge` hairline, radius 16 and a tail on the button, sitting 8 pt above the find row. A clear catch layer takes a tap outside, as the web's `.mdl-catch` does. It is the web's form at native sizes.
   - Gain: on the open Duo the card stays on the right page, clear of the fold. A system popover centres on its arrow and fits itself to the screen, not to the page. With the button at x 535, a 400 pt card would span about x 335 to 735 and cross the fold (unverified: check it in the build). The app's own card also keeps the web's geometry, with no scrim and no Done.
   - Loss: the app owns what the system gives a popover. That is the modal trait for VoiceOver, the escape gesture (`accessibilityAction(.escape)`), the catch layer and moving clear of the keys.
   - The HIG says to avoid a popover in compact width and to use a sheet. The owner ruled popover, not sheet (153 b). This is noted, not offered.
   - Pick: app-drawn.
2. **Keep typing moves to its own group, Find, on the Ledger tab, after Data and before Reset.**
   - What: the same row, words, switch and default (`LedgerTab.swift` `viewGroup`). It hides on an empty ledger, as the View group does.
   - Gain: the popover holds only filters of the list and is not saved, while Keep typing is a saved setting of this device. In the popover it would be the one row that persists, and the dot rule (154 a) would need an exception. The setting stays on the tab where it lives today.
   - Loss: it sits farther from the Find pill than a popover row on Packages would. The tab gains one more group label.
   - Pick: the Ledger tab, group Find.
   - Owner grant: yes. Rewrites the "Keep typing is the second row of the Ledger tab's View group" sentence in `find-refocus-after-check-in` and the View group sentence in `ledger-tab-holds-options`.
3. **Sizes iOS forces.**
   - Option cells, month chips and the three parts of the day box are 44 pt tall, against the web's `CTL_H` of 34. The reason is the 44 pt targets on the accessibility and buttons pages.
   - The Last, days and Month labels are 11 pt, against the web's `cellLab` of 10. So are the CANCELED badge (web 10) and the canceled order line (web 10.5). The reason is the 11 pt text floor.
   - Gain: every control passes the audit. Loss: the card is taller, so it scrolls on both Duo poses.
   - Departs from: web, `CTL_H` and `cellLab` in `src/app.jsx`.
   - Pick: 44 and 11.
4. **Tally gets the find row: the Filters button and the Find pill, at the foot, as on Packages.**
   - What: Tally's top search field and its sort menu go (`TallyView.swift` `controls`, `sortMenu`). The sort moves into the popover, and the search moves into the pill.
   - Gain: the button sits in the same place on both tabs, as on the web. The find row has one home.
   - Loss: Tally's search moves. On the open Duo the row sits on the left page, beside no bar. Refocus after a check-in stays on Packages only: `find-refocus-after-check-in` says Tally has no pill, and that sentence needs a word.
   - Other option, drawn as "Tally, top button": keep the top field and put the button where the sort menu is, with the popover dropping below. Its losses are that the button scrolls away with the list, the card gets 335 pt and scrolls more, and the button sits in a different place on each tab.
   - Each option has a Hide control on the page.
   - Pick: the find row.
   - Owner grant: yes. `ledger-tab-holds-options` says "The native Tally keeps its search field and its sort menu on its own screen".
   - Departs from: native `TallyView.swift` `controls`. Not blocking.
5. **The Filters button is opaque paper with a 1 pt line stroke, not the web's glass.**
   - What: it matches the native Find pill, which dropped the material because list text showing through failed the contrast audit (`FindPill.swift`).
   - Gain: the button and the pill read as one row, and both pass contrast. Loss: no blur.
   - Departs from: web, `.mdl-fbtn`.
   - Pick: opaque.
6. **The stamped cell leaves Packages.** The native ruled `N stamped` cell under the masthead (`StampViews.swift` `StampedRow`) goes, and Stamped is the popover's last row on Packages. As on the web, the row shows only when a package is stamped. The ruled row slot in `MastheadScreen` then has no user. Pick: as the web.
7. **The "Last…" day box takes the number pad.**
   - What: the web's − / field / + well, kept as the steppers page advises.
   - The number pad has no Return key. A tap anywhere else in the popover puts it away, and a tap outside the popover shuts both.
   - The find row lifts with the keys, so the popover lifts too, and its body scrolls to keep the day box in sight.
   - The pad is drawn at 250 pt, the lower measured outer keyboard height (measurement `duo-fold-and-keyboard`). The number pad's own height is unmeasured.
   - Pick: the field, with steppers.
8. **Exact dates become a From row and a To row, each opening an inline calendar in the card, one at a time.**
   - Why: a compact `DatePicker` would open a second popover over this one, which the popovers page rules out.
   - Loss: the card grows by about a calendar's height and scrolls. The calendar's size is the system's and is drawn for placement only.
   - Departs from: web, `<input type="date">`.
   - Pick: inline.
9. **The Canceled page is a pushed page with the system bar.**
   - What: "‹ Ledger" as the system back button, which brings the edge swipe back with it. On the 18 Pro, the title "Canceled" and its count sit centred in the bar, as on the web's `.mdl-cx-top`. On the folded Duo they sit beside the back button, where the system puts a title.
   - On the open Duo the page has its own layout: cards in two columns, one per page, so no card crosses the fold. The title is the first line on the left page, because the system bar would centre it on the fold.
   - Needs: the Ledger tab inside a `NavigationStack`. `RootView.swift` has none today.
   - Departs from: web, the custom sticky bar.
   - Pick: system bar.
10. **Dot and label.** The dot is 10 pt with a 2 pt paper ring, as `.mdl-dot`. It shows only for Orders from not All time, or for Stamped on (154 a). VoiceOver reads "Filters, 1 on". It is drawn as a filled shape, so it stays in Increase Contrast. No departure.
11. **Light only.** The app is held to light (`native/project.yml` `UIUserInterfaceStyle: Light`). No dark frames are drawn. The page's own chrome follows the theme switch.

## Found, outside this lane

- On the open Duo the Ledger tab is one page across the fold (`DuoSpread.spreads(.ledger)` is false), so its cards cross the fold, and the new Canceled card does too. This is today's layout, unchanged here.
- Native has no Packages sort and no date filter model today. Sorted by and Orders from on Packages need them: see draft PR 238 (Restyle step 8: search pill, filters and sort draft, lane handoff), the native sort and date filter. Tally's sorts exist (`TallySort`).
