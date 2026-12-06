# photo-glance: How should a person look through the envelope photos?

**Set:** photo-glance | **Change size:** medium | **Where:** native
**Mockups:** docs/design/design-churn/mockups/photo-glance-blind-1.html, docs/design/design-churn/mockups/photo-glance-blind-1-notes.md, docs/design/design-churn/mockups/photo-glance-blind-2.html, docs/design/design-churn/mockups/photo-glance-blind-2-notes.md
**Already ruled or built:**
- `photo-thumbnails-and-viewer` (built, web): thumbnails are 56 px squares, and the viewer is a full-screen dialog that a tap anywhere closes.
- `native-photo-screens-unwired` (debt): the native photo strip and viewer are built in code, but no screen shows them and no control adds a photo.
- `native-photo-viewer-unpinned` (debt): no test pins the native viewer's traits or its Stop control.

**Question:** Should a person look at the envelope photos one large photo at a time, as a card file by day, as a list by day, or on a dial?

## Features
Each feature is one yes/no for the owner.
- **F1 Full photo with a plate** (tag: photo-viewer): If yes, one photo fills the screen, with a plate under it that names the sender and day and lists the cards. Cost or catch: a native photo view that no screen shows yet, and the sender line must stay in view when zoomed. Seen in: docs/design/design-churn/mockups/photo-glance-blind-1.html, docs/design/design-churn/mockups/photo-glance-blind-2.html. Overlaps: alternative to F3, F4 and F5 as the first screen.
- **F2 Step photo by photo across days** (tag: photo-viewer): If yes, Previous and Next move one photo at a time, across envelopes and days, newest first. Cost or catch: one press or swipe per photo. Seen in: docs/design/design-churn/mockups/photo-glance-blind-1.html, docs/design/design-churn/mockups/photo-glance-blind-2.html.
- **F3 Card file by day** (tag: photo-viewer): If yes, each day is a box of manila dividers, one per envelope, with the sender on a tab, and one divider stands open with its photo. Cost or catch: every envelope needs a sender name to show on its tab. Seen in: docs/design/design-churn/mockups/photo-glance-blind-1.html. Overlaps: alternative to F1.
- **F4 Mail log by day** (tag: photo-viewer): If yes, the first screen is a list by day, and each envelope shows cut down to its return address, with the sender and cards under it. Cost or catch: needs a crop of each photo to its return-address area. Seen in: docs/design/design-churn/mockups/photo-glance-blind-2.html. Overlaps: alternative to F1.
- **F5 Sorting dial** (tag: photo-viewer): If yes, a ruler of the mail sits under the thumb, with one notch per photo, a band per envelope and a tall line per day, and a drag or a tap opens that photo. Cost or catch: needs a loupe for small writing and a new haptic; it is a picture to learn. Seen in: docs/design/design-churn/mockups/photo-glance-blind-2.html. Overlaps: alternative to F1.
- **F6 Zoom to read small writing** (tag: photo-viewer): If yes, a double tap zooms at the point, drag pans, and a zoom button suits one-handed use. Cost or catch: a new zoom view on top of the photo screen. Seen in: docs/design/design-churn/mockups/photo-glance-blind-1.html, docs/design/design-churn/mockups/photo-glance-blind-2.html. Overlaps: extends `photo-thumbnails-and-viewer`, which has no zoom.
- **F7 Card line on the plate** (tag: photo-viewer): If yes, the plate lists the cards in one line, such as "4 cards: Ember Wyrm, Tidecaller Adept x2", instead of a count. Cost or catch: long lists are cut off. Seen in: docs/design/design-churn/mockups/photo-glance-blind-2.html.
