# Showing and refocus, native iOS: notes

Mockup: `showing-and-refocus.html`. Designer kind: informed. Native app only. Light theme only, because the app is held to light (`design-parchment-ledger`).

Owner ask, 2026-11-29 02:41 CST: after a check-in on mobile, reopen the keyboard for the next card, maybe as a setting. Also, Showing (Unreceived or Everything) on the Swift app.
Coordinator picks, 02:48 CST:
- Showing replaces Tally's toggle.
- On refocus, the whole query is selected.
- The setting is on by default, and it is set per device.

Deep links: `#s=f-ledger`, `f-ledger-off`, `f-ledger-dots`, `f-packages`, `f-before`, `f-refocus`, `f-refocus-off`, `f-empty`, `f-tally-today`, `f-tally`, `u-ledger`, `u-refocus`, `p-ledger`, `p-refocus`. There is no `t=` link, because the app has one theme.

## Items

1. **The Keep typing row.** This is the one new design. Owner grant: yes.
   - What:
     - It is row 2 of the Ledger tab's View group, under Showing.
     - Title: "Keep typing".
     - Sub line: "After a check-in, the keyboard stays up while the search has text. This device only."
     - At the trailing edge, a system switch, tinted with the accent.
     - The whole row is the control, as Showing's row is (`LedgerRow`, 52 pt minimum). It reads as one element: label "Keep typing", the switch's on or off value, and the sub line as the hint.
     - Default: on. It is stored per device. It does not sync, and it is not in the saved ledger.
   - Gain:
     - Apple's toggles page says to use the switch style in a list row, for a setting that turns something on or off.
     - The app already tints a switch with the accent (`TallyView.hideToggle`), so this is not a new look.
     - The switch shows no word. A word "On" would repeat the Sync row's "On" on the same screen (`ux-label-once`).
     - The sub line says the condition and the scope. Nothing on the row claims that the setting syncs (`ux-statements-are-true`).
   - Loss:
     - The View group gets a second control type next to Showing's dot value.
     - The sub line wraps to two lines on the 18 Pro.
   - Pick: this row.
   - Why it needs the owner:
     - It adds a row to the View group list in `ledger-tab-holds-options`.
     - It adds a per-device key outside the saved shape (`saved-state-shape`, `storage-keys-are-frozen`). The builder picks the store, likely UserDefaults, and the record gets a line for it.

2. **The dot value, not picked** (`#s=f-ledger-dots`).
   - What: "After a check-in", with the value "● Keep typing" or "○ Close keyboard".
   - Gain: it copies Showing's look exactly.
   - Loss: Showing chooses between two lists. This row turns a behaviour on or off, and Apple asks for a switch there. The row is also longer at the trailing edge.
   - Pick: no. The "Hide the dot-value label" button removes it.

3. **Refocus selects the query** (`#s=f-refocus`).
   - What:
     - After a check-in, the Find pill takes focus again and the keys stay up.
     - The whole query is selected, in the accent tint, with the two system handles.
     - The next letter typed replaces the query.
     - No edit menu shows.
   - Gain: the next envelope's card is one word typed, with no tap on the pill and no clear.
   - Loss: to add a word to the query, the person taps once to place the caret.
   - Pick: as ruled by the coordinator.
   - Departs from: web. The web refocuses nothing (`app.jsx` has no focus call after a check-in).
   - Build risks:
     - The edit menu must not open over the list.
     - The keys must not drop and rise. Keep focus through the press rather than restore it after the press.

4. **What happens today after a check-in: unknown in code.**
   - `PackagesView` has no focus code.
   - `MastheadScreen` uses `.scrollDismissesKeyboard(.automatic)` on Packages (`dismissesKeyboard` is false).
   - The FindPill field drops focus only on Return (`FindPill`, the newline read as the submit).
   - Frame `f-refocus-off` draws the owner's report: the keys go down and the query stays. The builder confirms on the simulator.

5. **Which presses refocus.** This is a default, not a ruling.
   - A line's check box that raises the count refocuses. So does Mark All Received.
   - An un-check, "One fewer", Stamp and Clear Check-ins do not refocus.
   - Nothing refocuses while the search is empty.
   - Tally does not refocus. The pill is on Packages only.
   - The sticky line (item 6) clears once the query changes (`app.jsx`, the effect that resets `sticky` on `query`).

6. **No move under the thumb** (`#s=f-before`, `#s=f-refocus`).
   - The checked line turns green at the same y, and the list does not scroll.
   - In both frames the keys are up, and the pill sits 8 pt above them (`findPill` keyboard lift).
   - Gain: `no-layout-shift-under-pointer` holds.
   - Loss: fewer rows show while the keys are up. On the folded Duo, about two short cards fit above the pill.

7. **Showing on Packages, a port of the web** (`src/view-rules.mjs` `filterPackages`, `src/app.jsx` `sticky`).
   - Already built on `origin/find-pill-skip`: the Kit's `Packages.filtered` passes `hideDone` and `sticky`, and `setHideReceived` and `setQuery` clear `sticky`. This lane's base has none of it (`Packages.swift` passes `hideDone: false`). The mockup tags it "Today on find-pill-skip".
   - Under Unreceived, a line that was received earlier is hidden.
   - A line just checked stays shown, in green, until Showing, the query, the range or the view changes.
   - The built footer `PackagesView.revealFooter` now counts the hidden received lines too: "+N more lines in this order", then "Show All" underlined.
   - A check-in that completes the whole order removes the card at once, even when a line is sticky. That is web behaviour (`filterPackages`, the `hideDone` branch), and it moves the cards below the removed one. This lane keeps it (`building-port-keeps-behaviour`). A later ruling could keep the card until the view changes.

8. **Empty list under Unreceived, with no query** (`#s=f-empty`).
   - What:
     - The sentence is the web's: "Everything here has been checked in." (`app.jsx`, the empty list). It is built on find-pill-skip (`PackagesView`, the empty view), with no control when the query is empty. This lane's base has no such state, because `noMatch` draws only with a query.
     - Option: a "Show Everything" control that sets Showing to Everything.
   - Gain: the list is not a dead end (`ux-unknown-is-not-empty`, one sentence and one control).
   - Loss: it puts a second home for Showing on the list.
   - Pick: no control, as on the web (`building-port-keeps-behaviour`). The "Hide the Show Everything control" button draws what is built.

9. **Tally's Hide received switch goes** (`#s=f-tally-today`, `#s=f-tally`).
   - Showing on the Ledger tab drives both lists, as the web's one `hideDone` does.
   - The Kit already reads both from one `ViewOptions.hideDone` on find-pill-skip (`Tally.hideReceived`).
   - Gain: one control and one name.
   - Loss: from Tally, the switch is a tab away.
   - Pick: remove it, as the coordinator confirmed.

10. **Duo open, the Ledger tab** (`#s=u-ledger`).
    - It is drawn as built: one full-width page. `DuoSpread.spreads` is false for `.ledger`, so the View card crosses the fold.
    - The ios-apps Mockups section asks for each pose to have its own layout. A two-page Ledger is its own question and not in this work.

11. **Haptic.**
    - `ux-haptics-feel-substantial` asks for a haptic on a switch.
    - Whether the SwiftUI switch gives one by itself: unknown.
    - If it does not, the builder adds `.sensoryFeedback(.selection, trigger:)` on the row.

12. **Sizes and sources.**
    - `layout.py devices` printed `unknown` for this repo, so each frame takes its size from a written source:
      - Folded Duo, 466 x 678 pt: `duo-fold-and-keyboard`.
      - Duo open, 951 x 669 pt: the width is from the measurement. The 669 pt height is from `step8-packages-tally-filters.html` only.
      - 18 Pro, 402 x 874 pt: from step8 (sim log).
    - Keyboard sizes:
      - Folded: 289 pt, the taller of the two outer-screen readings. It is the worse case for space, and the field disables autocorrection, so the real height may be 250 pt.
      - Open: drawn from y 405 pt, across the fold.
      - 18 Pro: unmeasured. The mockup borrows the folded 289 pt.
    - Top safe areas, 20 and 54 pt, are step8's guesses.
    - The switch is drawn to look right. Its size is SwiftUI's own, not a number from a page.

13. **Apple pages read 2026-11-29**, each answered 200, through `tutorials/data/design/human-interface-guidelines/<page>.json`:
    - toggles: use a switch in a list row, and prefer a switch for a setting.
    - accessibility: 44 x 44 pt default control size, 17 pt default text, 11 pt minimum.
    - layout: respect the safe area.
    - virtual-keyboards: choose the keyboard that fits the content. The Return key type may change.
    - typography and lists-and-tables were fetched; no number from them is used.

14. **Checks.**
    - `check_ios_mockup.py` reports `system-font`, because the content is set in Cochin. Every mockup in this folder gets the same fault. The app sets content in Cochin and numbers in Menlo (`typography-cochin-and-mono`), and the chrome uses the system font. This is a conflict between the check and that ruling. The safe-area and Duo-frame checks pass.
    - `label_once.py` on the full page lists repeats across frames, such as "Ledger" and "Lightning Bolt". Inside one frame, no label repeats.

15. **Base branch.**
    - This lane's base (b4629e78 (Merge remote-tracking branch 'origin/main' into claude/duo-folded-search-60703d), merge of main into duo-folded-search) has no View group in `LedgerTab`. Its `TallyView.controls` still holds the search field, the sort and the Hide received switch.
    - `origin/find-pill-skip` has the View group (`LedgerTab.viewGroup`), and its Tally has none of those three controls.
    - That branch also has Showing on Packages (item 7) and the empty sentence (item 8). Starting from it leaves only the Keep typing row, the refocus, Tally's switch on this base and the optional empty-list control as new work.
    - The builder needs that branch first, or a base that already contains it.

## Critique (impeccable, design review only, native)

Done before hand-off.
- Fixed: the sub line was cut to fewer words, and it says "stays up", which matches item 3 (the keys never drop).
- Fixed: the sticky line and the empty sentence were retagged as Today on find-pill-skip.
- Fixed: the Packages frame was redrawn so the pill does not cover the footer.
- Fixed: the footer's tag was changed from New to Today. It is built.
- Open, see item 7: the card that leaves at once on its last check-in moves the cards below it.
- Open, see item 10: the open Duo Ledger card crosses the fold.
- Open, see item 3: an appending search now takes one more tap.

## Lane answers, 2026-11-29

- Item 1: the owner asked for the setting. The coordinator confirmed the per-device key.
- Item 15: the lane starts from b4629e78 and ports only the Showing slice (coordinator pick, 02:48 CST).
- Critique question: the card leaves at once, as on the web.
