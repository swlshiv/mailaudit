# The native app opens on Ledger, not Packages

**What.** The web app opens on Packages, the working view for mail day. The native app opens on Ledger: `startTab` in `native/Manifest/RootView.swift` returns the Ledger tab. `native-build-lanes` states the difference and gives no reason. `phone-nav-is-bottom-bar` sets the tab order, not the opening tab. The gap closes when the app opens on Packages and a test pins it. The UI tests that expect Ledger at launch change with it.

**Status:** open. No lane is briefed.

**Decision:** `phone-nav-is-bottom-bar`.

**Decision:** `native-parity-table`.
