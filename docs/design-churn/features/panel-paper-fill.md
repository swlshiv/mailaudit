# panel-paper-fill: Should an overlay panel get a rule under its foot, and may it run past its card?

**Set:** panel-paper-fill | **Change size:** small | **Where:** web
**Mockups:** docs/design/panel-paper-fill.html, docs/design/panel-paper-fill-notes.md
**Already ruled or built:**
- head-panels-carry-paper-fill: An overlay panel takes the paper fill, so the rows under it do not show through. Owner confirmed it for Sorted by and History (item 63 a, 2026-11-18 21:56 CST). Built.
- head-panels-carry-paper-fill: Other overlay panels carry the paper fill by default. The owner has not confirmed this for them. Built.
- head-panels-carry-paper-fill: The no-fill option (item 63 b) is not chosen.
- motion-disclosure-panels-arrive: Disclosure panels overlay the list instead of pushing it down. Not built yet (debt panels-overlay-unbuilt).
- no-layout-shift-under-pointer: No row moves when a panel opens. Feature F2 keeps each row's top where it is.

**Question:** Should an overlay panel get a rule under its foot, and may it run past the bottom of its card?

## Features
Each feature is one yes/no for the owner.
- **F1 Rule under the panel's foot** (tag: panels-overlay): If yes, an overlay panel gets a thin line along its bottom edge, to match the line under its top edge. Cost or catch: the panel grows 1 px, and nothing moves, because the panel sits out of the page flow. The row under the panel is still cut, now by a line. Adds to the paper fill above; it does not replace it. Seen in: docs/design/panel-paper-fill.html (frame "Paper fill, ruled foot"), docs/design/panel-paper-fill-notes.md (item 3).
- **F2 Overlay that runs past its card** (tag: panels-overlay): If yes, a panel taller than its card hangs below the card, over the rows underneath, and the card stops clipping it. Cost or catch: at 375 px, Sorted by runs 68 px past its card and cuts the Sync row through its text, and History cuts Backup. The card's rounded corners no longer clip its children, which is unmeasured on the Reset card's armed state. Seen in: docs/design/panel-paper-fill.html (fill frames), docs/design/panel-paper-fill-notes.md (sizes and sources, notes for the builder).
