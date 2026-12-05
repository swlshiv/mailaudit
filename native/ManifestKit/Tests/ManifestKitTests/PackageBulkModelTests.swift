// Mark all received, Clear check-ins and Undo on the Packages model (undo-removes-only-its-delta,
// recent-checks-can-be-undone, no-layout-shift-under-pointer, rules-run-in-javascriptcore).
//
// The rules are pinned in test/view-rules.test.mjs (V39) and BulkRulesTests. These cases pin the model's calls: what
// PackagesModel.bulk(gk:on:) and PackagesModel.undoBulk() write, in how many saves, at what time, and when the Undo ends.
// The shim cases prove the counts come from the bundle and Swift keeps no copy. The calls and their signatures are the
// contract in BulkSupport.swift. Red-first: until the builder adds them, each case fails on a throw that names the call.
//
// The ledger is LiveFixture.base with a chosen received map. Package A1 / Seller A holds a1 (qty 1) and a2 (qty 2), three
// copies. E1 / Seller E holds e1, F1 / Seller F holds f1. The Undo cases not in the UI tests (a check-in, a stamp, a Clear
// and a newer Mark all that adds a copy each end it) are only here, because a tab change, a restore and a Reset are not model calls.
//
// Fake fixtures only. No Keychain item is read.

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackageBulkModelTests: XCTestCase {
    static let gk = "A1::Seller A", eGk = "E1::Seller E", fGk = "F1::Seller F"
    static let a1 = "a1", a2 = "a2", e1 = "e1", f1 = "f1"

    /// A loaded model over LiveFixture.base. `now` is the store's clock; by default it reads `clock`, which a case moves.
    func rig(received: [String: Int], clock: PressClock = PressClock(1_000), now: (() -> Double)? = nil,
             engine: RulesEngine? = nil, stamps: [LiveStamp] = [], envelopes: [[String: Any]] = [], unreceived: Bool = false) async throws
        -> (model: PackagesModel, store: LedgerStore) {
        let store = try await LiveFixture.store(items: LiveFixture.base, stamps: stamps, engine: try LiveFixture.engine(), received: received,
                                                now: now ?? { clock.t }, envelopes: envelopes)
        let model = PackagesModel(engine: try engine ?? LiveFixture.engine(), store: store)
        try await model.load()
        // Showing off (every line of a card is listed, as before Showing existed) unless `unreceived` keeps the load's own
        // Unreceived, for the cases where a completed card must leave the list.
        if !unreceived { try await model.setHideReceived(false) }
        return (model, store)
    }

    func receivedAt(_ store: LedgerStore) -> [String: Double] {
        (store.snapshot()["receivedAt"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Double }
    }

    // MARK: Mark all and Clear

    /// Mark all writes every line of the package to its qty: the empty line, the part-in line, and the line already in. A
    /// key outside the package stays. The model reads the store again, so the card's lines and pill follow.
    func testMarkAllSetsEveryLineToItsQty() async throws {
        let (model, store) = try await rig(received: [Self.a2: 1, Self.f1: 1])
        XCTAssertEqual(store.received(), [Self.a2: 1, Self.f1: 1], "anchor: a2 is part in, a1 is out")

        try await bulking(model).bulk(gk: Self.gk, on: true)

        XCTAssertEqual(store.received(), [Self.a1: 1, Self.a2: 2, Self.f1: 1], "every line of A1 goes to its qty and f1 is left alone")
        XCTAssertEqual(model.received, store.received(), "the model reads the ledger again after the write")
        XCTAssertEqual(model.done[Self.a1], true, "a1 reads done")
        XCTAssertEqual(model.done[Self.a2], true, "a2 reads done")
        XCTAssertNil(model.pills[Self.gk], "nothing is owed on the card, so there is no pill")
        XCTAssertNil(model.checkInError, "a good bulk leaves no error")
    }

    /// Clear sets every line to 0: the key is gone, not stored as 0, and the other package's check-in stays.
    func testClearSetsEveryLineToZero() async throws {
        let (model, store) = try await rig(received: [Self.a1: 1, Self.a2: 1, Self.f1: 1])

        try await bulking(model).bulk(gk: Self.gk, on: false)

        XCTAssertEqual(store.received(), [Self.f1: 1], "a1 and a2 are deleted, not stored as 0, and f1 is left alone")
        XCTAssertEqual(model.received, store.received(), "the model reads the ledger again after the write")
        XCTAssertEqual(model.done[Self.a1], false, "a1 no longer reads done")
        XCTAssertNotNil(model.pills[Self.gk], "three copies are owed again, so the pill is back")
    }

    /// One bulk is one save and one clock reading, as the web's one touchReceived call. A clock that moves on each reading
    /// gives a loop of per-key writes away: two saves, two times. Clear restamps both keys too, so an un-check beats an
    /// older check on another device.
    func testOneBulkIsOneSaveAtOneTime() async throws {
        let clock = PressClock(5_000)
        let (model, store) = try await rig(received: [Self.f1: 1], now: { clock.t += 1; return clock.t })
        var saves = 0
        store.onLocalSave = { saves += 1 }
        var last = 0.0

        for on in [true, false] {
            saves = 0
            try await bulking(model).bulk(gk: Self.gk, on: on)
            XCTAssertEqual(saves, 1, "Mark all or Clear (on: \(on)) is one save")
            let at = receivedAt(store)
            let a1 = try XCTUnwrap(at[Self.a1], "a1 has no receivedAt after the bulk (on: \(on))")
            let a2 = try XCTUnwrap(at[Self.a2], "a2 has no receivedAt after the bulk (on: \(on))")
            XCTAssertEqual(a1, a2, "every key of the package carries the same time (on: \(on))")
            XCTAssertGreaterThan(a1, last, "the bulk restamps its keys with the time it was made (on: \(on))")
            last = a1
        }
    }

    // MARK: Undo

    /// Undo takes back the press's own delta and keeps what the owner or a Worker apply wrote after it (web test 14.5). The
    /// ledger held a1 and f1. Mark all took a2's two copies. Then a1 and f1 were un-checked and e1 was checked. A snapshot
    /// restore would bring a1 and f1 back and lose e1.
    func testUndoRemovesOnlyItsOwnDeltaSoALaterEditSurvives() async throws {
        let clock = PressClock(1_000)
        let (model, store) = try await rig(received: [Self.a1: 1, Self.f1: 1], clock: clock)

        try await assertBulkUndoKeepsLaterEdits(
            store: store, clock: clock,
            press: { try await bulking(model).bulk(gk: Self.gk, on: true) },
            undo: { try await bulking(model).undoBulk() },
            later: [Self.a1: 0, Self.f1: 0, Self.e1: 1], expect: [Self.e1: 1], restamped: Self.a2)

        XCTAssertEqual(model.received, store.received(), "the model reads the ledger again after the undo")
        XCTAssertEqual(model.done[Self.a2], false, "a2 no longer reads done")
    }

    /// debt mark-all-undo-keeps-checkin, F2: a later rise while the Undo is held. A remote apply, written to the store as the
    /// other cases here write one, un-checks a2 at 2 000 and checks it in again at 2 500. A Worker apply does not end the held
    /// Undo, so the Undo lowers a2 and must keep the 2 500 time of that rise, not give back the time from before the Mark all.
    func testUndoOfAMarkAllKeepsALaterRiseFromAWorkerApply() async throws {
        let clock = PressClock(1_000)
        let (model, store) = try await rig(received: [Self.a1: 1, Self.f1: 1], clock: clock)
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(store.checkedInAt()[Self.a2], 1_000, "anchor: Mark all stamped a2's check-in with the press time")
        clock.t = 2_000
        try store.commitReceived(Self.a2, count: 0)
        clock.t = 2_500
        try store.commitReceived(Self.a2, count: 1)
        try await model.load()
        XCTAssertEqual(model.bulkUndoGk, Self.gk, "anchor: a remote apply does not end the held Undo")
        XCTAssertEqual(store.checkedInAt()[Self.a2], 2_500, "anchor: the rise from the apply stamped 2 500")

        clock.t = 3_000
        try await bulking(model).undoBulk()

        XCTAssertNil(store.received()[Self.a2], "scope: the Undo took a2's remaining copy back out")
        XCTAssertEqual(store.checkedInAt()[Self.a2], 2_500,
                       "the Undo of a Mark all gave a2 the time from before the press and lost the later rise's check-in time")
    }

    /// The Undo is for the last Mark all. A check-in the owner makes through the model is the next write on this device and
    /// ends it, so a later undo call writes nothing.
    func testACheckInEndsTheUndo() async throws {
        try await assertUndoGone(after: { model, _ in try await model.checkIn(key: Self.a1, count: 0) }, "a check-in")
    }

    /// A hand check-in that lands while Mark all awaits the count of its Undo must end the Undo too. bulk sets bulkUndoGk only
    /// after takenBack returns, so the check-in's endBulkUndo runs before that and the Undo is offered over the later write.
    /// Red on main.
    ///
    /// No stub: the count is a call into the concrete RulesEngine actor. The test yields until `received` shows the press's
    /// counts, which the press writes just before it suspends on that call, then runs the check-in in the same main-actor turn,
    /// so the press cannot resume in between. That the press's resume queues behind this test's yield relies on the main
    /// executor running jobs in order. The language does not promise that. A gate on the engine call would remove the reliance.
    func testAHandCheckInWhileMarkAllAwaitsItsUndoCountEndsTheUndo() async throws {
        let (model, _) = try await rig(received: [Self.f1: 1])
        let press = Task { try await bulking(model).bulk(gk: Self.gk, on: true) }
        var looks = 0
        while model.received[Self.a2] != 2 {
            looks += 1
            guard looks < 1_000_000 else {
                XCTFail("the press never wrote its counts, so the check-in had no window")
                return
            }
            await Task.yield()
        }
        XCTAssertNil(model.bulkUndoGk, "scope: the press finished before the check-in ran, so the check-in missed its window")

        try await model.checkIn(key: Self.a2, count: 1)
        try await press.value

        XCTAssertNil(model.bulkUndoGk, "the hand check-in ended nothing: Mark all set the Undo after it, so the Undo is offered again")
        XCTAssertEqual(model.bulkUndoCount, 0, "the Undo count is the re-offered Undo's copies, so it is not 0")
    }

    /// The control for the case above: a hand check-in after Mark all has finished ends the held Undo at once. Same press,
    /// check-in and asserts, with the check-in after the press instead of during its Undo count. Green on main.
    func testAHandCheckInAfterMarkAllEndsTheUndo() async throws {
        let (model, _) = try await rig(received: [Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoGk, Self.gk, "anchor: Mark all holds its Undo before the check-in")

        try await model.checkIn(key: Self.a2, count: 1)

        XCTAssertNil(model.bulkUndoGk, "a hand check-in after Mark all ends the held Undo")
        XCTAssertEqual(model.bulkUndoCount, 0, "no Undo is held, so the count is 0")
    }

    /// A stamp is a write on this device too.
    func testAStampEndsTheUndo() async throws {
        try await assertUndoGone(after: { model, _ in try await model.stamp(Self.gk, kind: "claim", note: "") }, "a stamp")
    }

    /// Clear has no Undo of its own (the ask is its guard) and ends the one a Mark all left: a later undo must not
    /// bring back what the Clear took away, or undo what the Clear already did.
    func testAClearEndsTheUndo() async throws {
        try await assertUndoGone(after: { model, _ in try await bulking(model).bulk(gk: Self.gk, on: false) }, "a Clear")
    }

    /// A newer Mark all that adds a copy replaces the held Undo: the first press can no longer be undone.
    func testANewerMarkAllReplacesTheUndo() async throws {
        let (model, store) = try await rig(received: [Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        XCTAssertEqual(store.received(), [Self.a1: 1, Self.a2: 2, Self.e1: 1, Self.f1: 1], "anchor: both presses landed")

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), [Self.a1: 1, Self.a2: 2, Self.f1: 1], "undo takes back the newer press, E1's check-in, and no more")
    }

    /// A Mark all that adds nothing keeps the held Undo. A1's Mark all adds a1 and a2. Then Mark all on F1, whose only line
    /// f1 is already in, adds nothing: the Undo is still A1's, and undo takes back A1's delta. Before the fix, the second
    /// press cleared the held Undo, so undo did nothing.
    func testAMarkAllThatAddsNothingKeepsTheHeldUndo() async throws {
        let (model, store) = try await rig(received: [Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoGk, Self.gk, "anchor: the Mark all that adds copies holds its Undo")
        XCTAssertNotNil(model.rows.first { $0.gk == Self.fGk }, "anchor: F1 is a row, so the press below reaches the model")
        XCTAssertEqual(model.done[Self.f1], true, "anchor: f1 is in, so the Mark all on F1 adds nothing")

        try await bulking(model).bulk(gk: Self.fGk, on: true)
        XCTAssertEqual(model.bulkUndoGk, Self.gk, "a Mark all that adds nothing must keep the held Undo")

        try await bulking(model).undoBulk()
        XCTAssertEqual(store.received(), [Self.f1: 1], "undo takes back A1's delta: a1 and a2 are gone, and f1 stays")
    }

    /// Undo with nothing to undo does nothing: no write, no generation bump.
    func testUndoWithNothingToUndoWritesNothing() async throws {
        let (model, store) = try await rig(received: [Self.f1: 1])
        let generation = store.generation

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), [Self.f1: 1], "nothing to undo changes nothing")
        XCTAssertEqual(store.generation, generation, "nothing to undo writes nothing")
    }

    /// Mark all and Clear leave the stamps and the envelopes alone. A1 carries a stamp, and one envelope is held.
    func testMarkAllAndClearLeaveTheStampsAndEnvelopesAlone() async throws {
        let (model, store) = try await rig(received: [Self.f1: 1], stamps: [("A1", "Seller A", "other")],
                                           envelopes: [OrphanedSandbox.env("env-1", [("Ponder", 1)])])
        try await assertBulkLeavesStampsAndEnvelopes(store: store) { on in try await bulking(model).bulk(gk: Self.gk, on: on) }
    }

    /// A Mark all, then `act` (a write on this device), then an undo call. The undo must write nothing and leave the ledger
    /// as `act` left it.
    func assertUndoGone(after act: @MainActor (PackagesModel, LedgerStore) async throws -> Void, _ what: String,
                        file: StaticString = #filePath, line: UInt = #line) async throws {
        let (model, store) = try await rig(received: [Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        try await act(model, store)
        let ledger = store.received(), generation = store.generation

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), ledger, "\(what) ended the Undo, so the undo call must leave the ledger as it was", file: file, line: line)
        XCTAssertEqual(store.generation, generation, "\(what) ended the Undo, so the undo call must write nothing", file: file, line: line)
    }

    // MARK: the counts come from the bundle

    /// The real bundle with one rule replaced. A positive control proves the replacement is live before a model reads it.
    func shimmed(_ js: String, call name: String, _ args: String, expect: String) async throws -> RulesEngine {
        let engine = try RulesEngine(bundleURL: try probeBundleFile(js, for: self))
        let out = try await engine.call(name, args)
        XCTAssertEqual(out, expect, "the shim's override must be live, or this test proves nothing")
        let rest = try await engine.call("outstandingOf", "[[],{}]")
        XCTAssertEqual(rest, "{\"left\":0,\"value\":0}", "the shim must leave the other exports alone")
        return engine
    }

    /// Mark all writes the counts the bundle's bulkApply gives, and so does Clear. Swift's own qty and delete would give 1 and 2,
    /// then a1 gone: the shim says 7 for each line, and on Clear keeps a1 at 5.
    func testBulkWritesTheCountsTheBundleGives() async throws {
        let js = """
            Rules = Object.assign({}, Rules, { bulkApply: function (items, on, received) {
              var out = Object.assign({}, received);
              items.forEach(function (it) { if (on) out[it.key] = 7; else if (it.key === "a1") out[it.key] = 5; else delete out[it.key]; });
              return out;
            } });
            """
        let engine = try await shimmed(js, call: "bulkApply", #"[[{"key":"q","qty":1}],true,{}]"#, expect: #"{"q":7}"#)
        let (model, store) = try await rig(received: [Self.f1: 1], engine: engine)

        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(store.received(), [Self.a1: 7, Self.a2: 7, Self.f1: 1], "Mark all must write the bundle's counts")

        try await bulking(model).bulk(gk: Self.gk, on: false)
        XCTAssertEqual(store.received(), [Self.a1: 5, Self.f1: 1], "Clear must write what the bundle's bulkApply gives")
    }

    /// The Undo keeps the takes the bundle's bulkTakes gave at the press. The shim says every line took 1, where the real
    /// rule says 1 and 2, so the undo leaves a2 at 1. Swift's own qty minus count would take both copies back.
    func testUndoKeepsTheTakesTheBundleGave() async throws {
        let js = """
            Rules = Object.assign({}, Rules, { bulkTakes: function (items) {
              return items.map(function (it) { return { itemKey: it.key, take: 1, qty: it.qty }; });
            } });
            """
        let engine = try await shimmed(js, call: "bulkTakes", #"[[{"key":"q","qty":3}],{}]"#, expect: #"[{"itemKey":"q","take":1,"qty":3}]"#)
        let (model, store) = try await rig(received: [Self.f1: 1], engine: engine)
        try await bulking(model).bulk(gk: Self.gk, on: true)

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), [Self.a2: 1, Self.f1: 1], "undo subtracts the bundle's takes: a1 by 1, a2 by 1")
    }

    /// The Undo writes what the bundle's undoBulk gives. The shim puts the first line at 4 and keeps the rest as they are.
    /// Swift's own subtraction would delete a1 and a2.
    func testUndoWritesWhatTheBundlesUndoBulkGives() async throws {
        let js = """
            Rules = Object.assign({}, Rules, { undoBulk: function (takes, received) {
              var out = Object.assign({}, received); out[takes[0].itemKey] = 4; return out;
            } });
            """
        let engine = try await shimmed(js, call: "undoBulk", #"[[{"itemKey":"q","take":1,"qty":3}],{"r":2}]"#, expect: #"{"r":2,"q":4}"#)
        let (model, store) = try await rig(received: [Self.f1: 1], engine: engine)
        try await bulking(model).bulk(gk: Self.gk, on: true)

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), [Self.a1: 4, Self.a2: 2, Self.f1: 1], "undo must write the bundle's map for the pressed lines")
    }

    // MARK: bulkUndoCount, the count the Undo hint shows

    /// The count is the copies the held Mark all added. A1 has a1 in, so Mark all adds a2's two copies and the count is 2.
    func testBulkUndoCountIsTheCopiesMarkAllAdded() async throws {
        let (model, _) = try await rig(received: [Self.a1: 1, Self.f1: 1])

        try await bulking(model).bulk(gk: Self.gk, on: true)

        XCTAssertEqual(model.bulkUndoCount, 2, "the held Undo counts the two copies of a2 that Mark all added")
    }

    /// The undo takes the press back, so no Undo is held. The anchor shows the 0 is the undo's: the count was 2 before it.
    func testBulkUndoCountIsZeroAfterUndo() async throws {
        let (model, _) = try await rig(received: [Self.a1: 1, Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoCount, 2, "anchor: the held Undo counts two copies before the undo")

        try await bulking(model).undoBulk()

        XCTAssertEqual(model.bulkUndoCount, 0, "undoBulk() takes the press back, so no Undo is held and the count is 0")
    }

    /// A tab change, a restore or a Reset ends the held Undo through endBulkUndo(), so the count is 0 after it.
    func testBulkUndoCountIsZeroAfterEndBulkUndo() async throws {
        let (model, _) = try await rig(received: [Self.a1: 1, Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoCount, 2, "anchor: the held Undo counts two copies before endBulkUndo()")

        model.endBulkUndo()

        XCTAssertEqual(model.bulkUndoCount, 0, "endBulkUndo() ends the held Undo, so the count is 0")
    }

    /// A remote apply can lower a line the Mark all took from, and it does not end the Undo. The hint counts what undoBulk
    /// takes back now, which is BulkRules.undone against the ledger as it is, not the takes the press kept. a2 took 2 copies.
    /// A remote apply lowers a2 to 1, so undo takes a2's last copy and deletes it: the hint says 1, not the stale 2.
    func testBulkUndoCountIsWhatUndoWouldTakeBackAfterARemoteLowering() async throws {
        let (model, store) = try await rig(received: [Self.a1: 1, Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoCount, 2, "anchor: the held Undo counts the two copies of a2 that Mark all added")

        try store.commitReceived(Self.a2, count: 1)
        try await model.load()
        XCTAssertEqual(model.bulkUndoGk, Self.gk, "anchor: a remote apply does not end the held Undo")

        XCTAssertEqual(model.bulkUndoCount, 1, "undo would take back 1 copy of a2 now, since a2 is at 1, so the hint says 1")

        let copies = store.received().values.reduce(0, +)
        try await bulking(model).undoBulk()
        XCTAssertEqual(copies - store.received().values.reduce(0, +), 1, "undoBulk moves received by the count the hint showed: 1 copy")
        XCTAssertEqual(store.received(), [Self.a1: 1, Self.f1: 1], "undo deletes a2, which fell to 0, and keeps a1 and f1")
    }

    /// A check-in on another package ends the held Undo, as a check-in on this device does. Mark all on A1 holds the two copies
    /// of a2, then a check-in of e1 on E1 / Seller E ends it, so the count is 0. This passes on the old code too: a guard.
    func testBulkUndoCountIsZeroAfterACheckInOnAnotherPackage() async throws {
        let (model, _) = try await rig(received: [Self.a1: 1, Self.f1: 1])
        try await bulking(model).bulk(gk: Self.gk, on: true)
        XCTAssertEqual(model.bulkUndoCount, 2, "anchor: the held Undo counts the two copies of a2 that Mark all added")

        try await model.checkIn(key: Self.e1, count: 1)

        XCTAssertEqual(model.bulkUndoCount, 0, "a check-in on another package ends the held Undo, so the count is 0")
    }

    // MARK: The vacated Undo notice

    /// A Mark all that completes a card under Unreceived drops the card, so the held Undo has no card to sit on. The model keeps
    /// it as `vacatedUndo`: the card, the copies the Undo takes and the place the card held in `rows`, where the notice goes
    /// (undo-removes-only-its-delta). E1 is the second of four cards, sorted by seller, so its place is 1.
    func testAMarkAllThatDropsACardLeavesItsUndoAtThatCardsPlace() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        let place = try XCTUnwrap(model.rows.firstIndex { $0.gk == Self.eGk }, "anchor: E1 is listed under Unreceived")
        XCTAssertEqual(place, 1, "anchor: E1 is the second card")
        XCTAssertNil(model.vacatedUndo, "anchor: nothing is held before a Mark all")

        try await bulking(model).bulk(gk: Self.eGk, on: true)

        XCTAssertFalse(model.rows.contains { $0.gk == Self.eGk }, "anchor: Mark all completes E1, so Unreceived drops it")
        XCTAssertEqual(model.vacatedUndo, PackagesModel.VacatedUndo(gk: Self.eGk, seller: "Seller E", count: 1, index: 1),
                       "the held Undo sits at E1's place, 1, and counts the one copy it took")
    }

    /// The card at the end of the list: its notice takes the place after the last card, which is 3 here.
    func testTheNoticeOfTheLastCardTakesThePlaceAfterTheList() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        XCTAssertEqual(model.rows.last?.gk, "R1::Seller S", "anchor: R1 / Seller S is the last card")

        try await bulking(model).bulk(gk: "R1::Seller S", on: true)

        XCTAssertEqual(model.vacatedUndo, PackagesModel.VacatedUndo(gk: "R1::Seller S", seller: "Seller S", count: 1, index: 3),
                       "the notice of the last card holds the place after the three cards that remain")
    }

    /// Showing on Everything keeps a completed card on the list, so no notice takes its place. This passes on the stub too: it
    /// pins the no-notice state the stub already gives.
    func testNoNoticeWhileTheCompletedCardStaysListed() async throws {
        let (model, _) = try await rig(received: [:])
        try await bulking(model).bulk(gk: Self.eGk, on: true)

        XCTAssertTrue(model.rows.contains { $0.gk == Self.eGk }, "anchor: Everything keeps E1 on the list after Mark all")
        XCTAssertNil(model.vacatedUndo, "a card still listed has no vacated notice")
    }

    /// Undo takes back the copy, puts the card back in its place and ends the notice.
    func testUndoOnTheNoticeBringsTheCardBackAndClearsIt() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        XCTAssertNotNil(model.vacatedUndo, "anchor: the notice is up after the Mark all")

        try await bulking(model).undoBulk()

        XCTAssertNil(model.vacatedUndo, "Undo ends the notice")
        XCTAssertEqual(model.rows.firstIndex { $0.gk == Self.eGk }, 1, "Undo puts E1 back in its place")
    }

    /// Dismiss ends the notice and keeps the copy in, since nothing is taken back.
    func testDismissClearsTheNoticeAndKeepsTheCopyIn() async throws {
        let (model, store) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        XCTAssertNotNil(model.vacatedUndo, "anchor: the notice is up after the Mark all")

        model.dismissVacated(gk: Self.eGk)

        XCTAssertNil(model.vacatedUndo, "Dismiss ends the notice")
        XCTAssertEqual(store.received()[Self.e1], 1, "Dismiss takes nothing back: the copy stays in")
    }

    // MARK: Lapsed notices

    /// Two cards' Undos lapse, one each time the next Mark all lands, and the third card's Undo is held. Undo on the held card
    /// takes back only its own copy and ends only its own notice: the two lapsed notices keep their slots, so nothing below them
    /// moves under the pointer (no-layout-shift-under-pointer).
    func testUndoOnTheHeldCardKeepsTheLapsedNotices() async throws {
        let (model, store) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.gk, on: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        try await bulking(model).bulk(gk: Self.fGk, on: true)
        XCTAssertEqual(model.bulkUndoGk, Self.fGk, "anchor: F1's Mark all holds its Undo")
        XCTAssertEqual(model.lapsedUndos.map(\.gk), [Self.gk, Self.eGk], "anchor: A1's and E1's Undos lapsed, in that order")

        try await bulking(model).undoBulk()

        XCTAssertEqual(store.received(), [Self.a1: 1, Self.a2: 2, Self.e1: 1], "undo takes back F1's copy and no more")
        XCTAssertNil(model.bulkUndoGk, "undo ends the held Undo")
        XCTAssertEqual(model.lapsedUndos.map(\.gk), [Self.gk, Self.eGk],
                       "undo on F1 ends its own notice only: A1's and E1's notices must stay")
    }

    /// F1 lapses first, then E1, so the lapse order is the reverse of the cards' order. E1's and F1's notices both sit at index 1
    /// (A1 is the only card still listed before them), so they share a place, and place(of:) puts E1 first. They keep that order.
    func testTwoNoticesThatShareAnIndexKeepTheCardsOwnOrder() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.fGk, on: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        try await bulking(model).bulk(gk: "R1::Seller S", on: true)

        XCTAssertEqual(model.lapsedUndos.map(\.index), [1, 1], "anchor: E1's and F1's notices share index 1")
        XCTAssertLessThan(model.place(of: Self.eGk), model.place(of: Self.fGk), "anchor: E1 comes before F1 in the sorted source")
        XCTAssertEqual(model.lapsedUndos.map(\.gk), [Self.eGk, Self.fGk],
                       "notices that share an index keep the cards' own order, E1 then F1, not the order they lapsed in")
    }
}
