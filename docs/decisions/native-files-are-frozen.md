# Native file names freeze on first ship

Kind: process

Home: docs/decisions/native-files-are-frozen.md

**Status:** ruled. The owner accepted this on 2026-10-11 with the plan. Lane N3 (the ledger store lane) landed in PR #80 (ledger store red tests, N3) with a store that takes its file URL from the caller. Lane N5 (the native shell and Packages lane) creates the Application Support folder and `ledger.json`. `PhotoStore` (lane N10 (the photo lane)) creates the photos folder on its first put, and no app code calls it yet. `VersionStore` (lane N9 (the version store lane)) creates the versions folder on its first put. The first native ship, the install of 2026-10-22 19:42 CDT, froze these names, see `native-ships-via-testflight`. The kept-copy name predates that ship. Its milliseconds and numeric suffix are orchestrator defaults of 2026-10-12, not owner rulings.

The native client keeps its data in the folder Application Support. The file ledger.json holds the ledger, and it is written atomically. The folders versions and photos sit beside it. The kept copies of a mended ledger sit there too. These names froze at the first native ship, and they stay frozen.

**Holds while:** the owner's phone holds a native ledger.json, since the first pull filled Packages on 2026-10-22, see `native-build-lanes` and `native-ships-via-testflight`.

## Why they freeze

A renamed file orphans the data that a device already holds. The web app has the same rule for its storage keys, see `storage-keys-are-frozen`. The native names are the native copy of that rule. They are not the web keys, because the `mailday:` namespace is web storage.

## What lives there

- ledger.json holds the raw ledger, see `native-ledger-is-raw-json`.
- ledger.kept-<time>.json holds the original bytes of a ledger that load mended. The copy is written before the mend, and it is never overwritten. The time part is an ISO 8601 UTC time with milliseconds and the colons removed (orchestrator default of 2026-10-12). A numeric suffix goes before .json when the name exists: -2, -3 and on. For example, ledger.kept-2026-10-12T200402.123Z.json, then ledger.kept-2026-10-12T200402.123Z-2.json. See `native-ledger-is-raw-json`.
- versions holds the local versions. Native saves milestones only. A version is two files: <id>.bin holds the ledger bytes exactly as saved, and <id>.json holds its record (id, at, label, kind, lines, checked). The id is the letter v, the store's whole milliseconds, a dash, and 8 lowercase hex digits. A change to these names would hide the versions a device holds, so they freeze with the folder. `VersionFileNamesTests` pins them, and the folder name through `VersionStore.folder(besideLedger:)`, which the app uses.
- photos holds the label photos, one file each. A file is named by `photoName` in the rules bundle: the photo id, a dot, and an extension from the image type. The Worker route uses the same names. A change to that rule would hide the blobs a device holds, so the rule freezes with the folder name. A photo blob never enters the ledger, see `photos-stay-out-of-the-ledger`.
- The last sync time is not in this folder. It is one number in UserDefaults under the key dev.shivinate.manifest.lastSyncAt, the Last sync row's source. Renaming the key drops every saved time and the row reads "Not yet" after the next launch. `testLastSyncSurvivesARelaunch` (SyncPanelTests) writes the key out in full.
- The Keep typing setting is not in this folder. It is one flag in UserDefaults under the key dev.shivinate.manifest.refocusAfterCheckIn, never in ledger.json (`find-refocus-after-check-in`). Renaming the key drops the saved choice, and the setting reads on again.
- The device key is not in this folder. It lives in the Keychain, see `native-key-via-url-scheme`.

**Pinned by:** testTwoDamagedLoadsInOneSecondBothSucceed (LedgerStoreTests) pins the suffix path, because two loads at one instant get two names. `testKeptCopyNameCarriesWholeMilliseconds` (LedgerStoreTests) pins the millisecond format. testTheFolderIsPhotosBesideTheLedger (PhotoStoreTests) pins the photos folder name. testTheFileNameIsPhotoNameFromTheRulesAndRoundTripsToTheId (PhotoStoreTests) pins the file name. `testTheRefocusSettingIsSavedOnTheDevice` (PackagesRefocusTests) writes the Keep typing key out in full.

## See also

- `storage-keys-are-frozen` — the web rule that this mirrors.
- `native-parity-table` — the file row has the scope native-only.
