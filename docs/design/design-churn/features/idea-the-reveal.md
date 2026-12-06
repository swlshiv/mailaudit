# idea-the-reveal: Should checking in a card turn it face-up, with the day's pulls gathering in one tray?

**Set:** idea-the-reveal | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/the-reveal.html, docs/design/design-churn/ideas/plans/delight.md (its "Phase 2: mail-forecast and the-reveal, fleshed out" section, the-reveal part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `duo-card-in-hand` (Card in Hand on the iPhone Duo, built): its "Today's pile" on the left page already lists cards checked in today. A pulls tray on web and iPhone would overlap it.
- `motion-the-check-tick-is-written` (ruled, built): the check tick draws in 300 ms. It fires hundreds of times on mail day, so a slower motion reads as lag. A flip should stay at or under that.
- `motion-reduced-leaves-it-drawn` (ruled, built): with motion off, each result stays drawn. The mockup's Reduce Motion fade keeps that.
- `motion-nothing-may-reflow` (ruled, built): animations touch only opacity, transform, colour and shadow, inside a fixed box.
- `no-layout-shift-under-pointer` (invariant): the flip happens inside a fixed box, so nothing moves under the pointer.
- `motion-the-stamp-lands` (ruled, built): a Received stamp already lands with motion, so a flip is a second motion of the same kind.
- `recent-checks-can-be-undone` (the recent-checks log): the tray's undo runs through the log. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).

**Question:** Should checking in a card flip it face-up in place, and gather the day's cards in one tray?

## Features
Each feature is one yes/no for the owner.
- **F1 Flip each card face-up on its tick** (tag: reveal-motion): If yes, one tap flips the card's row face-up in about 250 ms, with a soft haptic. Cost or catch: sits under the 300 ms tick ceiling (`motion-the-check-tick-is-written`) and must keep the layout still. Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html ("Mid-flip" state; "flip").
- **F2 Reduced motion turns the flip into a fade** (tag: reveal-motion): If yes, the Reduce Motion setting swaps the flip for a fade. Cost or catch: none; it follows the system setting. Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html (Motion control "System"; "fade"; "Reduce").
- **F3 Today's pulls tray with the day's received cards** (tag: today-tray): If yes, a tray opens on Today, showing today's received cards in a grid. Cost or catch: the iPhone Duo's Today's pile already does this (`duo-card-in-hand`), so web and the other layouts are the new part. Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html ("Today" tray: "Today, 9 cards from 3 envelopes").
- **F4 Day's total folded shut in the tray** (tag: money-view): If yes, the tray's money total stays folded shut until you open it. Cost or catch: a money figure on the tray, read from the same cost data. Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html ("folded shut").
- **F5 Photo of the pull** (tag: photo-viewer): If yes, the tray offers "Photo of the pull", which attaches the package photo. Cost or catch: native has no photo screen yet (`native-photo-screens-unwired`). Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html ("Photo of the pull").
- **F6 "Found its way home" on a flagged package** (tag: lost-mail-flag): If yes, a package that was flagged lost shows a one-time "Found its way home" when it is checked in. Cost or catch: derived from the flag and the check-in time. It never clears the claim stamp. Seen in: docs/design/design-churn/ideas/mockups/the-reveal.html ("Found its way home").
