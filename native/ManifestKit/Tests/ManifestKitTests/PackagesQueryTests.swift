// Packages' Find query (lane duo-find: the query port from PR 387 onto main). PackagesModel narrows its rows to the
// packages whose card, set, seller, order id or stamp text holds the query. A query typed while a reload is in flight
// decides the rows that reload sets: the race case holds the reload inside its refresh with RulesCallGate.
//
// Fixture: a copy of the shared golden ledger. A1 Alpha Cards (3 lines), B1 Beta Games (3), C1 Gamma Cards (5),
// D1 Delta Cards (1 line, Urza's Saga). Fake fixtures only.
//
// Names the cases use, as PR 387 names them: `PackagesModel.query` and `setQuery(_:) async throws`. On main these do
// not exist yet, so this file does not compile until the builder adds them.

import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackagesQueryTests: XCTestCase {
    /// A model over a copy of the golden ledger, in this run's folder. `gated` names a rules function whose call the gate
    /// holds (packagePill: the call only a load's refresh makes). The gate starts open, so a load passes through it.
    func makeModel(_ label: String, gated fn: String? = nil) throws -> (model: PackagesModel, engine: RulesEngine, store: LedgerStore) {
        let dir = try PhotoTestKit.tempDir(label)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appending(path: "ledger.json")
        try FileManager.default.copyItem(at: RulesGoldenTests.root.appending(path: "shared/fixtures/ledger.json"), to: file)
        let store = LedgerStore(fileURL: file, now: { PhotoTestKit.t0 })
        try store.load()
        var bundle = RulesGoldenTests.bundleURL
        if let fn { bundle = try gatedRulesBundle(in: dir, wrapping: fn, when: "true") }
        let engine = try RulesEngine(bundleURL: bundle)
        if fn != nil {
            let pass = RulesCallGate()
            pass.open()
            try installGate(pass, on: engine)
        }
        return (PackagesModel(engine: engine, store: store), engine, store)
    }

    func testQueryKeepsThePackageWhoseCardMatches() async throws {
        let (model, _, _) = try makeModel("packages-query-card")
        try await model.load()
        try await model.setQuery("Urza")
        XCTAssertEqual(model.rows.map(\.gk), ["D1::Delta Cards"], "a query for Urza's Saga keeps the one package that holds it")
    }

    func testQueryMatchesTheSellerAndTheOrderId() async throws {
        let (model, _, _) = try makeModel("packages-query-seller")
        try await model.load()
        try await model.setQuery("Gamma")
        XCTAssertEqual(model.rows.map(\.gk), ["C1::Gamma Cards"], "a query for a seller's name keeps that seller's package")
        try await model.setQuery("B1")
        XCTAssertEqual(model.rows.map(\.gk), ["B1::Beta Games"], "a query for an order id keeps that order's package")
    }

    func testQueryMatchesTheStampText() async throws {
        let (model, _, _) = try makeModel("packages-query-stamp")
        try await model.load()
        try await model.stamp("A1::Alpha Cards", kind: "claim", note: "pizza wizards")
        try await model.setQuery("pizza")
        XCTAssertEqual(model.rows.map(\.gk), ["A1::Alpha Cards"], "a query for a stamp's note keeps the stamped package")
    }

    func testEmptyQueryRestoresEveryRow() async throws {
        let (model, _, _) = try makeModel("packages-query-empty")
        try await model.load()
        try await model.setQuery("Urza")
        XCTAssertEqual(model.rows.count, 1, "the setup is real: the query narrowed the list to one package")
        try await model.setQuery("")
        XCTAssertEqual(model.rows.count, 4, "an empty query did not restore the four packages")
    }

    func testNoMatchLeavesNoRows() async throws {
        let (model, _, _) = try makeModel("packages-query-none")
        try await model.load()
        try await model.setQuery("zzz-no-such-card")
        XCTAssertEqual(model.rows.map(\.gk), [], "a query that no package holds still left rows")
    }

    /// The Packages count line reads the ledger's packages, not the rows a query leaves, so a search moves no count.
    func testSearchChangesNoMastheadCount() async throws {
        let (model, engine, store) = try makeModel("packages-query-masthead")
        let masthead = MastheadModel(engine: engine, store: store)
        try await model.load()
        try await masthead.refresh()
        let before = masthead.countLine
        XCTAssertFalse(before.isEmpty, "the setup is real: the masthead has a Packages count line before the search")
        try await model.setQuery("Urza")
        XCTAssertEqual(model.rows.map(\.gk), ["D1::Delta Cards"], "the setup is real: the search narrowed the rows")
        try await masthead.refresh()
        XCTAssertEqual(masthead.countLine, before, "a search changed the masthead's Packages count")
    }

    /// A reload is held inside its refresh when the owner types "Urza". Only Delta Cards holds "Urza's Saga", so the query
    /// leaves one package. The reload then finishes: the rows must follow the query typed during it, not the one it began with.
    func testReloadInFlightKeepsTheQueryTypedDuringIt() async throws {
        let (model, engine, _) = try makeModel("packages-query-race", gated: "packagePill")
        try await model.load()
        XCTAssertEqual(model.rows.count, 4, "the setup is real: the list shows all four golden packages before the reload")

        let gate = RulesCallGate()
        addTeardownBlock { gate.open() }
        try installGate(gate, on: engine)
        let reload = Task { try await model.load() }
        try await eventually { gate.entered }
        XCTAssertTrue(gate.entered, "the setup is real: the reload is held inside its package refresh")

        let typed = Task { try await model.setQuery("Urza") }
        try await eventually { model.query == "Urza" }
        gate.open()
        try await reload.value
        try await typed.value

        XCTAssertEqual(model.rows.map(\.gk), ["D1::Delta Cards"],
                       "rows must follow the query typed during a reload: the reload set rows for the query it began with")
    }
}
