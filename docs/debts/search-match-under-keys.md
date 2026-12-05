# A typed search leaves its match under the keyboard

**What.** While a Packages search is typed with the keyboard up, the masthead stays on top and the matching card sits under the Find pill and the keys on the folded and open iPhone Duo. On the iPhone 18 Pro only the card's header shows. Seen in simulator shots on 2026-11-29, where a design review failed those Duo screens. The web is not measured. The gap closes when a typed search shows its first matching line above the pill with the keyboard up.

**Status:** open. A fix is in draft: after a query lands with the Find field holding the keys, the list scrolls the first card to the upper part of the space above them (`FindPillUITests` pins the phone; `DuoFindPillUITests` pins the folded Duo, which only the hosted duo-ui run executes). The debt closes when that run is green on main.

**Decision:** `search-filters-inside-package`.
