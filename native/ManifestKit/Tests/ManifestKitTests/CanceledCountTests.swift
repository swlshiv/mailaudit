// Canceled cases: the canceled lines and their orders are filled on load, for the Canceled card and page
// (canceled-orders-leave-the-list; the bundle's canceledPackagesOf, newest order first). The lines are in FilterFixtures.
//
// Red-first. The canceled fields are a stub on this branch: load() fills nothing, so canceledCount reads 0. The empty-ledger
// case is the control: with no canceled line the count is 0 and the list is empty, which the stub already gives.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class CanceledCountTests: XCTestCase {
    /// Two canceled orders with three canceled lines are counted on load, newest order first, and they leave the list.
    func testCanceledLinesAndOrdersFillOnLoad() async throws {
        let store = try FilterFixtures.store(in: self, label: "canceled-load", extra: FilterFixtures.canceledLines)
        let options = ViewOptions()
        let model = try await FilterFixtures.loadedPackages(store, options: options)
        XCTAssertEqual(options.canceledCount, 3, "load did not count the three canceled lines")
        XCTAssertEqual(options.canceled.map(\.gk), [FilterFixtures.c1, FilterFixtures.c2],
                       "load did not list the canceled orders newest first")
        XCTAssertFalse(model.rows.contains { $0.gk == FilterFixtures.c1 }, "a canceled order reached the Packages list")
    }

    /// The control: a ledger with no canceled line counts 0, and the Canceled card reads 0 with no list behind it.
    func testCanceledIsEmptyWithNoCanceledLine() async throws {
        let store = try FilterFixtures.store(in: self, label: "canceled-none")
        let options = ViewOptions()
        _ = try await FilterFixtures.loadedPackages(store, options: options)
        XCTAssertEqual(options.canceledCount, 0, "a ledger with no canceled line counted some")
        XCTAssertEqual(options.canceled.count, 0, "a ledger with no canceled line listed an order")
    }
}
