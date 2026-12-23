// The native Recent list and its Undo (recent-checks-can-be-undone). The words, states, groups and inverses come from
// the bundle (rules-run-in-javascriptcore). The API is stated in RecentStub.swift until the builder moves it.

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class RecentModelTests: XCTestCase {
    private typealias K = RecentKit
    private let day = OrphanedSandbox.day

    private func model(_ box: OrphanedSandbox, store: LedgerStore? = nil, bundle: URL = RulesGoldenTests.bundleURL) async throws -> RecentModel {
        let m = RecentModel(engine: try RulesEngine(bundleURL: bundle), store: try store ?? box.store())
        try await m.enterTab()
        return m
    }

    private func rows(_ m: RecentModel) -> [RecentRow] { m.days.flatMap(\.rows) }

    /// Counterspell checked at t0, then the clock moves to t0 + 5 s.
    private func oneCheck() throws -> OrphanedSandbox {
        let box = try makeOrphanedSandbox()
        try box.write(extra: [
            "received": [K.counter: 1], "receivedAt": [K.counter: K.t0], "checkedInAt": [K.counter: K.t0],
            "recent": [K.seeded("r1", K.t0, K.count(K.counter, 0, 1))],
        ])
        box.clock.t = K.t0 + 5_000
        return box
    }

    func testRowsAreNewestFirstWithTheBundlesWords() async throws {
        let box = try makeOrphanedSandbox()
        let golden = try K.golden()
        var seed = golden.ledger
        seed["recent"] = golden.entries.enumerated().map { i, e in e.merging(["id": "g\(i)"]) { _, new in new } }
        try box.write(extra: seed)
        box.clock.t = K.t0 + 5_000
        let m = try await model(box)

        try await m.open()

        let shown = rows(m).map {
            ["label": $0.label, "subject": $0.subject, "figure": $0.figure, "seller": $0.seller, "state": $0.state]
        }
        XCTAssertEqual(shown, golden.rows)
        XCTAssertEqual(rows(m).map(\.id), ["g3", "g2", "g1", "g0"])
        XCTAssertEqual(rows(m).map(\.at), [K.t0 + 3_000, K.t0 + 2_000, K.t0 + 1_000, K.t0])
    }

    func testTheWordsAreTheBundlesOwn() async throws {
        let box = try oneCheck()
        let m = try await model(box, bundle: try K.shim("rowLabel: function () { return \"<shim>\"; }"))

        try await m.open()

        XCTAssertEqual(rows(m).map(\.label), ["<shim>"])
    }

    func testRowsGroupByLocalDay() async throws {
        let box = try makeOrphanedSandbox()
        let now = K.t0
        let older = now - 3 * day
        try box.write(extra: ["recent": [
            K.seeded("a", older, K.count(K.bolt, 0, 1)), K.seeded("b", now - day, K.count(K.counter, 0, 1)),
            K.seeded("c", now - 60_000, K.count(K.brain, 0, 1)),
        ]])
        let m = try await model(box)

        try await m.open()

        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE MMM d"
        let date = f.string(from: Date(timeIntervalSince1970: older / 1000)).uppercased()
        XCTAssertEqual(m.days.map(\.label), ["TODAY", "YESTERDAY", date])
        XCTAssertEqual(m.days.map { $0.rows.map(\.id) }, [["c"], ["b"], ["a"]])
    }

    func testUndoWritesTheInverseAndAnUndoEntryOnce() async throws {
        let box = try oneCheck()
        let m = try await model(box)
        try await m.open()

        let ran = try await m.undo("r1")

        XCTAssertTrue(ran)
        XCTAssertEqual(try box.savedReceived(), [:])
        XCTAssertEqual(try box.savedReceivedAt(), [K.counter: K.t0 + 5_000])
        XCTAssertEqual(try box.savedCheckedInAt(), [:], "checkedBefore was null")
        try assertLog(box, [K.count(K.counter, 0, 1), ["kind": "undo", "of": "r1"]])
        XCTAssertEqual(rows(m).map(\.id), ["r1"], "the row changes in place and none is added")
        XCTAssertEqual(rows(m).map(\.state), ["undone"])
        XCTAssertEqual(rows(m).first?.undoneAt, K.t0 + 5_000)

        let after = try box.bytes()
        let again = try await m.undo("r1")
        XCTAssertFalse(again)
        XCTAssertEqual(try box.bytes(), after, "an undone row writes nothing")
    }

    func testUndoRunsTheBundlesUndoEntry() async throws {
        let box = try oneCheck()
        let m = try await model(box, bundle: try K.shim("""
        undoEntry: function (e, l, now) { return { ledger: { received: { shim: 1 }, receivedAt: {}, checkedInAt: {}, \
        stamps: {}, envelopes: [] }, undo: { id: "shim-undo", at: now, kind: "undo", of: e.id } }; }
        """))
        try await m.open()

        try await m.undo("r1")

        XCTAssertEqual(try box.savedReceived(), ["shim": 1])
        XCTAssertEqual(try box.log().last?["id"] as? String, "shim-undo")
    }

    func testAStampChangedSinceIsRefusedAndWritesNothing() async throws {
        let box = try makeOrphanedSandbox()
        let now = ["kind": "other", "note": "", "at": "2026-08-12", "updatedAt": K.t0] as [String: Any]
        let old = ["kind": "refunded", "note": "", "at": "2026-08-12", "updatedAt": K.t0 - 1_000] as [String: Any]
        try box.write(extra: ["stamps": [K.d1: now], "recent": [
            K.seeded("s1", K.t0 - 1_000, ["kind": "stamp", "gk": K.d1, "before": NSNull(), "after": old, "updatedAt": K.t0 - 1_000]),
        ]])
        let m = try await model(box)
        try await m.open()
        XCTAssertEqual(rows(m).map(\.state), ["changed"])
        let before = try box.bytes()

        let ran = try await m.undo("s1")

        XCTAssertFalse(ran)
        XCTAssertEqual(try box.bytes(), before)
    }

    /// Two steps on one card, then an undo of the first: the second survives.
    func testUndoOfTheFirstOfTwoStepsKeepsTheSecond() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["received": [K.brain: 2], "receivedAt": [K.brain: K.t0 + 1_000], "recent": [
            K.seeded("one", K.t0, K.count(K.brain, 0, 1)), K.seeded("two", K.t0 + 1_000, K.count(K.brain, 1, 2)),
        ]])
        box.clock.t = K.t0 + 5_000
        let m = try await model(box)
        try await m.open()

        try await m.undo("one")

        XCTAssertEqual(try box.savedReceived(), [K.brain: 1])
        XCTAssertEqual(rows(m).map(\.state), ["live", "undone"])
    }

    /// An assign made natively is undone from its row: the card, the envelope and one undo entry.
    func testUndoOfAnAssignRowPutsTheEnvelopeBack() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e2", [("Urza's Saga", 1)], note: "n2")]])
        let (orphaned, store) = try await box.open()
        try await orphaned.assign(envelope: "e2", to: K.d1)
        box.clock.t = K.t0 + 1_000
        let m = try await model(box, store: store)
        try await m.open()
        XCTAssertEqual(rows(m).map(\.label), ["ASSIGNED"])

        try await m.undo(rows(m).first?.id ?? "")

        XCTAssertEqual(try box.savedReceived(), [:])
        let back = try box.savedEnvelope("e2")
        XCTAssertEqual(OrphanedSandbox.entries(of: back), orphanedCards(("Urza's Saga", 1)))
        XCTAssertEqual(back["note"] as? String, "n2")
        XCTAssertEqual(try box.log().compactMap { $0["kind"] as? String }, ["assign", "undo"])
    }

    /// A restored envelope keeps a photo id only while this device holds the blob, and the row says so.
    func testUndoOfADiscardDropsAPhotoThisDeviceDoesNotHold() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["envelopes": [OrphanedSandbox.env("e1", [("Urza's Saga", 1)], photos: ["gone"])]])
        let (orphaned, store) = try await box.open()
        try await orphaned.discard(envelope: "e1")
        box.clock.t = K.t0 + 1_000
        let m = try await model(box, store: store)
        try await m.open()

        try await m.undo(rows(m).first?.id ?? "")

        XCTAssertEqual(try box.savedEnvelope("e1")["photos"] as? [String], [])
        XCTAssertEqual(rows(m).map(\.photoLost), [true])
    }

    func testRowsStayFrozenWhileOpen() async throws {
        let box = try oneCheck()
        let store = try box.store()
        let packages = try await box.packages(store)
        let m = try await model(box, store: store)
        try await m.open()

        await packages.step(key: K.brain, by: 1)

        XCTAssertEqual(rows(m).map(\.id), ["r1"])
        try await m.close()
        XCTAssertEqual(rows(m), [])
        try await m.open()
        XCTAssertEqual(rows(m).map(\.subject), ["Brainstorm", "Counterspell"])
    }

    /// The cell shows or hides only on tab entry.
    func testTheCellShowsOnlyFromTabEntry() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let store = try box.store()
        let packages = try await box.packages(store)
        let m = try await model(box, store: store)
        XCTAssertFalse(m.cellShown, "nothing to undo")

        try await packages.toggle(key: K.counter)
        XCTAssertFalse(m.cellShown, "no cell appears while the tab is on screen")

        try await m.enterTab()
        XCTAssertTrue(m.cellShown)
        XCTAssertTrue(m.cellLive)
    }

    /// The last undo leaves the cell's value as it read at open. Closing re-reads it, and the cell stays on screen.
    func testTheCellKeepsItsValueWhileOpenAndStaysAfterTheLastUndo() async throws {
        let box = try oneCheck()
        let m = try await model(box)
        try await m.open()

        try await m.undo("r1")
        XCTAssertTrue(m.cellLive, "the value stays while open")

        try await m.close()
        XCTAssertFalse(m.cellLive, "it reads Nothing to undo")
        XCTAssertTrue(m.cellShown, "and does not leave from under the finger")
        try await m.enterTab()
        XCTAssertFalse(m.cellShown)
    }
}
