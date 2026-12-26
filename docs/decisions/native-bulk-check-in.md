# Native Mark all received and Clear check-ins

The iOS Packages card and the open Tally row carry Mark All Received and Clear Check-ins, as the web's do (`src/app.jsx` `bulkSet`). They sit in their own row under the card's 48pt Stamp-or-band slot. Departs from: the web puts them beside Stamp, but there a stamp's Save adds the band and moves Save under the thumb, which `no-layout-shift-under-pointer` forbids. The invariant answers it, so it was not put to the owner.

**Holds while:** the web's card carries both controls beside Stamp, and the native card has no other home for them (the Packages head and the Ledger tab carry none, as on the web).

**Pinned by:** native/ManifestUITests/PackageBulkUITests.swift:1 (Mark All Received and Clear Check-ins on screen; the labelled or dispatch jobs run it).

Departs from: `TallyModel.bulk(name:on:)` (`native/ManifestKit/Sources/ManifestKit/Tally.swift`) marks the product's copies sticky on a Mark all, and the web's `bulkSet` (`src/app.jsx`) leaves `sticky` alone. Under Unreceived the web drops the row, and its Undo with it, from under the pointer. The native Tally row and its Undo stay in place, which `no-layout-shift-under-pointer` requires. A native Packages card that a Mark all completes drops under Unreceived, as the web card does.

Departs from: the web's Undo goes with the dropped card (`src/app.jsx` `PackageCard`). Native puts a notice with Undo and a dismiss in the card's place (`PackagesModel.vacatedUndo`, `native/Manifest/UndoNoticeBar.swift`), as `undo-removes-only-its-delta` asks of an Undo notice. Another write on this device ends that Undo. The notice then keeps its place with no controls, so the cards below do not move. A tab change, a restore or a Reset drops every notice. Notices that share a place keep the cards' order.

The Clear ask names one card in the singular ("Tap Again to Clear 1 Check-in"), as the stamp ask does.

A control that cannot apply, such as Mark all once every card is in, keeps its slot, hidden, so the other control never moves under the thumb (`no-layout-shift-under-pointer`). The web removes it and lets the row reflow. The invariant answers this, so it was not put to the owner (orchestrator, 2026-10-29 00:27 CDT).

**Status:** open: no record holds the owner's chosen guard. Waiting item 41, `stamp-bulk-guard`, closed; its receipt is dated 2026-11-08. The web runs both controls on one tap, with no ask and no Undo. Native has pick (a): Clear asks with two taps and Mark all offers Undo.
