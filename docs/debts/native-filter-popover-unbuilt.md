# The native app lacks the Filters popover and the Canceled page

**What.** The web moved Showing, Sorted by, Orders from and the stamped filter into a popover by the Find pill, dropped the Ledger tab's View group, and made canceled orders a page of the Ledger tab (page items 153 to 158). The native app keeps its current screens: no Filters button, no Canceled card or page, and an `N stamped` cell in a ruled row on Packages. The gap closes when a lane builds the popover and the page natively, and a test pins each one.

**Status:** open. A later lane builds native parity.

**Decision:** `ledger-tab-holds-options`.
