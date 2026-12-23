// The log survives load, save, adopt, Reset and restore (recent-checks-can-be-undone, "Rows guard themselves").

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class RecentLogPersistTests: XCTestCase {
    private typealias K = RecentKit

    private func entry(_ id: String, _ at: Double, key: String = OrphanedSandbox.d1Saga) -> [String: Any] {
        K.seeded(id, at, K.count(key, 0, 1))
    }

    private func ledger(_ recent: [[String: Any]]) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "mailday": 1, "items": try OrphanedSandbox.fixtureItems(), "recent": recent,
        ] as [String: Any])
    }

    private func ids(_ box: OrphanedSandbox) throws -> [String] { try box.log().compactMap { $0["id"] as? String } }

    private func versions(_ box: OrphanedSandbox) -> VersionStore {
        VersionStore(directory: VersionStore.folder(besideLedger: box.fileURL), now: { [clock = box.clock] in clock.t })
    }

    /// A ledger with no `recent` loads clean and gains none until an act. A relaunch keeps the log and starts a new row.
    func testALedgerWithoutTheLogLoadsCleanAndARelaunchKeepsIt() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let store = try box.store()
        XCTAssertEqual(store.droppedCount, 0)
        try store.save()
        XCTAssertNil(try box.saved()["recent"], "an empty log is not written, as on the web")
        let m = try await box.packages(store)
        await m.step(key: K.brain, by: 1)

        box.clock.t = K.t0 + 1_000
        let again = try await box.packages(try box.store())
        await again.step(key: K.brain, by: 1)

        try assertLog(box, [K.count(K.brain, 0, 1), K.count(K.brain, 1, 2, checkedBefore: K.t0)])
    }

    /// The bundle's cap: an entry older than 14 days goes.
    func testAnEntryOlderThanFourteenDaysIsDropped() async throws {
        let box = try makeOrphanedSandbox()
        try box.write(extra: ["recent": [entry("old", K.t0 - 15 * OrphanedSandbox.day), entry("kept", K.t0 - 13 * OrphanedSandbox.day)]])
        let m = try await box.packages(try box.store())

        try await m.toggle(key: K.counter)

        XCTAssertEqual(try ids(box).filter { $0 == "old" || $0 == "kept" }, ["kept"])
        XCTAssertEqual(try box.log().count, 2)
    }

    func testResetKeepsTheLog() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let store = try box.store()
        let m = try await box.packages(store)
        try await m.toggle(key: K.counter)

        try store.reset()

        try assertLog(box, [K.count(K.counter, 0, 1)])
    }

    /// As the web's applyBackup: the current log and the restored one merge, and the next count starts a row.
    func testRestoreMergesBothLogsAndEndsTheMerge() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let v = versions(box)
        let id = try v.put(try ledger([entry("theirs", K.t0 - 1_000)]), label: "v").id
        let store = try box.store(versions: v)
        let m = try await box.packages(store)
        await m.step(key: K.brain, by: 1)
        let mine = try ids(box)

        box.clock.t = K.t0 + 1_000
        try store.restore(id)

        XCTAssertEqual(mine.count, 1, "the step before the restore logged")
        XCTAssertEqual(try ids(box), ["theirs"] + mine)
        let fresh = try await box.packages(store)
        await fresh.step(key: K.brain, by: 1)
        XCTAssertEqual(try box.log().count, 3, "a count after a restore is its own row")
    }

    /// A server reply that lacks this device's rows does not drop them, and ends the merge chain.
    func testAdoptMergesBothLogs() async throws {
        let box = try makeOrphanedSandbox()
        try box.write()
        let store = try box.store()
        let m = try await box.packages(store)
        await m.step(key: K.brain, by: 1)
        let mine = try ids(box)

        box.clock.t = K.t0 + 1_000
        try store.adopt(try ledger([entry("theirs", K.t0 - 1_000)]))

        XCTAssertEqual(mine.count, 1, "the step before the reply logged")
        XCTAssertEqual(try ids(box), ["theirs"] + mine)
        let fresh = try await box.packages(store)
        await fresh.step(key: K.brain, by: 1)
        XCTAssertEqual(try box.log().count, 3, "a count after an adopted reply is its own row")
    }
}
