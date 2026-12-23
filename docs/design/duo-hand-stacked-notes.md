# Card in Hand with the pages stacked

Designer kind: informed (the brief names no kind). Mockup: `duo-hand-stacked.html`. Debt: `duo-stacked-poses-unbuilt` (the Duo has no stacked poses). Decision: `duo-card-in-hand`, item 28 (stacked poses), "Keys across the fold" and item 103 b (the Post bar). Invariant: `no-layout-shift-under-pointer`.

## The answer

- **Post above the fold** is the pick. It needs 52 pt below the fold (63 pt at AX5). It works while the keys draw from y 547.5 or lower (558.5 at AX5). That is a reported keyboard frame of up to 359 pt (348 pt at AX5).
- The keyboard frames on record, 263 and 289 pt, both fit. Neither was read in a stacked pose.
- If the keys cover the whole bottom page, no layout with the search on the bottom page can work. Then the search must rise above the fold while the keys are up, which departs from item 28.

## Limits

Read from the drawing (headless Chromium, Cochin and Menlo), not from a simulator. Treat each as within a few points. "All three" is the search field, the typed card's line and Post.

| Layout | Text | Needs below the fold | Highest drawn keys' top | Tallest reported frame |
| --- | --- | --- | --- | --- |
| Post above the fold | default, AX3 | 52 pt | 547.5 | 359 pt |
| Post above the fold | AX5 | 63 pt | 558.5 | 348 pt |
| Field lifts over the fold | default | 0 | 333 | 574 pt |
| Field lifts over the fold | AX3 | 0 | 355 | 552 pt |
| Field lifts over the fold | AX5 | 0 | 403 | 504 pt |
| Field lifts over the fold | AX5, two-line seller name | 0 | 468 | 439 pt |
| Post on the keys | default, AX3 | 105 pt | 600.5 | 306 pt |
| Post on the keys | AX5 | 116 pt | 611.5 | 295 pt |

Reported frame = 951 - drawn top - 44. The lift rows assume the 80 pt top inset below; a smaller inset gives more room, a larger one less.

## The keyboard variables

`--keys-top-laptop`, `--keys-top-tall` and `--keys-top-cover`, at the top of the style sheet. Each is the drawn top of the keys, from the top of the screen.

- Placeholder for both poses: 618. It is 951 - 289 (the tallest frame on record, outer screen) - 44 (the strip the keys draw above their frame). Source: `duo-fold-and-keyboard`. Not measured in a stacked pose.
- The bad case: 495.5, the foot of the fold, so the keys cover the whole bottom page.
- The brief says the keys cover the bottom page. At the placeholder they cover 333 of its 455.5 pt. The CI run settles which is true. Put its number in the sliders or the links below.

## Deep links

- Whole page: `#s=<content>&z=<text>`, with `kl=`, `kt=`, `kc=` for the three keys' tops, `tags=0` to drop the labels, `at=<section>` to scroll. Sections: `above`, `limits`, `lift`, `below`, `cases`.
- One frame at full size: add `p=laptop|tall|cover`, `k=up|down` and `l=above|lift|below`.
- Content: `post`, `tie`, `held`, `long`, `posted`. Text: `l`, `ax3`, `ax5`.
- The four frames asked for: `#p=laptop&k=down`, `#p=laptop&k=up`, `#p=tall&k=down`, `#p=tall&k=up`.
- Focus ids: `pick-above`, `pick-lift`, `pick-below`.

## Sizes and sources

- `layout.py devices` gives `unknown` for this repo. Window 669 by 951 pt: the open inner screen turned, as the stacked UI tests pin it (`DuoPose.stacked`). Fold 40 pt at 455.5 to 495.5 (`duo-fold-and-keyboard`).
- Top inset 80 pt: the open inner screen's reading (`duo-post-bar-unmeasured-s-m`). Not measured stacked.
- Tab bar zone 83 pt: the outer screen's reading (`duo-fold-and-keyboard`). Not measured stacked.
- One theme: the app is held to light (`Info.plist`, `UIUserInterfaceStyle`). Colours: `shared/tokens.json`. The tab bar and the keys are iOS parts, drawn in system greys.
- Line, sender, chip, box and Post bar sizes: `HandScreen.swift` and `ItemLine.swift`.
- Apple pages, read 2026-12-23, each answered 200: Layout (safe areas), Typography (the Large, xxxLarge, AX3 and AX5 tables), Accessibility and Buttons (44 by 44 pt), Tab bars (floats at the bottom), Virtual keyboards (keep important parts visible with the keyboard layout guide). None gives a Duo size.

## Choices

1. **Where Post goes.**
   - Post above the fold (pick). The 53 pt bar sits at the foot of the top page, y 402.5 to 455.5. Gain: the keys cannot reach it, it never moves, and it sits under the lines it posts, 48 pt above the search field. Loss: in the laptop pose it is a press on the standing page, at its lowest edge.
   - Post on the keys. The bar rides just above the keys on the bottom page. Gain: item 103 b holds word for word. Loss: it moves when the keys move, it covers the matches, and it needs twice the room.
   - Source: `HandScreen.rightPage` already insets `slotBar` at the foot of the answer page. Stacked, that page ends at the fold (`DuoSpread.pageRects`: `right` is the top page).
   - Departs from: item 103 b's "pinned just above the keys".
   - Owner grant: yes.

2. **If the keys cover the bottom page: the field lifts over the fold.** While the keys are up, the search row docks under Post on the top page. It goes back when they close. Gain: all three parts show at any height down to the limits above. Loss: the search leaves its page, Post and the foot of the lines move up 52 pt as the keys rise, and the matches are hidden. The finger is on the field at that moment, so nothing tappable slides under it. Pick: build it only if the measured top is above 547.5 (558.5 with AX5). Departs from: item 28 and its "answer page on top, query page below". Owner grant: yes, and only in that case.

3. **One pinned row on the bottom page: New Envelope, the field, Close.** It starts 4 pt under the fold and is 48 pt tall. The matches and the boxes scroll under it. Gain: every control used while typing clears the keys. New Envelope and Close have the field between them, so a slip on one does not press the other, and Close stays at the trailing edge, away from the check boxes of Packages below it. Loss: "This envelope" leaves the screen. Departs from: `HandScreen.leftPage`, three rows inside the scroll view (default, not owner). Owner grant: no.

4. **"CH Post" and the count move to the foot of the bottom page,** above the tab bar. Gain: 44 pt back where the keys leave little. Loss: the count is under the keys while typing. Departs from: the head row of `HandScreen.leftPage` (default, not owner). Owner grant: no.

5. **Matches under the row, then the boxes.** Same order as today. The heading sits on its rows with no gap. Gain: at the placeholder the first match clears the keys at default text. Loss: a second match, and every match at AX3 and AX5, is under the keys; type more letters, or scroll the pane. Owner grant: no.

6. **The typed card's line scrolls into view.** When a read finds one envelope and the typed line is not whole on the page, the top page scrolls it to the middle. It never scrolls on a check-in tap. Gain: the line shows in a thirteen-line envelope, at default text and at AX5. Loss: the first lines may start off the page. If one name matches several lines, the first is centred. Departs from: `HandScreen.rightPage`, which never scrolls by itself (default, not owner). Owner grant: no.

7. **Both poses share one layout.** `DuoSpread.layout` gives `.stacked` for a half-open and a flat hinge, with the same window. Gain: one layout to build and test. Loss: no larger type for the laptop. Pick: yes. Owner grant: no.

8. **Large text.** New Envelope and Close stop growing at xxxLarge and offer the large-content viewer, as item 104 a does for Post. Uncapped at AX5 they would leave the field too little room. From AX3 the tied envelopes come before their sentence, so both names show with no scroll. Gain: 277 pt for typed text with one held card at AX5. Loss: two labels under 200 percent, and the tie's sentence needs a scroll. Departs from: `HandScreen.tie` order (default, not owner). Owner grant: no.

9. **Held chip.** Unchanged, in the field. With the held box under the keys, the chip is what says a card is held. "1 held · 1 released" leaves 264 pt for typed text at the default size.

10. **Folded.** No change: Card in Hand opens on two pages only (`PackagesTab.twoPages`).

## For the builder

- The top page and the pinned row must not take SwiftUI's keyboard avoidance. Only the pane under the row does. Else the system lifts the row or shrinks the page, and parts move.
- `slotBar` pads by `DuoBarMetrics.height` when the custom bar shows. Stacked, the system bar shows, so the pad must be 0.
- `DuoSpread.pages(for:)` returns nil when stacked, and `PackagesTab.twoPages` reads it. Both must accept the stacked case.

## Checks and critique

- `check_ios_mockup.py`: one fault, `system-font`, for Cochin. The app sets words in Cochin (`typography-cochin-and-mono`), and the page around the frames uses the system font. A possible false alarm, as in the earlier Duo mockups.
- `label_once.py`: "Lightning Bolt" and "Path to Exile" twice. Both are data: a line, and the held box or a match.
- Impeccable detector: one hit, the cream page colour. It is the app's `paper` token.
- Fixed after the critique: the count ran into the held box at AX5, no tied envelope showed whole at AX5, Post sat under the keys in the comparison layout, and the receipt was indented at large text.
- Open: with nothing typed the top page is mostly empty, and the matches are under the keys from AX3.
