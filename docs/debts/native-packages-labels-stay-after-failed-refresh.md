# A failed Packages label refresh is not retried on the next tab return

**What.** `PackagesModel.load()` sets `received` and `loadedReceived` before it throws a failure from `refresh` (`Packages.swift`, the label, pill and bar read). The rows then hold the new counts with empty or old labels, and the next `catchUp` finds no drift, so it does not read again. A failed read that throws earlier is retried (`catchUpAfterAFailedReadStillRereadsEveryRow`). The owner sees the "Could not read the list." line and old labels until another load runs (a restart, a Reset, a sync reply). The cause is a rules-engine or decode fault, not a damaged ledger file, so it is rare. A tap still counts from the store, so no check-in is lost. The gap closes when `load()` sets `loadedReceived` only after `refresh` succeeds, and a test pins a refresh failure followed by a tab return.

**Status:** open.

**Decision:** `three-views-share-one-switch`.
