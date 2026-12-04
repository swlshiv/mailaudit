# The native audits skip only named, owner-ruled findings

The native UI tests run Apple's accessibility audit. It flags "Contrast failed" on a few elements whose colours clear 4.5:1. The owner ruled on 2026-10-27 12:25 CDT: skip the contrast check only for the Orphaned mini buttons Cancel, Edit and Discard, and the Tally "left" line. Each skip cites the measured table. Every audit check not named in this record stays on, on every element.

Any future skip applies to the shared skip area only (owner waiting-page item 99, "have on shared skip area only", 2026-11-21 20:26 to 20:28 CST). Item 99 itself is moot.

The measurement, 2026-10-27, in a scratch app with the real views: a bordered `MiniLabel` inside its 44pt frame flags contrast in every container. Ink on card measures 12.2:1 and red on card 5.5:1. The Tally "left" line flagged in 2 of 8 runs of identical code. No pixel a person sees falls under the floor (`palette-tokens-contrast-floor`).

The audit stays because it caught real defects in the same step: a shadow on a container, clipped text, and a dropped label.

The Tally meta line takes no skip. The owner ruled on 2026-10-27 19:28 CDT (waiting item 33) that a long set name in a Tally row's meta line ends in "…", as on the web (`card-tally-row-counts-first`). The owner also allowed a named skip of the clipped-text check on that line. Measured 2026-10-28: a `Text` with `lineLimit` and tail truncation makes the audit raise "Text clipped" with no element, so no identifier skip can match it. The line in `native/Manifest/TallyView.swift` (`metaLine`) is a hard-clipped full-width `Text` with its own "…" drawn over the edge when `onGeometryChange` measures an overflow. The "…" is hidden from accessibility, and the `Text` keeps the full label and the `tally-meta:<name>` id. The audit raises nothing on that line, so the tests use no skip for it.

A fifth contrast-only skip names the done row's detail line on the Packages card ("Test Set · Near Mint", inkSoft on greenSoft, 4.51:1 by the tokens), by the identifier prefix `PackageCard.doneDetailIDPrefix`. Only a done line carries that id. The skip reads that constant, never a copy. Owner ruling: waiting-page item 45 done-row-contrast-skip, answer a, 2026-11-08 15:23 CST, the contrast check only.

Four more skips. Each is named by the owner, except two readings of the Find pill's frame, the overlap scope and the pill's child exception, which are the coordinator's (see its bullet):

- **Disabled elements.** The owner ruled on 2026-10-21 22:02 CDT: `OrphanedUITests` skips contrast findings on disabled elements only (`inactiveContrast`), as WCAG 1.4.3 exempts inactive components. Owner ruling 138 a (13:22 CST Nov 29 2026) keeps the ready audit, `testAccessibilityAuditOrphanedComposerReady`, skipped until the Save fix lands. The 2026-10-21 ruling sits in the N7 note of `native-build-lanes`.
- **The system tab bar.** The owner ruled on 2026-10-21 that the Packages audit skips findings raised on the iOS tab bar, which the app does not draw. On 2026-10-27 14:26 CDT the owner extended it to the Ledger, Orphaned and Tally audits (`auditSkippingTabBar`). On 2026-10-28 16:40 CDT (waiting item 34) the owner widened it: the skip also covers findings on text wholly below the window and on text with any overlap with the tab bar, not only text more than half under it. The masthead pushes rows there, and no person sees them in that state. It does not cover a finding with no element. On 2026-11-06 (owner page item 148, pick b, "Any element") the owner ruled the scope: the skip takes any element with any overlap with the bar, and any element wholly below the window, not only text. In these audits a control partly hidden by the bar is therefore never checked (debt `tabbar-hides-partial-controls`). This clears the Packages-screen findings on "Alpha Cards" (y 779), which overlaps the bar, and the Stamp button (y 856), which lies wholly below the window.
- **The system keyboard.** The owner ruled on 2026-10-27 14:26 CDT: in the two composer audits only, skip findings on the keyboard's prediction cells (`TUIPredictionViewCell`). They reported "Element has no description" in the full suite of 2026-10-27, and the app does not draw them.
- **The Find pill's frame.** Owner, page item 95, option b, 2026-11-21 19:54 CST. The owner's label: "Skip the contrast audit on the pill's frame", with no paper band. The item's text: "The phone audit skips the contrast check on the pill's frame, named, and every other check stays on." Item 101, the paper band, is closed as moot by this answer. Two readings are the coordinator's, not the owner's, and are open to the owner if they differ. First, the skip takes the contrast type on any element whose frame shares area with the pill's frame, not the pill's frame alone. Second, the pill's own children, `find-field` (the prompt) and `find-clear`, stay audited. Both are reversible picks. The skip is built into the shared audit helper, `auditSkippingTabBar` in `AuditSkippingTabBarUITests.swift`: it reads the frame of the `find-pill` element it finds and asks `isUnderFindPill` (`FindPillSkip.swift`), which `FindPillSkipTests` tests. With no such element it skips nothing for the pill. Packages is the one native view that draws the pill. The rows it leaves unchecked are a debt, `find-pill-hides-row-contrast`.

**Holds while:** the skips in `native/ManifestUITests` name only these elements. One is the contrast type on the four named elements, which `TokenContrast` unit tests pin at 4.5:1 or more. The fifth is the contrast type on the done row's detail line (`PackageCard.doneDetailIDPrefix`). The shared audit helper adds a contrast-type skip on the frame of the Find pill it finds (owner, page item 95 b, 2026-11-21 19:54 CST). Its own children, `find-field` and `find-clear`, stay audited (coordinator pick). Another is contrast on disabled elements in `OrphanedUITests`. The tab bar, any element with any overlap with it, and any element wholly below the window are skipped (owner item 148, pick b, 2026-11-06). So are the keyboard prediction cells in the two composer audits. No skip names the Tally meta line; the truncated-meta audit raises no finding on it, while the shell and rows audits still flag it with the masthead (debt `tally-audit-contrast-flags`).

## The pull request skip list

Owner, page item 134 d, 2026-11-28 23:48 CST, in the item's words: "A check may join the pull-request skip list without asking you when every flagged color pair computes to 4.5 to 1 or more, a recorded gap lists the failing runs, and full and local runs keep running it." The list is `UI_KNOWN_RED` in the Makefile. It is not a skip inside an audit.

`testAccessibilityAuditOrphanedComposerReady` is on the list through item 134 itself, which asked about that check (coordinator reading, 2026-11-28 23:54 CST). One of its runs also raised a flag that is not a color pair, and one try of that run failed on that flag alone. The item did not name it (debt `orphaned-composer-contrast`). That reading covers no other check: the coordinator keeps a check with such a flag outside the rule.

## What the audits read

This adds no skip. Coordinator picks of 2026-11-28, 17:35, 18:34 and, for the stamped-card seed, 21:37 CST. Each audit below reads a seed that puts its subject on screen.

- Four Packages audits (stamp editor, remove armed, both bulk controls, undo) seed `ledger-two-orders.json`. Each first asserts its subject lies wholly between the window top and the tab bar top.
- The stamped-card audit seeds `ledger-one-order.json`, with the same assert. On CI the two-order seed flagged Dynamic Type on the second card only, on 2026-11-28. The reading, that the lazy list drops that card at larger sizes, is from the log and is not proven on CI.
- The three Tally audits (masthead on Tally, shell Tally screen, Tally rows) seed the same file, and assert every row lies wholly on screen. The pull request run checks them: the cause of their flags is fixed (debt `tally-audit-contrast-flags`, closed).
- Every audit that goes through `auditContrastFirst` makes the pixel checks, contrast and element detection, in a first call of their own, then every other type in a second (`auditPasses`). A call takes one screenshot when it starts, and the text-size checks move the screen inside it, so a single call judged contrast on the old picture. No type is left out.
- The all-received audit seeds `ledger-one-order.json`.

Why: with the full seed, the pinned running head covers text. The contrast flags sit at y 92-113, and the head at y 62-108. Scrolling back to the top instead puts the audited card under the tab bar: the card top sits at y 788-815, and the bar top at y 791. The audit then reads nothing of its subject. A skip under the pinned head was refused.

## See also

- `palette-tokens-contrast-floor` — the floor the token pairs clear.
- `tally-audit-contrast-flags` — the Tally audit flags, closed.
- `native-orphaned-colours-unbuilt` — the Orphaned flags this skip covers.
