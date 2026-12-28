// Packages' Find query (lane duo-find: the query port from PR 387, the native Find pill, onto main). PackagesModel narrows its rows to the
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

    // MARK: the card as built: a search cuts a card to its matching lines (decision search-filters-inside-package)

    /// A search keeps the lines that match. Lightning Bolt is on A1, B1 and C1, one line each in the search's eyes, so each of
    /// those cards is cut to that line. Urza's Saga is on D1 alone, so D1 is dropped. A1 hides its other two lines and counts them.
    func testSearchCutsACardToItsMatchingLines() async throws {
        let (model, _, _) = try makeModel("packages-query-lines")
        try await model.load()
        try await model.setQuery("Lightning")
        XCTAssertEqual(Set(model.rows.map(\.gk)), ["A1::Alpha Cards", "B1::Beta Games", "C1::Gamma Cards"],
                       "a search for Lightning Bolt keeps the three packages that hold it")
        for card in model.rows {
            XCTAssertEqual(card.items.map(\.name), ["Lightning Bolt"], "\(card.gk) shows a line other than its Lightning Bolt")
        }
        XCTAssertEqual(model.rows.first { $0.gk == "A1::Alpha Cards" }?.hiddenByFilters, 2,
                       "A1 holds three lines and shows one, so two lines are counted as hidden")
    }

    /// A cut card's pill and bar cover the lines it shows. A1 has Lightning Bolt checked in, so the whole card reads three left
    /// and a quarter done. Find for Lightning shows that line alone, and it is in: the card reads done, with no pill owed and no
    /// partial bar.
    func testCardFiguresCoverTheShownLinesOnly() async throws {
        let (model, _, _) = try makeModel("packages-query-figures")
        try await model.load()
        try await model.setHideReceived(false)  // Showing off: the whole card is listed before Find cuts it
        try await model.checkIn(key: "A1|0|pLightningBolt", count: 1)
        let whole = model.figures("A1::Alpha Cards")
        XCTAssertEqual(whole.bar, 0.25, "the setup is real: one of the card's four copies is in, so the whole card is a quarter done")
        XCTAssertEqual(whole.pill?.hasPrefix("3 left"), true, "the setup is real: the whole card reads three left")

        try await model.setQuery("Lightning")
        let cut = model.figures("A1::Alpha Cards")
        XCTAssertNil(cut.pill, "the cut card shows one line, and that line is in, so it owes no pill")
        XCTAssertNil(cut.bar, "the cut card shows one line, and that line is in, so it draws no partial bar")
    }

    /// Clear check-ins takes back only the lines the card shows. Counterspell is checked in on A1 and Find for Lightning hides it,
    /// so Clear on that card takes back Lightning Bolt and leaves Counterspell checked.
    func testClearNeverClearsALineFindHides() async throws {
        let (model, _, store) = try makeModel("packages-query-clear")
        try await model.load()
        try await model.setHideReceived(false)  // Showing off: Clear's card keeps its checked-in lines listed
        try await model.checkIn(key: "A1|0|pLightningBolt", count: 1)
        try await model.checkIn(key: "A1|1|pCounterspell", count: 1)
        try await model.setQuery("Lightning")
        XCTAssertEqual(store.received()["A1|1|pCounterspell"], 1, "the setup is real: Counterspell is checked in before the Clear")

        try await model.bulk(gk: "A1::Alpha Cards", on: false)
        // A count of 0 removes the key (LedgerStore.setReceived), so an unchecked line reads as nil, the same as 0.
        XCTAssertEqual(store.received()["A1|0|pLightningBolt"] ?? 0, 0, "Clear did not take back the line the card shows")
        XCTAssertEqual(store.received()["A1|1|pCounterspell"], 1, "Clear took back a line Find hides")
    }

    /// Show all restores the whole order of the card it is pressed on, and only that card: B1 stays cut. A new query ends the reveal.
    func testShowAllRestoresTheCardAndANewQueryEndsIt() async throws {
        let (model, _, _) = try makeModel("packages-query-reveal")
        try await model.load()
        try await model.setQuery("Lightning")
        XCTAssertEqual(model.rows.first { $0.gk == "A1::Alpha Cards" }?.items.count, 1,
                       "the setup is real: A1 is cut to its Lightning Bolt before show all")

        await model.toggleReveal("A1::Alpha Cards")
        XCTAssertEqual(model.rows.first { $0.gk == "A1::Alpha Cards" }?.items.count, 3, "show all did not restore A1's three lines")
        XCTAssertEqual(model.rows.first { $0.gk == "B1::Beta Games" }?.items.count, 1, "show all on A1 restored B1 as well")

        try await model.setQuery("Counterspell")
        XCTAssertEqual(model.rows.first { $0.gk == "A1::Alpha Cards" }?.items.map(\.name), ["Counterspell"],
                       "a new query did not end the reveal: A1 still shows its whole order")
    }
}
