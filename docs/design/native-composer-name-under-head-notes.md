# Orphaned composer: keep the card name and its suggestions on screen

Mockup: `native-composer-name-under-head.html`. Designer kind: informed (the brief names none). Debt `native-composer-name-under-head`.

Screen: the new-envelope composer, keys up, card name focused, default text size. Light only: `native/project.yml` sets `UIUserInterfaceStyle: Light`. iPhone Duo folded 466 x 678 pt, then unfolded 951 x 669 pt.

Deep links: `#s=` `typing` (3 rows, default), `one`, `seven`, `added` (after a card is added), `empty`. `#p=` `folded`, `unfolded`, `both`. `#o=` `today`, `save-waits`, `save-stays`. `only=1` draws one frame with no page around it, as in `#s=typing&p=folded&o=save-stays&only=1`.

Focus ids: `save-waits-folded`, `save-waits-unfolded` (the name field), `save-stays-folded`, `save-stays-unfolded` (Save).

Pictures: `shots/native-composer-name-under-head/`.

## Does it fit

Room runs from the running head's bottom edge, y 128, to where the Save row ends today with its 12 pt margin. Need runs from the name field's top to the same edge. "Add … as Typed" counts as a row. `OrphanedModel.suggestions` returns 6 at most, so 7 rows is the most.

| On screen | Need | Folded, room 246 | Unfolded, room 263 |
|---|---|---|---|
| Nothing typed | 224 | fits, 22 spare | fits, 39 spare |
| 1 row | 276 | short by 30 | short by 13 |
| 3 rows | 366 | short by 120 | short by 103 |
| 7 rows | 546 | short by 300 | short by 283 |
| 1 card added, no list | 286 | short by 40 | short by 23 |

Both poses fail as soon as one suggestion shows, and again after a card is added. Need is 48 + 8 + list + 8 + 48 + 8 + 44 + 8 + 60. The list is 44 a row with 1 pt rules. An added card is 62. The last 60 is the Save row: 4 + 44 + the 12 pt `keyMargin`.

Unfolded, Save stands 26 pt above the drawn keys today, not 12. If it moved down to 12 pt, 1 row would fit with 1 pt spare, and 3 rows would still be short by 89.

## Items

1. **Save waits.** The page stops scrolling when the name field is 8 pt under the head (y 136). Save goes where that leaves it, behind the keys, until the keys go down. Not picked. Owner grant: yes.
   - Gain: 4 whole suggestion rows on each pose. No part is drawn in a new place.
   - Loss: after one card is added, Save's hit frame is y 366 to 410. Folded, 8 of its 44 pt show above the keys at y 374. Unfolded, 39 show above y 405, and a second card hides it there too (y 411 to 455). Each envelope then needs a drag before Save.
   - Departs from: rulings 116 a and 123 a (`no-layout-shift-under-pointer`, the Save row exception). `testClosedOrphanedComposerSaveClearsTheKeys` and `testFlatOrphanedComposerSaveClearsTheKeys` would go red.
2. **Save stays.** The name field stops at the same y 136. The Save row holds today's place, y 318 to 362 folded and y 335 to 379 unfolded, drawn over the page. The rest of the composer runs under it. Pick. Owner grant: yes, for the drop in the third point.
   - Gain: the name field, the best matches and Save are in view together. Save does not move while the keys are up, so rulings 116 a and 123 a and both tests hold.
   - Loss: fewer rows. Folded shows 2 whole and 32 pt of the third. Unfolded shows 3 whole.
   - Loss: when the keys go down, Save returns to the composer's end. That is 48 pt lower folded after one card, and 128 pt lower with 3 rows showing. The finger is on the drag then, not on Save.
   - Loss: after a card is added, the Save row covers Photo of the Label, wholly folded and in part unfolded. A drag shows it.
3. **The first letter moves the name field once.** From y 150 to 136 folded and y 167 to 136 unfolded, then it holds still. Both options. Today folded, it moves 52 pt with 1 row and 142 pt with 3.
4. **The rule on top of the held Save row** is the app's own 1 pt `Rule` in the `line` token. It shows where the page runs under. It shows only while something is under the row.
5. **No scroll inside the suggestions.** Apple's scroll-views page says to avoid a scroll view inside another with the same orientation. A drag hides the keys and shows the rest, as today (`ux-house-rules-govern`, "Orphaned composer keys").

Not drawn, because they do not solve it:

- Hide the running head while typing. It gains 46 pt. Folded, that fits 1 row and not 2.
- Hide Note and Photo while suggestions show. Folded it fits 2 rows, controls come and go as the person types, and a card added still pushes the field up.

## For the builder

- The name field's stop needs its own reading, beside `KeyGauge.rowBottom`: scroll by the smaller of what Save needs and what keeps the field at head + 8.
- Save stays can move the drawn row up by its overlap with the keys and leave its room in the layout. Then nothing below it shifts.
- At an accessibility text size the Save row stacks and is taller. This mockup does not draw that size. The debt names it, so check it before the debt closes.
- The note field has the same limit: with a card added it is y 254 to 302, above the held row in both poses. With two cards it is y 299 to 347 and goes under it, so a focused note must scroll clear.

## What is measured and what is worked out

- Folded: read from CI pictures at 3x. Head line y 127, drawn keys top y 374, name field bottom y 146 with 1 row, Save pill y 325 to 355.
- Unfolded: read from the one open picture that is not black, `testFlatOrphanedComposerSaveClearsTheKeys`, taken after a card was added. Head line y 127, drawn keys top y 405, Save pill y 342 to 372, card bottom y 403.
- Unfolded with suggestions open is worked out, not seen. `ComposerView` does not scroll again there when the list opens, so today's unfolded screen may differ from the drawing until the keys or the focus change.
- Whether SwiftUI scrolls a focused field on its own is unmeasured.

## Checks

- `check_ios_mockup.py`: safe area and both Duo frames pass. `system-font` faults, because the drawn app uses Cochin (decision `typography-cochin-and-mono`), as every mockup here does.
- Departs from: `phone-forms-and-mockup-size` asks for folded mockups only. The brief asks for both poses.

## Sources

- `native/Manifest/OrphanedView.swift` `ComposerView`, `keepSaveClear`, `inputBox`; `native/Manifest/MastheadScreen.swift` `RunningHead`, `scrollTo`; `native/Manifest/ControlViews.swift` `MiniLabel`; `native/Manifest/DuoSpine.swift`; `OrphanedModel.suggestions`; `OrphanedPaint`; `MastheadPaint`; `shared/tokens.json`.
- Measurement `duo-fold-and-keyboard`.
- Apple HIG, read 2026-12-23 as JSON, each answered 200: Layout, Typography, Accessibility, Buttons (44x44 pt hit region), Scroll views, Virtual keyboards.
