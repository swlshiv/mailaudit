# A Mark all that completes a native package takes its Undo away

**What.** Showing starts on Unreceived. There, a native Mark all that completes a package drops its card at once, as the web card drops. The card held the Undo, so no control takes back that Mark all. `PackagesShowingTests` pins the drop. `PackagesModel` still holds the Undo, and no screen draws it. To reach the card again, set Showing to Everything. Its Clear check-ins takes back every check-in on the card, not only what the Mark all added. PR 238 holds a notice that keeps the Undo in the card's place. The gap closes when a lane builds a way back, or the owner accepts the loss.

**Status:** open. No lane is briefed.

**Decision:** `native-bulk-check-in`.
