# The view-state key check watches one accessor

**What.** `npm run test:key-state` reads only `func key()` in `KeyStore.swift`. A public accessor under another name, or one added in an extension in another file, passes. The gap closes when the check reads every public member of `KeyStore`.

**Status:** open.

**Decision:** `the-token-is-a-credential`.
