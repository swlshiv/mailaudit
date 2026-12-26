# The native app has no route to the kept copy

**What.** No native view opens the kept copy, and no lane records a route to it. History (lane N9 (the version store lane)) lists the versions store only, and the kept copy is a file beside ledger.json, so History does not list it. When a load drops entries, the native app keeps the original on the device as a kept copy, and its notice line says so. The gap closes when the notice leads to the kept copy, and a test pins that route.

**Status:** open.

**Decision:** `native-ledger-is-raw-json`.
