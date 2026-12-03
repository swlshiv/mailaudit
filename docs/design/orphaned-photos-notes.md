# Orphaned label photos: choices

1. Where the photo line and "Sending photos n of m / Stop" bar sit. Pick: at the top of the Ledger Sync panel, as the web places `photoSync` and `photoMsg` (src/app.jsx Sync panel). Gain: no sync words on Orphaned. Loss: Stop is one tab away. Orphaned options (a reserved 44 pt row, or a bottom overlay) are drawn. Departs from: `ruled-head-one-advisory-entrance`. Owner grant: yes.
2. Photo advisory on Orphaned: only the photos-unreadable copy, in the existing `SyncAdvisoryLine` slot (web `syncSays`). Gain: one line, one home. Loss: native `SyncLine` needs that case. Pick: this.
3. "Photo of the label" is a Menu with a primary action. A tap opens the camera, and a press and hold shows Take Photo and Choose from Library. Gain: keeps the web's one tap (`capture="environment"`). Loss: the library is hidden behind the hold. A plain Menu option is drawn. Pick: primary action.
4. Menu items are in title case (Apple HIG Menus, read 2026-12-02), not the brief's sentence case. Gain: native. Loss: differs from the brief's words. Pick: title case.
5. Draft Remove: the web's 22 pt red corner mark with a 44 pt hit box. Tiles are 20 pt apart, on their own row 20 pt under the button, so each box is 3 pt clear. Gain: the web's look. Loss: the first photo makes the composer 76 pt taller. The `PhotoStrip` frame must hold the 20 pt above the tiles, because today it clips at 56. A Remove button under each tile is drawn. Pick: corner mark.
6. Busy: "Adding…" at 0.6, disabled, and it keeps the 149 pt width. Gain: the control does not move under the thumb. Loss: departs from the web, where the button shrinks. Pick: keep the width.
7. Card strip: 56 pt tiles, 8 pt apart (`PhotoStrip` spacing), 8 pt under the note. The Lost tile is manila, reads "Lost", and is not a button; its accessibility label is the full sentence. Viewer: scrim, picture with 16 pt padding and radius 8, a tap closes it (web `PhotoViewer`). Pick: web parity.
8. Builder items, outside design scope:
   - The loading fill is `Color.secondary` but should be manila (`orphaned-colours-by-meaning`).
   - No Lost tile exists in Swift.
   - The tile label is "Open label photo"; the web says "View photo".
   - The bar has no Fetching direction, and its font should be the mono micro label.
   - `NSCameraUsageDescription` is missing.
   - The 466 x 678 size comes from the brief and measurement `duo-fold-and-keyboard`, because `layout.py devices` prints `unknown`.
