# Filter button and panel: notes (informed designer 1)

Mockup: `docs/design/filter-informed-1.html`. Designer kind: informed. Widths 375 and 760, height 812, light (the only theme). Shots: `docs/design/shots/filter/`.

Deep links: `#w=375` or `#w=760`, plus `o=closed`, `o=sheet`, `o=popover`, `o=dropdown`, `o=mark-dot`, `o=mark-count`, `o=mark-none`, `o=tally`. `o=all` shows every frame. Focus ids: `focus-sheet`, `focus-popover`, `focus-dropdown`, `focus-mark-dot`, `focus-mark-count`, `focus-mark-none`, `focus-tally`.

Held fixed in every option: the closed find row (button plus narrowed pill), the panel's contents, order and wording (one JS function, `panelBody`, builds them), the sample data, the masthead and the bar. Only the panel's wrapper changes.

Sample data is invented (412 lines, 96 packages, 30 stamped). The 12-line fixture has 4 packages and could not hold 30 stamped.

Devices: `layout.py devices` printed `unknown`. The brief names web widths 375 and 760 only, and the pill is web-only, so no iPhone Duo poses are drawn.

## Choices

1. **The variable: the open panel's form.** Three options.
   - **Bottom sheet.** The sheet rises from the bar's top edge and covers the find row. Done fills the find row's exact box (inset 24, 48 tall, 8 above the bar). A second tap on the button's spot lands on Done and closes the sheet. A light ink scrim covers the list. The bar stays live.
     Gain: the most room, so the whole panel fits at 375 × 812 with no inner scroll. Open and close share one thumb spot. It is the most familiar phone pattern.
     Loss: the search pill is covered while the sheet is open, so you cannot type a search and change a filter together. The scrim hides the list's live answer until Done.
   - **Popover.** A card floats 8 px above the find row, with a tail on the button. The button stays visible, lit (accent border), and toggles the card. A tap outside closes it. An invisible catch layer takes that tap, so it never checks a row in.
     Gain: no scrim, so the list stays visible around the card. The button stays the one control for open and close.
     Loss: at 375 the card is nearly full width, so it reads as a sheet without a Done. The catch layer costs one wasted tap when you meant to tap a row. A tap outside has no visible cue that it will only close.
   - **Drop-down panel.** The panel hangs 8 px under the masthead's foot and covers the list top. Nothing is pushed. The button lights and toggles it.
     Gain: it reads as part of the page, next to the list it changes. After a scroll it would hang from the 46 px running head (not drawn).
     Loss: at 375 × 812, under the full masthead, it meets the find row. Orders from is cut, and Stamped is hidden until you scroll inside the panel. The button is at the bottom and the panel at the top, so your thumb travels the full screen (ux-thumb-zone, ux-control-beside-area).
   Pick: Bottom sheet. Ranking at the end.

2. **The filter button.** A 48 px circle in the pill's glass: same height, hairline `line` border, `paper` at 62% with blur and saturate, the same shadow. The icon is three short lines of falling length, 20 px, stroke `inkSoft` 1.8, like the magnifier. Open: accent border and icon, `card` at 90% fill, the same "on" look as the bar's active tab.
   Gain: it reads as a sibling of the pill, and it uses no new token. Loss: the three-line glyph is the common filter mark, not a parchment one.
   Pick: as drawn.

3. **The pill narrows by 56 px** (48 button plus 8 gap). The pair keeps the pill's old box: inset 24, cap 480, centred. The pill is 269 px wide at 375 (from 327) and 424 at 760. The placeholder "Find card, set, seller, order" still fits at 375.
   Departs from: `.mdl-pill` in src/app.jsx and decision `phone-nav-is-bottom-bar`, section Find. Check:screens claim 5 measures the bar geometry.
   Owner grant: yes. The owner asked for it (chat, 23:32 CST Dec 3), and the record needs the new geometry.

4. **The panel's contents, in this order.**
   - "Filters" heading.
   - Showing as a `LedgerRow` toggle, `● Unreceived` / `○ Everything`.
   - Sorted by, with `PKG_SORTS` in `optGrid(2)`. Five sorts, so the last spans the row.
   - Orders from, sub line "412 lines", with `RANGES` in `optGrid(4)`. By month spans 2.
   - Stamped as a `LedgerRow` toggle: sub "Only stamped packages", value `○ 30` / `● 30`.
   All of it sits in one `mdl-lcard` on the paper panel fill (head-panels-carry-paper-fill).
   The selected values are the load defaults: `hideDone` true, `sortBy` "newest", `dateFilter.preset` "all", `showStamped` false.
   Gain: every control is the Ledger tab's own control, so nothing new is learned.
   Loss: the two grids are always open. The panel is about 470 px tall.
   Pick: as drawn.

5. **Sorted by and Orders from show their grids open, with no nested disclosure.** On the Ledger tab each is a row that opens a panel. Inside a panel, a second disclosure is one more tap and one more layout change. Their head rows keep the `LedgerRow` look but are not buttons.
   Gain: one tap to any value. Loss: a head row looks tappable and does nothing. A smaller `mdl-lg` group label would fix that, at the cost of the 52 px row rhythm.
   Pick: `LedgerRow` heads as drawn. The builder may swap them for `mdl-lg` labels.

6. **Stamped's wording.** Label "Stamped", sub "Only stamped packages", value `○ 30` (`● 30` when on). This keeps the ruled-row cell's `○/●` with its count (`stampedPackages`, cell "30 stamped ○" in src/app.jsx) and does not repeat the word.
   Gain: the count shows before you press. Loss: "○ 30" alone is terse; the sub line carries the meaning.
   Pick: as drawn.

7. **Stamped at 0.** The row is absent at 0 stamped (ux-control-earns-place). This matches today: the cell shows only while `stampedCount > 0`, and the filter turns itself off at 0.
   Departs from: the native Packages tab, which keeps the cell at 0 so the first stamp does not push the list (`stamped-filter-on-the-pipeline`). Inside a closed panel, no list moves. A row that appears in an open panel moves only the panel.
   Pick: absent at 0.

8. **Stamped leaves the ruled row on Packages.** The ruled row keeps only "N canceled ▸" and shows only while a canceled order exists.
   Gain: one home for the filter. Loss: an extra tap to reach Stamped, which today is one tap on the working screen.
   Departs from: `stamped-filter-on-the-pipeline` (the cell sits beside `N canceled`) and the ruled row in src/app.jsx (`view === "packages" && stampedCount > 0`).
   Owner grant: yes.

9. **Showing, Sorted by and Orders from leave the Ledger tab's View group.** The brief says they leave. The View group then holds nothing.
   Departs from: `ledger-tab-holds-options` (the View group) and test 63.4, which pins the ruled order.
   Owner grant: yes. Open question for the owner: drop the empty View group, or keep a pointer row.

10. **Active-filter mark (held to Bottom sheet).** "Active" means off its load default. So Orders from not All time counts, and Stamped on counts. Showing does not count, because it goes back to Unreceived on every load (`ruled-head-showing-unreceived`). The sort does not count, because it hides nothing. The sample has 2 active filters.
    - **Dot:** 10 px accent dot inside the circle, with a 2 px paper ring. Gain: quiet, and stays inside the button's box. Loss: does not say which filter or how many.
    - **Count:** 18 px accent badge with card-colour numerals, overhanging the circle by 4 px. Gain: says how many. Loss: louder, and one more number on a screen full of figures.
    - **No mark:** today's state. Gain: nothing to learn. Loss: a list cut to 30 days looks like a list with missing mail. That is the failure this app exists to catch.
    Pick: Dot.

11. **Tally's panel (held to Bottom sheet).** The same sheet with no Stamped row (Tally has no package). Sorted by uses `ITEM_SORTS` (six sorts in three rows of two, no span), selected "Most missing". The Tally cards behind it are drawn from the code's vocabulary, not from a shot, so their look is approximate.
    Pick: as drawn.

12. **The popover's edge.** A paper card on a parchment list with no scrim lost its edge in the shots, and its tail vanished. The popover and its tail take a darker hairline: `inkSoft` mixed 45% into `line` (`color-mix` over tokens, as `design-parchment-ledger` asks). The sheet keeps the `line` hairline, because its scrim gives it the edge.
    Gain: the card and tail read. Loss: one more mixed colour; it is not a token.
    Pick: as drawn. It needs a token if the Popover wins.

13. **The open panel moves nothing under the thumb** (`no-layout-shift-under-pointer`). The page measures the filter button in every frame against Closed: 0 px moved in all eight frames, at both widths.
    - Bottom sheet: Done covers the button, so a tap there closes the sheet.
    - Popover and Drop-down panel: the button stays on top and toggles.
    - No option pushes a list row. Each panel overlays the list (motion-disclosure-panels-arrive).

## Ranking

1. **Bottom sheet.** It is the only option that shows every filter at 375 × 812 with no inner scroll. It keeps open and close on one thumb spot, and it fits a phone-first, one-handed check-in. Its real cost is the covered search pill. You filter, press Done, then search. That is a short loop.
2. **Popover.** It keeps the list visible and the button live, but at 375 it is a sheet in all but name. The tap-outside rule wastes a tap meant for a row. It earns its place at 760, where it is a real 400 px card beside open list.
3. **Drop-down panel.** It is last. At 375 it hides Stamped, the one new filter the owner asked for, under the find row. It also puts the panel a full screen-height from the button that opened it.

## Input needed

- Items 3, 8 and 9 change decision records: `phone-nav-is-bottom-bar` (Find), `stamped-filter-on-the-pipeline` and `ledger-tab-holds-options`. Owner grant: yes on each.
- Item 9: drop the empty View group on the Ledger tab, or keep a row that points to the filter button?
- Item 10: Dot, Count or No mark.
