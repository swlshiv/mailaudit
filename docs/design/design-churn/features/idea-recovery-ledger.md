# idea-recovery-ledger: Should one strip on Packages total the money at risk, claimed, recovered and written off?

**Set:** idea-recovery-ledger | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/recovery-ledger.html, docs/design/design-churn/ideas/plans/loss-and-claims.md (its "Phase 2: proof-at-the-door and recovery-ledger, fleshed out" section, recovery part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `a-refund-leaves-every-count` (ruled, built): a refunded package leaves every count and the list. The strip's Recovered total and the net figures count refunded packages, so this rule changes for them.
- `one-stamp-per-package` (ruled, built): six fixed stamp kinds, including Claim filed and Partial refund. Written off would be a seventh kind.
- `stamped-package-hides-lost-flag` (ruled, built): a stamp hides the lost-mail warning. The At risk total reads the warning, so a claimed package leaves that total.
- `lost-mail-flags-use-order-date` (ruled, built): the 14 and 30 day warnings. At risk reads them.
- `cost-basis-excludes-ship-and-tax` (ruled, built): the Tally basis is price times quantity. A refund amount changes net cost.
- `orderwand-csv` (the CSV schema): the file has a Refund Amount column, so a refund figure may already be in the file.
- `orphaned-mail-never-decides` (invariant): a possible orphaned match for a claim is a suggestion, never an assignment.

**Question:** Should one strip on Packages total what is at risk, claimed, recovered and written off, with each state worked out from the stamps and warnings you already have?

## Features
Each feature is one yes/no for the owner.
- **F1 Totals strip for at risk, claimed, recovered and written off** (tag: recovery-strip): If yes, a strip on Packages shows each total with its count. Cost or catch: a derived view with no new stored state, but Recovered and net counts clash with `a-refund-leaves-every-count`. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html (strip: "At risk", "Claimed", "Recovered", "Written off").
- **F2 At-risk list, oldest first** (tag: lost-mail-flag): If yes, tapping At risk lists those packages, oldest first, each with its day count. Cost or catch: reads the existing lost-mail warning. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html (at-risk row). Overlaps: idea-proof-at-the-door#F7.
- **F3 Refund amount, filled from the order price** (tag: refund): If yes, marking a package Refunded asks for an amount that defaults to the claimed cards' price and can be edited. Cost or catch: a new optional amount on the stamp, under `saved-state-shape`. The CSV's Refund Amount column may fill it instead. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html ("Refunded", amount control). Overlaps: idea-seller-record-card#F8.
- **F4 Written off stamp for claims you give up** (tag: refund): If yes, a new Written off stamp moves a claim out of At risk. Cost or catch: a seventh stamp kind, against the fixed list in `one-stamp-per-package`. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html ("Write off", "Written off").
- **F5 Arrived-after-refund sheet** (tag: refund): If yes, a card that arrives after its package was refunded opens a sheet with three choices: Repay seller, Keep, noted, or Refund was wrong. Cost or catch: Keep, noted needs a note, and the sheet saves a dated stamp. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html ("Repay seller", "Keep, noted", "Refund was wrong").
- **F6 Tally rows show paid, refunded and net** (tag: money-view): If yes, each Tally row shows what was paid, what was refunded, and the net. Cost or catch: changes the Tally count for refunded copies, which `a-refund-leaves-every-count` excludes today. Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html (Tally rows: "paid", "refunded", "net $"). Overlaps: idea-landed-cost#F7.
- **F7 Suggest a card from the orphaned pile for an open claim** (tag: claim-helper): If yes, the Orphaned pile may offer a possible match for an open claim. Cost or catch: suggests only; you still assign it (`orphaned-mail-never-decides`). Seen in: docs/design/design-churn/ideas/mockups/recovery-ledger.html ("Orphan match").
