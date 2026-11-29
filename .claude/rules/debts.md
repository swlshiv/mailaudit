---
paths:
  - "docs/debts/**"
---

# Known gaps

Holds the known gaps outside the native app.

## Debts

One known gap per file under `docs/debts/`. Each carries a Status line and a Decision line that names its record or says none.

- `seed-in-public-history` — The seed stays in git history, deferred by the owner.
- `claim-11-fixed-edge-taps` — Claim 11 skips taps at a fixed control's edge.
- `chip-gap-tolerance-at-12px` — The chip-gap tolerance needs a 12px re-measure.
- `claim-9-fractional-box-edges` — Claim 9 can pass a box just under 44px.
- `tally-card-moves-at-320px` — Closed by the owner (item 62): no fix at 320px; decision `card-the-action-row-is-reserved`.
- `key-re-accepts-token-shape` — The key check accepts a GitHub token's shape.
- `received-at-size-unmeasured` — The size of receivedAt is unmeasured.
- `suite-hang-cause-unmeasured` — The 13-minute hang after the suite summary is unexplained.
- `card-action-row-unmeasured` — The action row at its tallest state is unmeasured.
- `card-eleven-px-step-unmeasured` — The 11px row step at 320px is unmeasured.
- `reset-leaves-sync-unpinned` — No test pins that an armed Reset leaves Sync open.
- `reset-all-keeps-token-unpinned` — No test pins that resetAll keeps the GitHub token.
- `token-state-and-bundle-unpinned` — Nothing pins the token's React-state or bundle guarantees.
- `ruled-head-heights-unremeasured` — The ruled head heights have not been re-measured.
- `photo-put-unrun-on-github` — The GitHub photo PUT and pull have never run.
- `tally-audit-contrast-flags` — Closed: the Tally audits judged contrast on an old screenshot; `auditPasses` fixes it.
- `web-armed-restore-moves` — The web armed Restore moves under the pointer.
- `reset-vs-worker-copy-unmeasured` — A Reset's effect on the Worker's copy is unmeasured.
- `notes` — One-line findings not likely in normal work.
- `recent-log-unbuilt` — The recent-actions log is not built in the native client.
- `recent-log-unmeasured` — The recent-actions log has one measurement to take.
- `recent-undo-under-bar` — A Recent UNDO cell can sit half under the bottom bar.
- `reimport-refresh-stays-on-device` — A refreshed name stays on the importing device, and the cloud CSV route refreshes nothing.
- `armed-reset-mistap-unmeasured` — A mis-tap beside the armed Reset box is unmeasured.
- `orphaned-reach-unpinned` — Re-import, Backup and Reset on Orphaned have no test.
- `panels-overlay-unbuilt` — Disclosure panels still push the list.
- `order-id-visible-unbuilt` — The Tally order id has no narrow-width rule.
- `tcgplayer-link-opens-history-list` — Closed by the owner (item 61): the link opens the exact order; decision `order-id-button-stops-propagate`.
- `header-gestures-unmeasured` — Header gestures are unmeasured.
- `ios-touch-adjust-unmeasured` — iOS touch adjustment near the order id link is unmeasured.
- `discard-keeps-draft` — Discard does not end a composer draft.
- `type-floor-unbuilt` — Some labels are below the 10px floor.
- `universal-link-unbuilt` — The universal-link key fallback is not built.
- `web-photos-have-no-backup` — No Worker snapshot covers a web photo.
- `web-reads-no-worker-snapshots` — Web History reads no Worker snapshot.
- `cloudflare-access-login-untested` — A Cloudflare Access login in an iOS home-screen app is untested.
- `backup-unwatched` — No alarm watches the backup after the watchdog is off.
- `worker-two-device-proof-unrun` — The two-device merge is not proven against the Worker.
- `sweep-settle-masks-30-13-stall` — The SWEEP_WAIT settle after 19.6 hides a stall at 30.13.
- `swift-stack-spacing-unset` — Swift stacks space by the platform default, not by shared values.
- `photoget-throw-counts-as-kill` — A throw counts as a kill in the photoGet test.
- `lost-photo-clock-is-envelope-age` — The lost-photo clock runs from envelope age.
- `lost-tile-waits-for-first-post` — The lost tile waits for the first POST.
- `failed-photo-download-no-retry` — A failed photo download is not retried.
- `half-open-socket-has-no-ping` — A half-open socket has no ping.
- `hidden-tab-apply-delay-unmeasured` — The apply delay on a hidden tab is unmeasured.
- `sync-latency-after-fix-unmeasured` — The sync delay with the press guard is unmeasured.
- `screens-45px-width-flake` — The screens check once measured every target 45px wide.
- `screens-touch-context-flake` — The screens check fails the touch context now and then, and passes on a rerun.
- `tracking-checker-unbuilt` — A future checker that passively checks tracking numbers. It blocks nothing.
- `orders-job-unbuilt` — The orders status screen is unbuilt, and the first live run has not happened.
- `claim-17a-ci-red-unexplained` — Claim 17a failed twice on CI, and why only those runs is unknown.
- `suite-flakes-under-load` — A suite case fails under load and passes on a re-run.
- `suite-size-placeholder-ungraded` — A measurement record can keep an unfilled placeholder and pass `check:docs`.
- `run-facts-restated-unread` — A session can restate CI run results it has not read.
