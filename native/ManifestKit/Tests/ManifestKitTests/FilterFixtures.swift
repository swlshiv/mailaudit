// Fixtures for the Packages Sorted by, Orders from and Canceled cases (PackagesSortTests, OrdersFromTests, CanceledCountTests).
// One home for their ledger: the lines are built on ShowingFixtures.line and the store on ShowingFixtures.store, so the
// clock is the fixed ShowingFixtures.now (2026-08-12, UTC).
//
// The four live packages are chosen so the five Packages sort keys order them all differently. The shared golden
// sort-packages.json cannot tell value from rate: its value and rate orders are the same. So the expected orders below are
// worked from the rules in src/view-rules.mjs (sortPackages), not read from a model:
//   newest   date, then seller                      K3, K1, K2, K4
//   oldest   date, then seller                      K4, K2, K1, K3
//   value    missing value, most first              K4 4.0, K2 3.0, K1 2.0, K3 0.5
//   rate     average price per copy, most first     K4 4.0, K1 2.0, K2 1.5, K3 0.5
//   seller   A to Z, then date                      K2 Seller C, K4 Seller H, K1 Seller M, K3 Seller Z
// Orders from, with the clock above: 30 days starts 2026-07-13, so K2 (07-01) and K4 (06-01) fall outside it; 60 days
// starts 2026-06-13, so K2 is in and K4 is out.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
enum FilterFixtures {
    static let k1 = "K1::Seller M", k2 = "K2::Seller C", k3 = "K3::Seller Z", k4 = "K4::Seller H"
    static let c1 = "C1::Seller Q", c2 = "C2::Seller R"

    /// One ledger line with its own date, price and tracking. The rest is ShowingFixtures' line.
    static func priced(_ key: String, order: String, seller: String, name: String, date: String, price: Double,
                       tracking: String = "shipped") -> [String: Any] {
        var line = ShowingFixtures.line(key, order: order, seller: seller, name: name)
        line["date"] = date
        line["price"] = price
        line["tracking"] = tracking
        return line
    }

    /// The four live packages. K2 holds two lines, so one can be checked in while the package stays listed.
    static var lines: [[String: Any]] { [
        priced("K1|0|pOne", order: "K1", seller: "Seller M", name: "Card One", date: "2026-08-05", price: 2.0),
        priced("K2|0|pTwoA", order: "K2", seller: "Seller C", name: "Two Alpha", date: "2026-07-01", price: 1.5),
        priced("K2|1|pTwoB", order: "K2", seller: "Seller C", name: "Two Beta", date: "2026-07-01", price: 1.5),
        priced("K3|0|pThree", order: "K3", seller: "Seller Z", name: "Card Three", date: "2026-08-10", price: 0.5),
        priced("K4|0|pFour", order: "K4", seller: "Seller H", name: "Card Four", date: "2026-06-01", price: 4.0),
    ] }

    /// Two canceled orders: C1 holds two canceled lines, C2 one. C1 is the newer order.
    static var canceledLines: [[String: Any]] { [
        priced("C1|0|pAlpha", order: "C1", seller: "Seller Q", name: "Canceled Alpha", date: "2026-08-01", price: 1.0,
               tracking: "Canceled"),
        priced("C1|1|pBeta", order: "C1", seller: "Seller Q", name: "Canceled Beta", date: "2026-08-01", price: 1.0,
               tracking: "Canceled"),
        priced("C2|0|pGamma", order: "C2", seller: "Seller R", name: "Canceled Gamma", date: "2026-07-15", price: 1.0,
               tracking: "Canceled"),
    ] }

    /// The Orders from filter for one preset, the other fields at their defaults.
    static func preset(_ p: RangePreset) -> DateFilter {
        var filter = DateFilter()
        filter.preset = p
        return filter
    }

    /// The store over the four packages, plus `extra` lines, read as the app reads it.
    static func store(in test: XCTestCase, label: String, extra: [[String: Any]] = []) throws -> LedgerStore {
        try ShowingFixtures.store(in: test, label: label, lines: lines + extra)
    }

    /// A ledger file over the same lines, not yet loaded. The cases that read the saved file use it.
    static func ledgerURL(in test: XCTestCase, label: String) throws -> URL {
        try ShowingFixtures.ledgerURL(in: test, label: label, lines: lines)
    }

    /// A store over a ledger file, loaded.
    static func open(_ url: URL) throws -> LedgerStore {
        let store = LedgerStore(fileURL: url, now: { ShowingFixtures.now })
        try store.load()
        return store
    }

    /// The Packages model over a store, loaded as the app loads it. The options are the shared ones the case passes.
    static func loadedPackages(_ store: LedgerStore, options: ViewOptions = ViewOptions()) async throws -> PackagesModel {
        let model = PackagesModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        try await model.load()
        return model
    }

    /// The ledger file as its JSON object, the shape the web's snapshot is saved in.
    static func savedObject(_ url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return object
    }
}
