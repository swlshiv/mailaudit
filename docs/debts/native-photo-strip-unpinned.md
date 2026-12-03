# No UI test shows an envelope card's photo strip or the Stop bar

**What.** No UI test shows the photo strip on an envelope card, or the Stop bar in the Ledger Sync panel. The strip needs a fixture envelope with photo ids. None exists: `shared/fixtures` holds no photo ids, and `native/project.yml` bundles only `ledger.json` and `ledger-long-seller.json`. No photo run exists under the UI stub either. `ManifestApp` builds the stub's `SyncClient` with no `photoSync`, and it sets `photoSync` only on the real-client path. The gap closes when a fixture with photo ids is bundled, a stub seam sets a photo run, and a UI test pins the strip and the Stop bar.

**Status:** open. The fixture and the stub seam are not built.

**Decision:** `photo-thumbnails-and-viewer`.
