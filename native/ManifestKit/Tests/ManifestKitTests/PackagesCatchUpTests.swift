// Packages counts from the store, and catchUp (decision three-views-share-one-switch).
//
// Tally and Packages read one check-in state. PackagesModel keeps its own copy of `received`, and a Tally check-in
// does not reload it. Until a reload, step and toggle count from the stale copy and write over the Tally check-in.
//
// The contract the cases name (the builder adds it):
//   step(key:by:) and toggle(key:) count from the store's received(), not the model's copy.
//   catchUp() async throws re-reads the ledger when store.received() differs from the counts the last load() read,
//   a snapshot only load() sets. checkIn moves `received` without a read, so a failed read must not hide the drift.
//   It sets received, done, readouts, labels and pills to what a fresh load reads from the same store.
//
// Red on a6c69d49 (the native parity audit merge), with the no-op stub `public func catchUp() async throws {}` after `tap(key:)` (the stub
// exception in the brief): each red case fails on an #expect, never on a compile error or a crash. The controls
// pass on a6c69d49: they load Packages after Tally's write, so the stale copy is fresh there.
// The failed-read case is red on d85f6dcd (the commit that closed the stale-Packages debt): its catchUp finds no drift and leaves the Brainstorm row stale.
//
// Counts are chosen so the stale and the fresh answer differ. toggleCount (rules.js, Ce) is 0 when a line is
// done and its qty when it is not. Lightning Bolt A1|0 has qty 1. Brainstorm A1|2 has qty 2.
//
// Fake fixtures only. No Keychain item is read.

import Foundation
import Testing
@testable import ManifestKit

/// One ledger copy per test, in this run's folder (test-temp-standard). The copy is removed when the test ends.
/// The XCTest fixture helpers are instance methods of XCTest classes, so this suite keeps its own, on the shared fixture.
@MainActor
final class CatchUpLedger {
    nonisolated let dir: URL
    let url: URL
    let store: LedgerStore

    init(seed: [String: Int] = [:]) throws {
        dir = try PhotoTestKit.tempDir("catchup")
        url = dir.appending(path: "ledger.json")
        try FileManager.default.copyItem(
            at: RulesGoldenTests.root.appending(path: "shared/fixtures/ledger.json"), to: url)
        store = LedgerStore(fileURL: url, now: { PhotoTestKit.t0 })
        try store.load()
        for (key, count) in seed { try store.commitReceived(key, count: count) }
    }

    deinit { try? FileManager.default.removeItem(at: dir) }
}

@MainActor
enum CatchUpFixture {
    static let bolt = "A1|0|pLightningBolt"
    static let brainstorm = "A1|2|pBrainstorm"
    /// Every copy of Lightning Bolt, the product Tally pools across sellers.
    static let boltCopies = ["A1|0|pLightningBolt", "B1|0|pLightningBolt", "C1|0|pLightningBolt"]
    /// Alone in D1, so a check-in on it touches no other package.
    static let urza = "D1|0|pUrzasSaga"

    /// Both models on one store, each loaded as the app loads them at boot. Packages loads first, so it holds the
    /// counts from before any Tally write that a case makes next. `rules` swaps the engine; the default is the real bundle.
    static func models(_ store: LedgerStore, rules: RulesEngine? = nil) async throws -> (packages: PackagesModel, tally: TallyModel) {
        let engine = try rules ?? PhotoTestKit.engine()
        let packages = PackagesModel(engine: engine, store: store)
        let tally = TallyModel(engine: engine, store: store)
        try await packages.load()
        try await tally.load()
        return (packages, tally)
    }

    /// A Packages model loaded now, so it reads whatever the store holds at this moment.
    static func freshPackages(_ store: LedgerStore) async throws -> PackagesModel {
        let packages = PackagesModel(engine: try PhotoTestKit.engine(), store: store)
        try await packages.load()
        return packages
    }

    /// The real bundle with one armed read fault. `dropCanceled` is the first engine call load() makes, so an armed
    /// fault fails load() before it sets any state. It fires once; the next read works again. The file goes in `dir`.
    static func readFaultEngine(in dir: URL) throws -> RulesEngine {
        let real = try String(contentsOf: RulesGoldenTests.bundleURL, encoding: .utf8)
        let override = """
        ;var readFaultArmed = false;
        Rules = Object.assign({}, Rules, {
          dropCanceled: (function (real) {
            return function () {
              if (readFaultArmed) { readFaultArmed = false; throw new Error("read fault"); }
              return real.apply(null, arguments);
            };
          })(Rules.dropCanceled),
          armReadFault: function () { readFaultArmed = true; return true; }
        });

        """
        let url = dir.appending(path: "read-fault-bundle.js")
        try (real + override).write(to: url, atomically: true, encoding: .utf8)
        return try RulesEngine(bundleURL: url)
    }

    /// The next read load() makes fails once.
    static func armReadFault(_ rules: RulesEngine) async throws {
        _ = try await rules.call("armReadFault", "[]")
    }

    /// The counts saved in the ledger file, read back from disk as the toggle tests do.
    static func savedCounts(_ url: URL) throws -> [String: Int] {
        let obj = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let received = obj["received"] as? [String: Any] ?? [:]
        return received.compactMapValues { $0 as? Int }
    }

    /// Compares the model's maps with a fresh load of the same store. Each map has its own #expect, so a failure names its map.
    static func expectMatchesFreshLoad(_ model: PackagesModel, _ store: LedgerStore) async throws {
        let fresh = try await freshPackages(store)
        #expect(model.received == store.received(), "received does not match the store after catchUp")
        #expect(model.done == fresh.done, "done does not match a fresh load after catchUp")
        #expect(model.readouts == fresh.readouts, "readouts do not match a fresh load after catchUp")
        #expect(model.pills == fresh.pills, "pills do not match a fresh load after catchUp")
        #expect(model.labels == fresh.labels, "labels do not match a fresh load after catchUp")
    }
}

@Suite("Packages counts from the store, and catchUp")
@MainActor
struct PackagesCatchUpTests {

    // MARK: step counts from the Tally check-in (red)

    @Test func stepUpBuildsOnTheCountTallyWrote() async throws {
        let ledger = try CatchUpLedger()
        let (packages, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.brainstorm, count: 1)
        try #require(try CatchUpFixture.savedCounts(ledger.url)[CatchUpFixture.brainstorm] == 1,
                     "setup: Tally's check-in did not reach the ledger file")

        await packages.step(key: CatchUpFixture.brainstorm, by: 1)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect(saved[CatchUpFixture.brainstorm] == 2,
                "step +1 wrote a count that ignores Tally's check-in: it counted from Packages' stale copy")
    }

    @Test func stepDownBuildsOnTheCountTallyWrote() async throws {
        let ledger = try CatchUpLedger()
        let (packages, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.brainstorm, count: 2)
        try #require(try CatchUpFixture.savedCounts(ledger.url)[CatchUpFixture.brainstorm] == 2,
                     "setup: Tally's check-in did not reach the ledger file")

        await packages.step(key: CatchUpFixture.brainstorm, by: -1)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect(saved[CatchUpFixture.brainstorm] == 1,
                "step -1 wrote a count that ignores Tally's check-in: it counted from Packages' stale copy")
    }

    // MARK: toggle counts from the Tally check-in (red, both directions)

    /// Tally filled the line: the fresh count is full, so a tap un-checks it. The stale copy reads empty and checks it in.
    @Test func toggleUnchecksALineTallyFilled() async throws {
        let ledger = try CatchUpLedger()
        let (packages, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.bolt, count: 1)
        try #require(try CatchUpFixture.savedCounts(ledger.url)[CatchUpFixture.bolt] == 1,
                     "setup: Tally's check-in did not reach the ledger file")

        try await packages.toggle(key: CatchUpFixture.bolt)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect((saved[CatchUpFixture.bolt] ?? 0) == 0,
                "toggle checked in a line Tally had filled: it counted from Packages' stale copy")
    }

    /// Tally cleared the line: the fresh count is empty, so a tap checks it in. The stale copy reads full and un-checks it.
    @Test func toggleChecksALineTallyCleared() async throws {
        let ledger = try CatchUpLedger(seed: [CatchUpFixture.bolt: 1])
        let (packages, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.bolt, count: 0)
        try #require(try CatchUpFixture.savedCounts(ledger.url)[CatchUpFixture.bolt] == nil,
                     "setup: Tally's clear did not reach the ledger file")

        try await packages.toggle(key: CatchUpFixture.bolt)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect(saved[CatchUpFixture.bolt] == 1,
                "toggle un-checked a line Tally had cleared: it counted from Packages' stale copy")
    }

    // MARK: controls (green on a6c69d49): Packages loads after Tally's write, so its copy is fresh

    @Test func controlFreshLoadStepBuildsOnTheTallyCount() async throws {
        let ledger = try CatchUpLedger()
        let (_, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.brainstorm, count: 1)
        let packages = try await CatchUpFixture.freshPackages(ledger.store)

        await packages.step(key: CatchUpFixture.brainstorm, by: 1)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect(saved[CatchUpFixture.brainstorm] == 2, "a fresh Packages step did not build on Tally's count")
    }

    @Test func controlFreshLoadToggleFollowsTheTallyCount() async throws {
        let ledger = try CatchUpLedger()
        let (_, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.checkIn(key: CatchUpFixture.bolt, count: 1)
        let packages = try await CatchUpFixture.freshPackages(ledger.store)

        try await packages.toggle(key: CatchUpFixture.bolt)

        let saved = try CatchUpFixture.savedCounts(ledger.url)
        #expect((saved[CatchUpFixture.bolt] ?? 0) == 0, "a fresh Packages toggle did not follow Tally's full line")
    }

    // MARK: catchUp after each Tally write (red, one case per write)

    @Test func catchUpAfterTallyCheckIn() async throws {
        let ledger = try CatchUpLedger()
        let store = ledger.store
        let (packages, tally) = try await CatchUpFixture.models(store)
        try await tally.checkIn(key: CatchUpFixture.brainstorm, count: 1)
        try #require(store.received()[CatchUpFixture.brainstorm] == 1, "setup: Tally's check-in is not in the store")
        try #require(packages.received != store.received(), "scope: Packages should be stale before catchUp")

        try await packages.catchUp()

        try await CatchUpFixture.expectMatchesFreshLoad(packages, store)
        #expect(packages.readouts[CatchUpFixture.brainstorm] == "1/2",
                "the Brainstorm readout did not catch up to Tally's check-in")
    }

    @Test func catchUpAfterTallyBulk() async throws {
        let ledger = try CatchUpLedger()
        let store = ledger.store
        let (packages, tally) = try await CatchUpFixture.models(store)
        try await tally.bulk(name: "Lightning Bolt", on: true)
        try #require(CatchUpFixture.boltCopies.allSatisfy { store.received()[$0] == 1 },
                     "setup: Tally's Mark all is not in the store")
        try #require(packages.received != store.received(), "scope: Packages should be stale before catchUp")

        try await packages.catchUp()

        try await CatchUpFixture.expectMatchesFreshLoad(packages, store)
        for key in CatchUpFixture.boltCopies {
            #expect(packages.done[key] == true, "catchUp did not show \(key) as done after Tally's Mark all")
        }
    }

    @Test func catchUpAfterTallyUndoBulk() async throws {
        let ledger = try CatchUpLedger()
        let store = ledger.store
        let (packages, tally) = try await CatchUpFixture.models(store)
        try await tally.bulk(name: "Lightning Bolt", on: true)
        // Packages loads after the Mark all, so it holds the bulk. The Undo then leaves it stale.
        try await packages.load()
        try #require(packages.done[CatchUpFixture.bolt] == true, "scope: Packages should show the Mark all before the Undo")
        try await tally.undoBulk()
        try #require(CatchUpFixture.boltCopies.allSatisfy { store.received()[$0] == nil },
                     "setup: Tally's Undo did not clear the copies in the store")
        try #require(packages.received != store.received(), "scope: Packages should be stale before catchUp")

        try await packages.catchUp()

        try await CatchUpFixture.expectMatchesFreshLoad(packages, store)
        #expect(packages.done[CatchUpFixture.bolt] == false, "catchUp still shows Lightning Bolt done after Tally's Undo")
    }

    // MARK: catchUp after a failed read (red): a check-in must not hide the drift

    /// A failed read leaves `received` behind the store. The check-in on another line then copies the store into
    /// `received`, so the next catchUp sees no drift and never re-reads: the Brainstorm row keeps the count from
    /// before the write. Red on d85f6dcd.
    @Test func catchUpAfterAFailedReadStillRereadsEveryRow() async throws {
        let ledger = try CatchUpLedger()
        let store = ledger.store
        let rules = try CatchUpFixture.readFaultEngine(in: ledger.dir)
        let (packages, _) = try await CatchUpFixture.models(store, rules: rules)
        try store.commitReceived(CatchUpFixture.brainstorm, count: 1)  // Packages is off screen for this write
        try #require(packages.received != store.received(), "scope: Packages should be stale before catchUp")

        try await CatchUpFixture.armReadFault(rules)
        await #expect(throws: (any Error).self) { try await packages.catchUp() }
        try #require(packages.checkInError != nil, "setup: the failed read did not reach checkInError")

        try await packages.checkIn(key: CatchUpFixture.urza, count: 1)  // another line, in its own package
        try #require(packages.readouts[CatchUpFixture.brainstorm] == "0/2",
                     "setup: the Brainstorm row should still show the count from before the write")

        try await packages.catchUp()

        try await CatchUpFixture.expectMatchesFreshLoad(packages, store)
        #expect(packages.labels[CatchUpFixture.brainstorm] == "1 of 2",
                "the Brainstorm label did not catch up to the write after a failed read")
        #expect(packages.readouts[CatchUpFixture.brainstorm] == "1/2",
                "the Brainstorm readout did not catch up to the write after a failed read")
    }

    // MARK: control (green on a6c69d49): a load after Tally's write matches the store

    @Test func controlLoadAfterTallyBulkMatchesTheStore() async throws {
        let ledger = try CatchUpLedger()
        let (_, tally) = try await CatchUpFixture.models(ledger.store)
        try await tally.bulk(name: "Lightning Bolt", on: true)
        let packages = try await CatchUpFixture.freshPackages(ledger.store)

        try await CatchUpFixture.expectMatchesFreshLoad(packages, ledger.store)
    }

    /// Control (green on d85f6dcd): no read fails, so a check-in after a good catchUp keeps Packages equal to a fresh load.
    @Test func controlCheckInAfterAGoodCatchUpMatchesAFreshLoad() async throws {
        let ledger = try CatchUpLedger()
        let store = ledger.store
        let (packages, _) = try await CatchUpFixture.models(store)
        try store.commitReceived(CatchUpFixture.brainstorm, count: 1)
        try await packages.catchUp()
        try await packages.checkIn(key: CatchUpFixture.urza, count: 1)
        try await packages.catchUp()
        try await CatchUpFixture.expectMatchesFreshLoad(packages, store)
    }
}
