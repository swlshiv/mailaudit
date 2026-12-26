# The Swift client runs the view rules in JavaScriptCore

**Status:** ruled. The owner ruled on 2026-10-11: "Run the JS in Swift". S2 landed in PR #63 (view rules extract, S2) and moved the first view rules to `src/view-rules.mjs`. S3 landed in PR #64 (pure view rules move, S3) and moved the rest of the pure view rules there. N1 landed in PR #75 (Swift project and rules bridge, N1). Its bridge runs the rules bundle in JavaScriptCore.

JavaScriptCore runs the same JavaScript rules module that the web app uses, so the view logic has one home. The Swift client holds no copy of a view rule. Lanes S2, S3 and N1 (all landed) build this.

**Holds while:** the view rules are JavaScript under `src/`, and the native client must run them offline on the device.

**Pinned by:** native/ManifestKit/Tests/ManifestKitTests/RulesGoldenTests.swift (the bundle in JavaScriptCore gives the golden output) and TallyModelTests.swift:519 (the model calls the bundle's sort).

Kind: build

Plan: docs/decisions/rules-run-in-javascriptcore.md#how-it-works (web)

Plan: docs/decisions/rules-run-in-javascriptcore.md#how-it-works (native)

## Why MANIFEST differs from Degen

Degen did a full Swift rewrite with server-side parsing. MANIFEST cannot copy that. Its view logic must run offline on the device, so a server cannot hold it.

## How it works

- S2 and S3 moved the pure rules out of `src/app.jsx` into `src/view-rules.mjs`. These are the helper functions at the top of the component, and the logic behind the memoized lists for Packages, Tally and the date range. The memos stay in the component and call the module. V1 to V12 in `test/view-rules.test.mjs` pin the moved rules. Lane N8 (the masthead and backup lane) moved `compact`, the masthead's money figure, from `src/app.jsx` into the same module, and V16 pins it.
- `build.mjs` adds a second esbuild IIFE. The build writes the rules bundle at native/ManifestKit/Sources/ManifestKit/rules.js. The bundle carries the view rules, `src/sync-rules.mjs`, `src/version-rules.mjs`, `src/photo-rules.mjs` and `src/recent-rules.mjs`, with `restampRestore`, `mergeSummary` and `tombstoneOf` from `src/merge-rules.mjs`.
- Swift loads the bundle into a JSContext. RulesEngine wraps one in an actor. LedgerStore.load is synchronous, so it uses a synchronous RulesCore of its own, and the app passes it the same rules.js it ships. Data crosses as JSON strings. JSON has no Set, so the bridge turns an argument `{"$set": [...]}` into a Set before the rule runs. `filterTally` takes its sticky copies this way.
- The bundle exports the sync rules: `SYNC_TIMEOUT_MS`, `SYNC_POST_MS`, `PRESS_TAIL_MS`, `PRESS_MAX_MS`, `pressHeld`, `backoffMs`, `isNewRev` and `KEY_RE`. `SyncClient` reads `SYNC_TIMEOUT_MS`, `SYNC_POST_MS`, `backoffMs` and `isNewRev` from there, and `syncStatus` maps each status. `PressGate` asks `pressHeld`, which holds `PRESS_TAIL_MS` and `PRESS_MAX_MS`.
- `money` is a view rule too: the web and the native Tally call it, so both round half up on the decimal value ($0.125 is $0.13, $1.005 is $1.01) and group in en-US. V15 pins it.
- The merge stays on the Worker, so it has one home. The bundle takes the functions of `src/merge-rules.mjs` named above, and those that `src/recent-rules.mjs` imports, `tombstoneOf`, `isLiveEnvelope` and `isCheckIn`, not the merge.
- Sticky rows and the frozen sort stay in the component. They hold the no-layout-shift state, see `no-layout-shift-under-pointer`. In the Swift client they stay in `TallyModel`, which calls `tallyGroups`, `sortTally`, `filterTally` and `outstandingOf`.

## Proof

- Swift tests assert that the rules engine output equals the golden files, except parse-items.json. The exclusion is in its own section, below.
- `check:rules` goes red when the committed bundle is stale.

## The parse-items exclusion

parse-items.json is one of the eight golden files. Swift tests do not check it. By orchestrator default of 2026-10-12, not an owner ruling, native has no parse-items test, because native never parses CSV. CSV import stays on the web app, see `csv-import-stays-web`.

**Holds while:** native never parses CSV.

This section is the one home of the exclusion. Other records cite `rules-run-in-javascriptcore` and do not restate it.

## Rejected

A Swift port of the view rules, pinned by golden files. It gives two homes one shared proof. It replaces the bridge in lane N1 with a lane of about 400 lines. The owner chose the bridge.

## See also

- `native-swift-rebuild` — the rebuild and Degen's rule that nothing is built twice.
- `shared-tokens-and-fixtures` — the golden files that pin the output.
- `native-reply-waits-generation` — the sync client that uses the sync constants.
