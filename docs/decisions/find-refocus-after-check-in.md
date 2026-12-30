# A check-in under a search gives Find the keys back

Kind: build

Plan: docs/decisions/find-refocus-after-check-in.md#what-the-native-client-does (native)

**Status:** ruled. The keys-held condition is ruled (owner, page item 151 a, 17:13 CST Dec 3): refocus fires only when the keyboard was already up when check-in was pressed. The rest is ruled too: the owner asked for it on 2026-11-29 at 02:41 CST: after a check-in on the phone, open the keyboard again for the next card, maybe as a setting. The coordinator picked the details at 02:48 CST: the presses that add copies, the query selected, on by default, set per device, native only. The keys-held condition is the fix for design review shot 23 on the folded Duo: a person put the keys away with Return, checked in a line, and the pill rose over the checked line, so the check could not be seen.

**Holds while:** `PackagesModel.refocusRequest` in `native/ManifestKit/Sources/ManifestKit/Packages.swift` moves after a saved press that adds copies while `PackagesModel.findHoldsKeys` is true (the screen mirrors `finding` into it), and `FindPill` in `native/Manifest/FindPill.swift` takes focus on each move. `ViewOptions.refocusAfterCheckIn` is on when UserDefaults holds no value. The web calls no focus after a check-in.

Departs from: web — adds refocus after check-in (setting)

Departs from: web — refocus selects the query

## What the native client does

The next envelope's card is then one word typed, with no tap on the pill and no clear, when the keys were up when the press saved.

- A press that adds copies moves it: a line's check box, the stepper's plus, or Mark all received. The press must save.
- Find must hold a query that is not blank, Keep typing must be on, and the Find pill must hold the keys when the press saves. A person who put them away with Return keeps them away.
- An un-check, the stepper's minus, Clear check-ins, Undo, a stamp, a failed save and a load from sync move nothing.
- The Find pill takes focus (it held the keys already, so it keeps them), the keys stay up, and the whole query is selected, so typing replaces it. A pill that has focus keeps it. The pill on one page and the pill on the open Duo do the same.
- Only Packages refocuses. Tally's Find pill does not.
- No edit menu is meant to open over the list, and nothing in the list moves for the refocus (`no-layout-shift-under-pointer`).

## The setting

Keep typing is in the Find group of the Ledger tab, after Data, with a system switch. It is on by default. It is one flag of this device in UserDefaults (`native-files-are-frozen`). It is not in ledger.json and it does not sync (`saved-state-shape`).

## Showing

On native, the Tally's own "Hide received" toggle became the shared Showing: one choice in the Filters popover drives Packages and Tally, as the web's does (`ruled-head-showing-unreceived`).

**Pinned by:** `PackagesRefocusTests` pins the setting, its default, which presses move the request, and that a press with the Find pill's keys put away moves none. `native/ManifestUITests/FindPillUITests.swift` pins three UI cases. Each checks in one line of a card that has other unreceived lines, so the card stays listed under Unreceived. With Keep typing on and the keys up at the check-in, the whole query ends up selected. With Keep typing off and the keys up at the check-in, the query is left unselected. With Keep typing on and the keys put away by Return before the check-in, the keyboard stays away. The per-pull-request CI job runs none of the three (`native-ui-tests-not-in-ci`). No test pins the edit menu or the switch's haptic.

**Mockup:** `docs/design/showing-and-refocus.html` drew Showing and the Keep typing setting on the native client.

## See also

- `ledger-tab-holds-options` — the Find group that holds the setting.
- `phone-nav-is-bottom-bar` — the Find pill above the bar.
- `native-parity-table` — the row's native-only scope.
