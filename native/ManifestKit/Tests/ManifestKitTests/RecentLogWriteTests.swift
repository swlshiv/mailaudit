// Every native write logs one entry of the web's shape (recent-checks-can-be-undone, "What the log holds").

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class RecentLogWriteTests: XCTestCase {
    private typealias K = RecentKit

    private func sandbox(_ extra: [String: Any] = [:]) throws -> OrphanedSandbox {
        let box = try makeOrphanedSandbox()
        try box.write(extra: extra)
        return box
    }

    func testAPackagesTapLogsACountEntryAtTheCheckInTime() async throws {
        let box = try sandbox()
        let m = try await box.packages(try box.store())

        try await m.toggle(key: K.counter)

        try assertLog(box, [K.count(K.counter, 0, 1)])
        XCTAssertEqual((try box.log().first?["at"] as? NSNumber)?.doubleValue, try box.savedReceivedAt()[K.counter])
    }

    func testATallyTapThatUnchecksLogsTheCheckInTimeBefore() async throws {
        let box = try sandbox(["received": [K.counter: 1], "checkedInAt": [K.counter: K.t0 - 5_000]])
        let m = try await box.tally(try box.store())
        try await m.setHideReceived(false)  // a received copy is hidden under Unreceived

        try await m.toggle(key: K.counter)

        try assertLog(box, [K.count(K.counter, 1, 0, checkedBefore: K.t0 - 5_000)])
    }

    /// The same card from Packages and then Tally is one entry: the first before, the last after and time.
    func testStepsOnOneCardMergeAcrossBothTabs() async throws {
        let box = try sandbox()
        let store = try box.store()
        let packages = try await box.packages(store)
        let tally = try await box.tally(store)

        await packages.step(key: K.brain, by: 1)
        let first = try box.log().first?["id"] as? String
        box.clock.t = K.t0 + 1_000
        await tally.step(key: K.brain, by: 1)

        try assertLog(box, [K.count(K.brain, 0, 2)])
        XCTAssertEqual(try box.log().first?["id"] as? String, first, "a merged entry keeps its id")
        XCTAssertEqual((try box.log().first?["at"] as? NSNumber)?.doubleValue, K.t0 + 1_000, "and takes the last time")
    }

    func testAnotherActionBetweenEndsTheMerge() async throws {
        let box = try sandbox()
        let m = try await box.packages(try box.store())

        await m.step(key: K.brain, by: 1)
        box.clock.t = K.t0 + 1_000
        try await m.toggle(key: K.counter)
        box.clock.t = K.t0 + 2_000
        await m.step(key: K.brain, by: 1)

        try assertLog(box, [K.count(K.brain, 0, 1), K.count(K.counter, 0, 1), K.count(K.brain, 1, 2, checkedBefore: K.t0)])
    }

    /// A Clear that changes no card writes nothing. Mark all is one bulk entry of the lines it changed.
    func testPackagesMarkAllAndClearEachLogOneBulkEntry() async throws {
        let box = try sandbox(["received": [K.counter: 1], "checkedInAt": [K.counter: K.t0 - 5_000]])
        let m = try await box.packages(try box.store())
        try await m.setHideReceived(false)  // the Mark all below would drop the card under Unreceived

        try await m.bulk(gk: OrphanedSandbox.d1, on: false)
        try await m.bulk(gk: K.a1, on: true)
        box.clock.t = K.t0 + 1_000
        try await m.bulk(gk: K.a1, on: false)

        try assertLog(box, [
            ["kind": "bulk", "gk": K.a1, "counts": [K.line(K.brain, 0, 2), K.line(K.bolt, 0, 1)]],
            ["kind": "bulk", "gk": K.a1, "counts": [
                K.line(K.brain, 2, 0, checkedBefore: K.t0), K.line(K.counter, 1, 0, checkedBefore: K.t0 - 5_000),
                K.line(K.bolt, 1, 0, checkedBefore: K.t0),
            ]],
        ])
    }

    /// As the web's bulkSet: gk is the package of the first copy, the newest, whatever other packages the product spans.
    func testTallyMarkAllLogsOneBulkEntryUnderTheFirstLinesPackage() async throws {
        let box = try sandbox()
        let m = try await box.tally(try box.store())

        try await m.bulk(name: "Lightning Bolt", on: true)

        try assertLog(box, [["kind": "bulk", "gk": "B1::Beta Games", "counts": [
            K.line("B1|0|pLightningBolt", 0, 1), K.line(K.bolt, 0, 1), K.line(OrphanedSandbox.c1Bolt, 0, 1),
        ]]])
    }

    /// Removing no stamp writes nothing. A set, a replace and a removal each log before and after.
    func testStampSetReplaceAndRemoveEachLogBeforeAndAfter() async throws {
        let box = try sandbox()
        let m = try await box.packages(try box.store())
        let stamp = { try XCTUnwrap((try box.saved()["stamps"] as? [String: Any])?[K.d1] as? [String: Any]) }
        let entry = { (before: [String: Any]?, after: [String: Any]?, at: Double) -> [String: Any] in
            ["kind": "stamp", "gk": K.d1, "before": K.orNull(before), "after": K.orNull(after), "updatedAt": at]
        }

        try await m.removeStamp(K.d1)
        try await m.stamp(K.d1, kind: "refunded", note: "")
        let first = try stamp()
        box.clock.t = K.t0 + 1_000
        try await m.stamp(K.d1, kind: "other", note: "late")
        let second = try stamp()
        box.clock.t = K.t0 + 2_000
        try await m.removeStamp(K.d1)

        try assertLog(box, [entry(nil, first, K.t0), entry(first, second, K.t0 + 1_000), entry(second, nil, K.t0 + 2_000)])
    }

    func testAPastTransitStampLogs() async throws {
        let box = try sandbox()
        let m = PastTransitModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: try box.store())
        try await m.load()

        try await m.stamp(K.d1, kind: "refunded")

        let after = (try box.saved()["stamps"] as? [String: Any])?[K.d1]
        try assertLog(box, [["kind": "stamp", "gk": K.d1, "before": NSNull(), "after": K.orNull(after), "updatedAt": K.t0]])
    }

    /// A discard logs the web's tombstone (tombstoneOf: note emptied), whatever the stored record keeps.
    func testEnvelopeRecordEditAndDiscardEachLog() async throws {
        let box = try sandbox()
        let m = OrphanedModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: try box.store())
        try await m.load()

        try await m.addName("Lightning Bolt", for: .new)
        m.setNote("Blue mailer", for: .new)
        try await m.save(.new)
        let made = try XCTUnwrap(try box.savedEnvelopes().first)
        let id = try XCTUnwrap(made["id"] as? String)
        box.clock.t = K.t0 + 1_000
        m.setNote("Red mailer", for: .edit(id))
        try await m.save(.edit(id))
        let edited = try box.savedEnvelope(id)
        box.clock.t = K.t0 + 2_000
        try await m.discard(envelope: id)
        let gone: [String: Any] = [
            "id": id, "createdAt": K.t0, "note": "", "updatedAt": K.t0 + 2_000, "deletedAt": K.t0 + 2_000,
            "entries": [Any](), "photos": [Any](),
        ]

        try assertLog(box, [
            ["kind": "envelope", "op": "record", "before": NSNull(), "after": made, "updatedAt": K.t0],
            ["kind": "envelope", "op": "edit", "before": made, "after": edited, "updatedAt": K.t0 + 1_000],
            ["kind": "envelope", "op": "discard", "before": edited, "after": gone, "updatedAt": K.t0 + 2_000],
        ])
    }

    /// An assign that leaves cards logs the shrunk envelope; one that takes them all logs the tombstone.
    func testAssignLogsThePlanAndTheEnvelopeBeforeAndAfter() async throws {
        let part = OrphanedSandbox.env("e1", [("Lightning Bolt", 1), ("Unknown Card", 1)], note: "n")
        let full = OrphanedSandbox.env("e2", [("Urza's Saga", 1)], note: "n2")
        let box = try sandbox(["envelopes": [part, full]])
        let (m, _) = try await box.open()

        try await m.assign(envelope: "e1", to: K.a1)
        let shrunk = try box.savedEnvelope("e1")
        box.clock.t = K.t0 + 1_000
        try await m.assign(envelope: "e2", to: K.d1)

        let gone: [String: Any] = [
            "id": "e2", "createdAt": K.t0 - OrphanedSandbox.day, "note": "", "updatedAt": K.t0 + 1_000,
            "deletedAt": K.t0 + 1_000, "entries": [Any](), "photos": [Any](),
        ]
        let plan = { (key: String) -> [[String: Any]] in [["itemKey": key, "take": 1, "checkedBefore": NSNull()]] }
        try assertLog(box, [
            ["kind": "assign", "plan": plan(K.bolt), "before": part, "after": shrunk, "updatedAt": K.t0],
            ["kind": "assign", "plan": plan(OrphanedSandbox.d1Saga), "before": full, "after": gone, "updatedAt": K.t0 + 1_000],
        ])
    }

    /// Card in Hand has no web counterpart: one count entry per line it checks in.
    func testACardInHandPostLogsOneCountEntryPerLine() async throws {
        let box = try sandbox()
        let m = HandModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: try box.store())
        try await m.type("Lightning Bolt")
        try await m.type("Path to Exile")
        XCTAssertEqual(m.offer?.plan.count, 2, "control: the post holds two lines")

        try await m.post()

        try assertLog(box, [K.count(OrphanedSandbox.c1Bolt, 0, 1), K.count(OrphanedSandbox.c1Path, 0, 1)], byKey: true)
    }

    /// The Undo notice of an assign or a Mark all leaves an undo entry that names its row.
    private func assertUndoNames(_ box: OrphanedSandbox, kind: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let log = try box.log()
        XCTAssertEqual(log.compactMap { $0["kind"] as? String }, [kind, "undo"], file: file, line: line)
        XCTAssertEqual(log.last?["of"] as? String, log.first?["id"] as? String, "the undo names the row", file: file, line: line)
    }

    func testTheAssignNoticeUndoLeavesAnUndoEntry() async throws {
        let box = try sandbox(["envelopes": [OrphanedSandbox.env("e2", [("Urza's Saga", 1)])]])
        let (m, _) = try await box.open()
        try await m.assign(envelope: "e2", to: K.d1)
        box.clock.t = K.t0 + 1_000

        try await m.undoAssign()

        try assertUndoNames(box, kind: "assign")
    }

    func testThePackagesMarkAllNoticeUndoLeavesAnUndoEntry() async throws {
        let box = try sandbox()
        let m = try await box.packages(try box.store())
        try await m.bulk(gk: K.a1, on: true)
        box.clock.t = K.t0 + 1_000

        try await m.undoBulk()

        try assertUndoNames(box, kind: "bulk")
    }

    func testTheTallyMarkAllNoticeUndoLeavesAnUndoEntry() async throws {
        let box = try sandbox()
        let m = try await box.tally(try box.store())
        try await m.bulk(name: "Lightning Bolt", on: true)
        box.clock.t = K.t0 + 1_000

        try await m.undoBulk()

        try assertUndoNames(box, kind: "bulk")
    }

    // MARK: the golden entries, which the web reads too (test/recent-rules.test.mjs R11)

    func testNativeWritesEqualTheGoldenEntries() async throws {
        let box = try sandbox()
        let store = try box.store()
        let m = try await box.packages(store)
        let orphaned = OrphanedModel(engine: try RulesEngine(bundleURL: RulesGoldenTests.bundleURL), store: store)
        try await orphaned.load()

        try await m.toggle(key: K.counter)
        box.clock.t = K.t0 + 1_000
        try await m.bulk(gk: K.a1, on: true)
        box.clock.t = K.t0 + 2_000
        try await m.stamp(K.d1, kind: "refunded", note: "")
        box.clock.t = K.t0 + 3_000
        try await orphaned.addName("Lightning Bolt", for: .new)
        orphaned.setNote("Blue mailer", for: .new)
        try await orphaned.save(.new)

        let golden = try K.golden()
        let realId = try XCTUnwrap(try box.savedEnvelopes().first?["id"] as? String)
        // The envelope id is random and the stamp's date is the device's local day, so both take the fixture's value.
        func fixed(_ v: Any) -> Any {
            if let list = v as? [Any] { return list.map(fixed) }
            if var d = v as? [String: Any] {
                if d["kind"] as? String == "refunded", d["at"] is String { d["at"] = "2026-08-12" }
                return d.mapValues(fixed)
            }
            return (v as? String) == realId ? "env-1" : v
        }
        let entries = try box.log().map { e in (fixed(e) as? [String: Any] ?? [:]).filter { $0.key != "id" } }
        XCTAssertEqual(jsonText(entries), jsonText(golden.entries))
        let saved = try box.saved()
        for field in ["received", "receivedAt", "checkedInAt", "stamps", "envelopes"] {
            XCTAssertEqual(jsonText(fixed(saved[field] ?? NSNull())), jsonText(golden.ledger[field]), "control: \(field)")
        }
    }
}
