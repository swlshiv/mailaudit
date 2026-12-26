---
paths:
  - "src/version-rules.mjs"
  - "src/app.jsx"
  - "src/entry.jsx"
---

# Saved versions

## Saved versions and recovery

A milestone is taken before the risky step, never after. Read these before changing anything that restores. No check: whether a session read them first is not seen by any check.

- `milestones-taken-before-risk` — Milestones save before the risky step.
- `a-restore-is-not-local` — A restore is not local. Tracking is the exception.
- `older-versions-come-off-branch` — Older versions come from the branch.
- `unwritable-store-says-so` — A broken version store must say so.
- `recovery-control-not-state-gated` — A recovery control cannot need the state it recovers.
- `retention-tiers-are-unioned` — Any one tier keeps a version.
- `hourly-tier-closes-the-gap` — The hourly tier keeps one version per hour for a day.
- `anchors-are-derived-not-stored` — Hour and day anchors are computed at prune time.
- `anchor-is-the-earliest-record` — An anchor is the earliest version of its bucket.
- `history-restores-a-saved-version` — History lists saved versions and restores one.
- `backup-files-restore-two-ways` — Backup files restore with or without photos.
- `every-restore-passes-applybackup` — Every restore passes through applyBackup.
- `recent-checks-can-be-undone` — Recent actions undone by tap; built on both clients.

## Measurements

- `ledger-and-seed-sizes` — Ledger and version sizes.
