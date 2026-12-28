# Mail Day Ledger

A single-page tool for checking off TCGplayer card orders as the mail arrives. The
owner buys hundreds of low-cost cards from many sellers. The app reads OrderWand
CSV exports of that order history. It gives one checklist. Mark a card as
received, see what is outstanding and what it cost, and flag mail that may be
lost.

Three views read the same check-in data. **Packages** pairs an order with a
seller, and it is the working view for when the mail comes. **Tally** pools one product name
across every seller, which answers "did all four arrive" and carries the cost
basis. **Orphaned** holds a package that arrives with no way to tell who sent it.

The in-app masthead is MANIFEST. Home-screen labels read CH Post on iOS and web, and the extension reads CH Post. Project, repo and storage namespace follow neither. See `masthead-is-not-project-name`.

## How to read this file

This file is an index, and it holds no argument of its own. Rulings sit in records. Read only the records a task needs. No check: which records a task needs is the session's choice.

- `invariants/` holds a rule that must not break.
- `docs/decisions/` holds a ruling and the reason it still holds.
- `measurements/` holds a measured figure and how to re-measure it.
- `docs/debts/` holds one known gap per file, each pointing at its decision.
- `docs/plans/` holds unshipped work. `docs/specs/` holds how a shipped feature works now. `docs/todo.md` holds caught tasks not yet done. `.claude/rules/` holds rules for one folder.

Cite by slug. `npm run check:records` proves the corpus; its claims head `check-records.mjs`. Checked in part: claim 6 fails a numbered invariant cite.

An open question carries a `**Status:**` line. That line is the only thing that
separates a question still open from a ruling already settled, so keep it. Checked: `npm run check:records` (claim 7) fails an open thread with no Status line.

## Invariants

Eight rules. Breaking one costs the owner months of check-in data.

- `imports-merge-never-replace` — Imports merge, never replace.
- `no-layout-shift-under-pointer` — No layout shift under the pointer.
- `no-native-dialogs` — No native browser dialogs.
- `orphaned-mail-never-decides` — Orphaned mail never decides anything.
- `parser-filters` — Parser keeps only TCG purchases.
- `saved-state-shape` — Saved-state shape is fixed.
- `storage-keys-are-frozen` — Storage keys are frozen.
- `the-token-is-a-credential` — The device key, and any stored GitHub token, never enters the ledger, a backup, the repo, the bundle or React state.

## Process

- `masthead-is-not-project-name` — The masthead is not the project name. The extension is CH Post.
- `main-moves-only-by-pr` — Rule `git-main-only-by-pr` covers admins too.
- `records-hold-current-text-only` — Rule `speak-rewrite-superseded-in-place` covers records.
- `debts-hold-known-gaps` — Known gaps live in debts, one file each. Caught tasks live in `docs/todo.md`.
- `records-name-what-dates-them` — Each decision names the fact that would date it.
- `dependabot-security-only` — Dependabot opens security fixes only, as in claude-settings.
- `orchestrator-may-merge` — Who merges here, and what a batch checks first.
- `session-tiers-adopted` — This repo runs the session tiers, with the record branch `roadmap`.
- `silent-undo-verdicts` — What each old commit that took lines back did, one line each.
- `usage-pause-at-93` — Lapsed: sessions paused at 93% of the weekly usage.
- `invariants-cited-by-slug` — Invariants are cited by slug, never by number.

## Reference

A fact an agent needs, that argues nothing. Read the CSV record before touching the parser. No check: no check sees which record a session reads.

- `assets-and-icons` — Icon files and how to export them.
- `build-and-deploy` — Build, test and deploy commands, and `ios-ship testflight`.
- `cloud-session-reach` — What a cloud session can reach: the Worker, GitHub and the Mac.
- `live-verification` — What has run against real GitHub, a real device or a Worker probe.
- `orderwand-csv` — The OrderWand CSV schema and quirks.

## Open threads

A question this repo has not closed, or a risk it accepted on purpose. Each record carries a status.

- `a-host-migration-resets-storage` — A host migration resets phone storage.
- `auto-apply-happens-now` — A remote reply applies as soon as no press is in progress.
- `ci-runs-in-utc` — CI runs the suite outside UTC, so test 38.9 runs there.
- `itp-may-clear-storage` — ITP may clear storage after seven idle days.
- `nothing-recovers-without-the-key` — A fresh device needs its device key to recover.
- `photos-in-git-are-permanent`
- `ledger-private-source-public`
- `token-sits-on-shared-origin` — The device key sits on the shared Pages origin. Open.
- `vendor-toggle-undecided` — The vendor toggle stays undecided.
- `merge-later-change-wins` — Clock skew can pin a merge key, including a line's tracking stamp. Accepted risk.
- `design-churn-directions` — The design churn folder's directions are parked, no ruling.
- `design-mockups-parked` — The page-item mockups are parked, no ruling.

## Measurements

Each figure was measured in a real viewport or on a real device. A test cannot hold most of them, and each record says how to take the number again. Their index lines live with their subjects in `.claude/rules/`: `build-ci.md`, `native.md`, `screens.md`, `testing.md`, `sync.md` and `versions.md`.

## Build and deploy

Commands, checks and traps: `build-and-deploy`. iOS installs first, TestFlight as fallback: `native-ships-via-testflight`. `npm run deploy` opens a pull request rather than pushing to main: `git-main-only-by-pr` and `main-moves-only-by-pr`.
