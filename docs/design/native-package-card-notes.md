# Native package card: design notes

Mockup: `docs/design/native-package-card.html`. Designer kind: informed. Sample data only. One proposal, at parity with the web card, so there is nothing to cull.

The web is the model: `PackageCard` in `src/app.jsx`. The native card today is `PackageRow` in `native/Manifest/PackagesView.swift`.
It draws the fix for two debts: `native-card-no-collapse` and `native-card-lost-flags-unbuilt`.

Deep links: `#s=open`, `closed`, `glyphs`, `maybe`, `deadline`, `stamped`, `completed`, `taps`. Add `&p=folded` or `&p=unfolded` for one pose, and `&l=0` to hide the labels.

## Departures

Departs from: the clear space around the order link. The web keeps 13.5 px of plain header above and below the link's touch area, in a 115 px header (`PackageCard`, the order id line; `order-id-button-stops-propagate`). This card keeps today's native header, 88 pt, where the link's 45 pt box touches the date line and the Stamp row.

- Gain: each card is about 27 pt shorter, and the header keeps its shipped geometry.
- Loss: the date line now takes a tap, so a tap a little low on it opens TCGplayer and does not fold the card.
- Other way, not drawn: the web's spacing, with a header of about 115 pt.
- Pick: 88 pt. The web's gap was sized for Chromium's touch adjustment, and iOS is unmeasured (`ios-touch-adjust-unmeasured`). Not blocking. Owner grant: no.

Three more differences are already recorded, so they are not asked again:

- Mark All Received and Clear Check-ins sit in a row under Stamp, and a control that cannot apply keeps its slot (`native-bulk-check-in`).
- The seller shrinks before it truncates, and the order link's 45 pt frame is in the layout (`order-id-button-stops-propagate`).
- Only the box checks a line in (`native-row-tap-box-only`).

## Choices

1. **A header tap opens or closes the card.**
   - Read from: the header `div`'s `onClick` in `PackageCard`.
   - Gain: finished packages fold to 90 pt, or 138 pt with a stamp.
   - Loss: the text column starts 48 pt further right than today, to make room for the chevron.
   - Pick: as the web. The header keeps one size, 88 pt, open and closed, so nothing above the tap moves.
2. **The chevron leads, in a 44 pt column.**
   - Read from: the chevron `button` in `PackageCard` (44 wide, 16 down, text 16 after it, a 200 ms turn).
   - It points right when closed and down when open. Apple's disclosure triangle does the same.
   - It is the control VoiceOver reads: "Collapse" or "Expand", then the seller and the order id.
   - Loss: the header text starts 3 pt right of the item names. The web has a similar step.
   - Pick: as the web.
3. **What a closed card shows.**
   - Read from: the `open &&` block in `PackageCard`. The stamp band, the stamp editor and the edge bar are outside it.
   - Closed keeps the header, the band if stamped, the bar if partly in, and an editor that is open. It drops the Stamp button, the check-in row, the lines and the "more lines" footer.
   - Pick: as the web.
4. **A card starts open if it still owes a copy, and closed if it does not.**
   - Read from: `useState(!done)` in `PackageCard`. Nothing changes it later but a tap.
   - So the tap that completes a package leaves its card open (`no-layout-shift-under-pointer`).
   - Both finished states show only with Showing on Everything. Under Unreceived a finished package leaves the list at once (`ruled-head-showing-unreceived`).
   - Pick: as the web.
5. **The warning leads the date line.**
   - Read from: `lost` and the date line in `PackageCard`, and `lostMail` in `src/view-rules.mjs` (`lost-mail-flags-use-order-date`).
   - Amber from day 14, red from day 30. Untracked orders only.
   - Any stamp hides it (`stamped-package-hides-lost-flag`), and so does a finished package.
   - Pick: as the web, word for word.
6. **The line is one line, cut with an ellipsis.**
   - Read from: the date line's `nowrap` and `ellipsis` in `PackageCard`.
   - Folded, the column is 243 pt wide. The amber line needs 305 pt, so it loses "untracked". The red line needs 477 pt, so it loses "contact seller", the date and "untracked".
   - Unfolded, both fit whole.
   - Loss: folded, the order date is out of sight on a red card. VoiceOver must still read the whole line.
   - The widths hold for a bare date such as 2026-07-01, the form in the fixtures (`parseItems` stores `Ordered At` as written).
   - Pick: as the web. A second line would change the card's height when the warning goes.
7. **The date line keeps its height.**
   - A hidden copy of the glyphs ⚠ ● ○ sets the line's height, as the invisible widest pill does in `statusSlot`. It scales with Dynamic Type, where a fixed height would not.
   - In the mockup the line is 13 pt in every state, and completing or stamping the order moves no line.
   - Reason: `ItemRow` in `src/app.jsx` records that ⚠ can fall back to a taller font and grow its line.
   - Unproven here: Chromium measured 13 pt with and without the hidden copy, so the mockup does not show the growth. The builder's test must go red on iOS without the copy, or the copy is not needed.
8. **Tracked and untracked.**
   - Read from: `tracked` in `PackageCard`. A green ● and "tracked", or a manila ○ and "untracked". Neither value in the file shows the date alone.
   - The shape and the word carry the meaning, not the colour alone.
   - Pick: as the web.
9. **How the header tap lives beside the other controls** (state `taps`).
   - The order id keeps its own 45 pt area and never toggles, as the link's `stopPropagation` does.
   - A touch and hold on the seller or date selects. It is not a tap, so it does not toggle.
   - Stamp is not in the header on either client. It has its own 48 pt row under it (`StampSection`), so it needs no guard.
10. **Unfolded, the card stays one page wide.**
    - `duo-card-in-hand` keeps Packages on one page, so cards cross the fold. Skill `ios-apps` asks for a layout of its own in each pose. The repo's record wins here.

## For the builder

- Hold the open state by `gk`, and seed it again when the tab comes back (`PackagesModel.viewOpened`). The web's cards are made again on a view change, so a completed card is closed on return. Unverified: whether `@State` in a `LazyVStack` row survives a long scroll.
- Use a tap gesture on the header, not a button around it. A button would swallow the link and the selection.
- Unverified on a device: that a tap on selectable text reaches the header's gesture. Also, from iOS 27 a touch and hold gives a real range selection. The web ignores a click that ends with header text selected. Check that dragging a selection handle does not toggle the card. `native-card-gestures-unpinned` has no test for either.
- Sweep taps on the date line and the Stamp row, close to the order link, on a device. If they open TCGplayer, take the web's spacing.
- ⚠ and ▶ can draw as emoji on iOS. Use the text form (U+FE0E) or an SF Symbol.
- `lostMail` is in the shared bundle and `Package.tracking` is decoded already. Missing are a model entry per package and the view.
- The rows come and go at once. The web's laid-down opening is `native-motion-unbuilt`, not this card.

## Sizes and theme

| Pose | Size | Source |
| --- | --- | --- |
| Folded | 466 x 678 pt, tab bar from y 595 | `duo-fold-and-keyboard` |
| Unfolded | 951 x 669 pt, fold x 455.5 to 495.5 | `duo-fold-and-keyboard`; the height is from `find-pill-packages-duo-notes.md` |

`layout.py devices` prints `unknown`. The status bar foot is unmeasured and drawn at 20 pt. `phone-forms-and-mockup-size` asks for the folded pose only; the brief asked for both.
Light only: `native/project.yml` sets `UIUserInterfaceStyle: Light`. Card sizes above were measured in Chromium, not on a device.

## Apple pages read

Read 2026-12-23. Each answered 200 at its `tutorials/data` address.

- disclosure-controls: the triangle points inward from the leading edge when closed and down when open.
- buttons, accessibility: a 44 x 44 pt hit region; meaning by more than colour; 11 pt minimum text.
- typography, lists-and-tables: keep truncation low. Choice 6 goes against this on the folded pose, for parity.
- layout, tab-bars: safe areas, and one familiar layout as size classes change.
- SwiftUI `textSelection(_:)`: touch and hold selects; ranges from iOS 27.

## Checks

- `check_ios_mockup.py` gives one fault, `system-font`, on Cochin. Cochin is the app's own type (`typography-cochin-and-mono`), and the earlier native mockups carry the same fault.
- The impeccable detector gives one warning, `cream-palette`. The paper colour is the app's `paper` token.
