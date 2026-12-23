# Card in Hand with the pages stacked

Designer kind: informed (the brief names no kind). Mockup: `duo-hand-stacked.html`. Debt: `duo-stacked-poses-unbuilt` (the Duo has no stacked poses). Decision: `duo-card-in-hand`, item 28 (stacked poses), "Keys across the fold" and item 103 b (the Post bar). Invariant: `no-layout-shift-under-pointer`.

## The answer

One build serves both poses, with one rule: the search row moves only when the keys would cover it. Post sits at the foot of the top page, y 402.5 to 455.5, and never moves.

- **Held tall.** The keys leave 104.8 pt below the fold. The search row stays there, and nothing moves when the keys come up.
- **Laptop.** The keys leave 9.8 pt. While they are up, the search row and one row of matches sit on the top page, between the lines and Post. They go back when the keys close.

| Keys up, default text | Held tall | Laptop |
| --- | --- | --- |
| Search field | 499.5 to 547.5 | 306.5 to 354.5 |
| Typed card's line | 234 to 293 | 234 to 293 |
| Post | 402.5 to 455.5 | 402.5 to 455.5 |
| New Envelope | 501.5 to 545.5 | 308.5 to 352.5 |
| First match row | 551.5 to 595.5, clear by 4.8 | 358.5 to 402.5 |
| Held chip | 512.5 to 534.5 | 319.5 to 341.5 |
| Keys' drawn top | 600.3 | 505.3 |

## Rulings each pick departs from

- **Held tall** departs from item 103 b: Post is at the foot of the top page, not just above the keys.
- **Laptop** departs from item 28: while the keys are up, the search is on the top page, not on a page of its own below the fold. The answer still comes first. Item 103 b holds here: with the keys up, only the fold is between Post and the keys.

## What the owner loses with no departure

- **Held tall, "Post on the keys".** It needs 105 pt and has 104.8. It hides every match, Post moves with the keys, and at AX5 the keys cut 11.2 pt off Post.
- **Laptop, "Search under the keys".** The field, New Envelope, Close, the matches and the held chip are all under the keys. The top page can only repeat the typed text and the chip. To press any of them, the owner closes the keys first.

## Measured, and not

- Measured on the CI simulator, 2026-12-23, run 51306916509, one reading per state, default text: window 669 by 951, fold 455.5 to 495.5, safe area top 82 and bottom 34, tab bar from y 868, keys' drawn top 505.3 in laptop and 600.3 held tall. The reported tops are 455.5 and 601. The 44 pt strip of the side-by-side pose does not apply.
- Not measured: a real device, and the keys' height at any other text size. The AX3 and AX5 frames assume the same keys.
- Every place in this file is read from the drawing (headless Chromium, Cochin and Menlo), not from a built app. Treat each as within a few points. The first match clears the keys held tall by only 4.8 pt, so a UI test must pin it.

## Large text

- AX3: all six parts show in both poses.
- AX5, laptop: no room for a match row. The owner types more of the name, or closes the keys. A long seller name is cut to one line while the keys are up; VoiceOver reads it whole.
- AX5, held tall: the keys cut 12.2 pt off the match row.
- AX5, a tie, laptop: one of the two tied envelopes shows whole. The other needs a scroll.

## Deep links

- Whole page: `#s=<content>&z=<text>`, with `kl=` and `kt=` for the keys' tops, `tags=0` to drop the labels, `at=<section>` to scroll. Sections: `pick`, `fits`, `second`, `keeps`, `cases`.
- One frame at full size: add `p=laptop|tall`, `k=up|down` and `l=dock|lift|echo|below`.
- Content: `post`, `tie`, `two`, `held`, `long`, `posted`. Text: `l`, `ax3`, `ax5`.
- The four final frames: `#p=laptop&k=down`, `#p=laptop&k=up`, `#p=tall&k=down`, `#p=tall&k=up`. Second choice for the laptop: `#p=laptop&k=up&l=lift`.
- Focus ids: `focus-pick`, `focus-second`, `focus-keeps`. Each layout has a Hide button.

## Sizes and sources

- `layout.py devices` gives `unknown` for this repo. Sizes come from the measured run above.
- One theme: the app is held to light (`Info.plist`, `UIUserInterfaceStyle`). Colours: `shared/tokens.json`. The tab bar and the keys are iOS parts, drawn in system greys.
- Line, sender, chip, box and Post bar sizes: `HandScreen.swift` and `ItemLine.swift`.
- Apple pages, read 2026-12-23, each answered 200: Layout (safe areas), Typography (the Large, xxxLarge, AX3 and AX5 tables), Accessibility and Buttons (44 by 44 pt), Tab bars (floats at the bottom), Virtual keyboards (keep important parts visible with the keyboard layout guide). None gives a Duo size.

## Choices

1. **Post at the foot of the top page, both poses.** Gain: the keys never reach it and it never moves. Loss: in the laptop pose it is a press on the standing page, at its lowest edge. Source: `HandScreen.rightPage` already insets `slotBar` at the foot of the answer page, which ends at the fold when stacked (`DuoSpread.pageRects`). Departs from: item 103 b, held tall. Owner grant: yes.

2. **Laptop, keys up: the search row above Post.** Gain: all six parts show, and Post holds its place. Loss: the row moves 193 pt up when the keys come up and back when they close, and the lines area falls from three whole lines to two. The finger is on the field at that moment, and the keys come up under it, so no app control slides under it. Departs from: item 28. Owner grant: yes.
   - Second choice: the search row under Post. Gain: Post stays against the lines it posts. Loss: Post itself moves 100 pt each time the keys come up or go away.

3. **Laptop, keys up: the match row and the Post slot keep their height when empty.** Gain: a tap on a match can bring the Post offer without moving the match, and Post never appears under that finger. Loss: an empty band when nothing is offered. Owner grant: no.

4. **One pinned search row: New Envelope, the field, Close.** 52 pt, 4 pt under the fold. Gain: every control used while typing stays with the field, which sits between New Envelope and Close, so a slip on one does not press the other. Loss: "This envelope" leaves the screen. Departs from: `HandScreen.leftPage`, three rows in the scroll view (default, not owner). Owner grant: no.

5. **Matches: two to a row, with no visible heading.** From AX1, one to a row. The heading stays for VoiceOver. Gain: two names show above the keys instead of none. The tapped name keeps its bold type and accent bar, and every name keeps its place (item 48). Loss: a third match is out of sight while the keys are up. Departs from: `HandScreen.matches`, one list under a "Matches" heading (default, not owner). Owner grant: no.

6. **"CH Post" and the count sit at the foot of the bottom page,** above the tab bar. Gain: the search row gets the first place under the fold. Loss: the count is under the keys while typing. Departs from: the head row of `HandScreen.leftPage` (default, not owner). Owner grant: no.

7. **The typed card's line scrolls into view.** When a read finds one envelope, or the keys come up, and the typed line is not whole, the top page scrolls it to the middle. It never scrolls on a check-in tap. Gain: the line shows in a thirteen-line envelope in both poses. Loss: the first lines may start off the page. If one name matches several lines, the first is centred. Departs from: `HandScreen.rightPage`, which never scrolls by itself (default, not owner). Owner grant: no.

8. **Large text.** New Envelope and Close stop growing at xxxLarge and offer the large-content viewer, as item 104 a does for Post. From AX3 the tied envelopes come before their sentence. Gain: the field keeps room to type. Loss: two labels under 200 percent, and the tie's sentence needs a scroll. Departs from: `HandScreen.tie` order (default, not owner). Owner grant: no.

9. **Folded.** No change: Card in Hand opens on two pages only (`PackagesTab.twoPages`).

## For the builder

- Read the reported keyboard frame. When its top is above the foot of the search row (547.5 at default text), move the row to the top page. Laptop reports 455.5 and held tall 601, so one test serves both, and a pose change with the keys up re-runs it.
- The top page and the pinned row must not take SwiftUI's keyboard avoidance. Only the matches pane does, held tall. Else the system shrinks the page and Post moves.
- Keep one `TextField` in the view tree as the row moves, or the field loses focus and the keys close.
- `slotBar` pads by `DuoBarMetrics.height` when the custom bar shows. Stacked, the system bar shows, so the pad must be 0.
- `DuoSpread.pages(for:)` returns nil when stacked, and `PackagesTab.twoPages` reads it. Both must accept the stacked case.

## Checks and critique

- `check_ios_mockup.py`: one fault, `system-font`, for Cochin. The app sets words in Cochin (`typography-cochin-and-mono`), and the page around the frames uses the system font. A possible false alarm, as in the earlier Duo mockups.
- `label_once.py`: card names repeat between a line, a match and the held box. They are data.
- Impeccable detector: one hit, the cream page colour. It is the app's `paper` token.
- Open: with nothing typed the top page is mostly empty.
