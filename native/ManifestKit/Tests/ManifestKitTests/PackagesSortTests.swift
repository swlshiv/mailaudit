// Packages Sorted by cases: the five keys, the order frozen while a card is checked in, and the key saved in the ledger
// file as sortBy, the key the web's snapshot writes (src/app.jsx sortBy; package-sort-swaps-with-view,
// no-layout-shift-under-pointer). The expected orders are in FilterFixtures, worked from sortPackages.
//
// Red-first. The sort API is a stub on this branch (the builder's ManifestKit names): setSort does nothing and sort stays
// newest. Each case fails on an XCTAssert for the named cause, and none fails on a compile error. The newest key is not
// here: the default sort is already pinned by PackagesModelTests testRowsEqualGoldenInNewestOrder (remold before add).
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class PackagesSortTests: XCTestCase {
    /// Sorted by set to `key` orders the rows as `want`. The scope (the sort read back) is asserted before the rows.
    private func assertOrder(_ key: PackageSort, _ want: [String], file: StaticString = #filePath, line: UInt = #line) async throws {
        let store = try FilterFixtures.store(in: self, label: "sort-\(key.rawValue)")
        let model = try await FilterFixtures.loadedPackages(store)
        try await model.setSort(key)
        XCTAssertEqual(model.sort, key, "Sorted by did not become \(key.rawValue)", file: file, line: line)
        XCTAssertEqual(model.rows.map(\.gk), want, "the rows are not in the \(key.rawValue) order", file: file, line: line)
    }

    func testSortOldestOrdersRows() async throws {
        try await assertOrder(.oldest, [FilterFixtures.k4, FilterFixtures.k2, FilterFixtures.k1, FilterFixtures.k3])
    }

    func testSortValueOrdersRows() async throws {
        try await assertOrder(.value, [FilterFixtures.k4, FilterFixtures.k2, FilterFixtures.k1, FilterFixtures.k3])
    }

    func testSortRateOrdersRows() async throws {
        try await assertOrder(.rate, [FilterFixtures.k4, FilterFixtures.k1, FilterFixtures.k2, FilterFixtures.k3])
    }

    func testSortSellerOrdersRows() async throws {
        try await assertOrder(.seller, [FilterFixtures.k2, FilterFixtures.k4, FilterFixtures.k1, FilterFixtures.k3])
    }

    /// A check-in changes the counts and never the order. Choosing the sort again afterwards reads the counts as they are.
    func testOrderIsFrozenWhileCheckingIn() async throws {
        let store = try FilterFixtures.store(in: self, label: "sort-frozen")
        let model = try await FilterFixtures.loadedPackages(store)
        try await model.setSort(.value)
        let before = [FilterFixtures.k4, FilterFixtures.k2, FilterFixtures.k1, FilterFixtures.k3]
        XCTAssertEqual(model.rows.map(\.gk), before, "precondition: the value order is not what the rows show")

        try await model.checkIn(key: "K2|0|pTwoA", count: 1)
        XCTAssertEqual(model.rows.map(\.gk), before, "a check-in re-sorted the rows under the pointer")

        try await model.setSort(.value)  // control: a newly chosen sort uses the counts as they are now
        XCTAssertEqual(model.rows.map(\.gk), [FilterFixtures.k4, FilterFixtures.k1, FilterFixtures.k2, FilterFixtures.k3],
                       "a newly chosen sort did not use the current counts")
    }

    /// Choosing a sort writes sortBy into the ledger file, as the web's snapshot does.
    func testSortIsSavedInTheLedgerFileAsSortBy() async throws {
        let url = try FilterFixtures.ledgerURL(in: self, label: "sort-saved")
        let model = try await FilterFixtures.loadedPackages(try FilterFixtures.open(url))
        try await model.setSort(.seller)
        let saved = try FilterFixtures.savedObject(url)
        XCTAssertEqual(saved["sortBy"] as? String, "seller", "Sorted by did not reach the ledger file as sortBy")
    }

    /// A relaunch reads Sorted by back from the ledger file, so the choice persists.
    func testSortReadsBackOnLoad() async throws {
        let url = try FilterFixtures.ledgerURL(in: self, label: "sort-readback")
        let first = try await FilterFixtures.loadedPackages(try FilterFixtures.open(url))
        try await first.setSort(.seller)
        let relaunched = PackagesModel(engine: try ShowingFixtures.engine(), store: try FilterFixtures.open(url), options: ViewOptions())
        try await relaunched.load()
        XCTAssertEqual(relaunched.sort, .seller, "a relaunch did not read Sorted by back from the ledger file")
    }
}
