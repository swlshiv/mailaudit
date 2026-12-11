// Orders from cases: the date filter on the Packages view and on the Tally view, one filter shared through ViewOptions, the
// count the Filters button reads, and the filter saved in the ledger file with its preset as a number, as the web's snapshot
// writes it (date-filter-spans-ledger-views, ledger-tab-holds-options; src/app.jsx dateFilter and RANGES, where 30, 45, 60
// and 90 are numbers). The lines, the clock and the expected rows are in FilterFixtures.
//
// Red-first. The date filter API is a stub on this branch: setDateFilter does nothing, the count is 0, and nothing is
// saved. Each case fails on an XCTAssert, not on a compile error. The all-time case is the control.
import Foundation
import XCTest
@testable import ManifestKit

@MainActor
final class OrdersFromTests: XCTestCase {
    private let recentPackages = [FilterFixtures.k3, FilterFixtures.k1]
    private let recentNames: Set<String> = ["Card Three", "Card One"]

    /// The control: All time is no range, so every package shows, in the newest order.
    func testAllTimeKeepsEveryPackage() async throws {
        let store = try FilterFixtures.store(in: self, label: "orders-all")
        let model = try await FilterFixtures.loadedPackages(store)
        try await model.setDateFilter(FilterFixtures.preset(.all))
        XCTAssertEqual(model.rows.map(\.gk), [FilterFixtures.k3, FilterFixtures.k1, FilterFixtures.k2, FilterFixtures.k4],
                       "All time dropped a package")
    }

    /// 30 days keeps the packages with a line in the last 30 days, and drops the July and June lines.
    func testOrdersFromThirtyDaysKeepsOnlyRecentPackages() async throws {
        let store = try FilterFixtures.store(in: self, label: "orders-30-packages")
        let model = try await FilterFixtures.loadedPackages(store)
        try await model.setDateFilter(FilterFixtures.preset(.d30))
        XCTAssertEqual(model.rows.map(\.gk), recentPackages, "Orders from 30 days did not narrow the Packages view")
    }

    /// The same filter on the Tally view: the pooled names keep only the lines in range.
    func testOrdersFromThirtyDaysKeepsOnlyRecentTallyRows() async throws {
        let store = try FilterFixtures.store(in: self, label: "orders-30-tally")
        let model = TallyModel(engine: try ShowingFixtures.engine(), store: store, options: ViewOptions())
        try await model.load()
        try await model.setDateFilter(FilterFixtures.preset(.d30))
        XCTAssertEqual(Set(model.rows.map(\.name)), recentNames, "Orders from 30 days did not narrow the Tally view")
    }

    /// One filter, held in the shared options: choosing it on Packages narrows Tally too, once Tally reads the options again.
    func testOneOrdersFromFilterIsSharedByBothViews() async throws {
        let store = try FilterFixtures.store(in: self, label: "orders-shared")
        let options = ViewOptions()
        let packages = try await FilterFixtures.loadedPackages(store, options: options)
        let tally = TallyModel(engine: try ShowingFixtures.engine(), store: store, options: options)
        try await tally.load()
        try await packages.setDateFilter(FilterFixtures.preset(.d30))
        XCTAssertEqual(options.dateFilter.preset, .d30, "the shared options did not take Orders from 30 days")
        try await tally.viewOpened()
        XCTAssertEqual(Set(tally.rows.map(\.name)), recentNames, "Tally did not read the Orders from the shared options")
    }

    /// The Filters button counts Orders from when it is off All time. It does not count Stamped on Tally, and a sort never counts.
    func testActiveFilterCountCountsOrdersFromAndStampedOnPackagesOnly() async throws {
        let store = try FilterFixtures.store(in: self, label: "orders-count")
        let options = ViewOptions()
        let packages = try await FilterFixtures.loadedPackages(store, options: options)
        XCTAssertEqual(options.activeFilterCount(on: .packages, stampedOn: false), 0,
                       "control: the load defaults count nothing")
        try await packages.setDateFilter(FilterFixtures.preset(.d30))
        XCTAssertEqual(options.activeFilterCount(on: .packages, stampedOn: false), 1,
                       "Orders from off All time does not count as one")
        XCTAssertEqual(options.activeFilterCount(on: .packages, stampedOn: true), 2,
                       "Stamped on does not add to the Packages count")
        XCTAssertEqual(options.activeFilterCount(on: .tally, stampedOn: true), 1,
                       "Stamped counted on Tally, which has no stamp filter")
        try await packages.setSort(.value)
        XCTAssertEqual(options.activeFilterCount(on: .packages, stampedOn: false), 1,
                       "a sort counted toward the Filters button")
    }

    /// Choosing Orders from writes dateFilter into the ledger file, with the preset as the number 30 (the web's snapshot).
    func testOrdersFromIsSavedWithItsPresetAsANumber() async throws {
        let url = try FilterFixtures.ledgerURL(in: self, label: "orders-saved")
        let model = try await FilterFixtures.loadedPackages(try FilterFixtures.open(url))
        try await model.setDateFilter(FilterFixtures.preset(.d30))
        let saved = try FilterFixtures.savedObject(url)
        let filter = saved["dateFilter"] as? [String: Any]
        XCTAssertEqual(filter?["preset"] as? Int, 30, "Orders from did not reach the ledger file with its preset as the number 30")
    }

    /// A relaunch reads Orders from back from the ledger file into the shared options.
    func testOrdersFromReadsBackOnLoad() async throws {
        let url = try FilterFixtures.ledgerURL(in: self, label: "orders-readback")
        let first = try await FilterFixtures.loadedPackages(try FilterFixtures.open(url))
        try await first.setDateFilter(FilterFixtures.preset(.d30))
        let options = ViewOptions()
        let relaunched = try await FilterFixtures.loadedPackages(try FilterFixtures.open(url), options: options)
        XCTAssertEqual(options.dateFilter.preset, .d30, "a relaunch did not read Orders from back from the ledger file")
        XCTAssertEqual(relaunched.rows.map(\.gk), recentPackages, "a relaunch did not apply the saved Orders from")
    }
}
