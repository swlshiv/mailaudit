# The staleness clock measures agreement, not writes

The staleness clock is the last time this device agreed with the Worker. `syncedAt` is `workerSyncedAt`: the time of the last successful Worker reply, kept in the saved state so a reload keeps it. It never reads `pushedAt`, `pulledAt` or a GitHub peek (owner ruling 2026-10-12, default 5: the UI shows no GitHub state). That value is defined once. The decision, the line's copy and the Last sync row all read it.

**Holds while:** `syncedAt` in `src/app.jsx` is `workerSyncedAt`, and the save payload carries `workerSyncedAt`.

The clock measures agreement, not writes. A phone that only merges still agrees with the Worker, so it never reports itself stale. No agreement yet is a call in flight, or a failure that `serverDown` already raised. So there is no "never" state for the line. The Sync row reads `Not synced yet` until the first agreement (f956873 (L11f: GitHub-free photo, drain and restore copy; Sync row never reads Backed up without a Worker agreement), L11f GitHub-free photo commit), and that is copy only. `workerSyncedAt` is device-local: it is in the save payload and the load effect, and not in `snapshot()`, the backup or the merge.

**Pinned by:** the 24-hour stale state (`SYNC_STALE_MS` in `src/sync-rules.mjs`) by native tests only: the cases of `SyncLineTests` that give "stale", its `testTheStaleLimitIsInTheRulesBundle` for the value, and `SyncAdvisoryUITests.testAnOldBackupShowsItsLine`. No web test pins it. Tests 66.3 and 66.4 (group 66, test/app.test.mjs:9610-9645) pin the saved agreement time: it survives a reload, and a failed boot reply does not replace it. The `remoteInfo` effect keys on `[loaded, syncOpen]`, so a test must toggle the panel before it asserts. See `testing-check-something-rereads`.

**Guard:** `guardWords66` (group 66) reads the rendered Sync panel, which holds the Last sync row, at five sync states. It does not reach the stale state. See `ruled-head-one-advisory-entrance`.

## See also

- `ruled-head-one-advisory-entrance` — the line this clock feeds.
- `sha-accepted-only-after-apply` — the sha rule that keeps a pull honest about agreement.
- `pull-needs-a-key-too` — a case this clock must treat as broken sync.
