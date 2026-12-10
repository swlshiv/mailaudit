// Filters popover, Find row and Canceled page (decisions ledger-tab-holds-options, canceled-orders-leave-the-list,
// date-filter-spans-ledger-views, package-sort-swaps-with-view, stamped-filter-on-the-pipeline, find-refocus-after-check-in;
// design docs/design/native-filter-popover-notes.md, owner picks 153 b to 158 a).
//
// Red-first, and NOT RUN by the test-author: no simulator is booted here, so this file is compiled only. Each case fails on a
// missing identifier on the current code, the convention LedgerSyncUITests states. The builder runs them red, then green.
//
// Contract the tests name (the builder implements it):
//   filters-button        the Filters button, left of the Find pill, on Packages and on Tally. A button. Its label is
//                         "Filters" at the load defaults, or "Filters, N on" with N the filters off their default.
//   filters-dot           the dot on the button. It is hidden from accessibility, so no case reads it; the label carries the count.
//   filters-popover       the card, a group labelled "Filters". filters-button opens it and shuts it. A tap outside it,
//                         Escape and a change of tab shut it. A pick keeps it open. Nothing about it is saved.
//   filters-row-showing   the Showing row. filters-showing is its button; its value reads "Unreceived" or "Everything".
//   filters-row-sorted    the Sorted by row. filters-sort:<key> is each option button. Packages keys: newest, oldest,
//                         value, rate, seller. Tally keys: missing, basis, ordered, value, rate, name (TallySort raw values).
//   filters-row-orders    the Orders from row. filters-range:<preset> is each option button: all, 30, 45, 60, 90, last,
//                         month, exact.
//   filters-row-stamped   the Stamped row, Packages only, present only while a package is stamped. filters-stamped is its
//                         button: label "○ N", or "● N" while on; isSelected while on.
//   tally-find-row        the row on Tally that holds filters-button and the Find pill (FindPillID.pill).
//   ledger-group-data     the Data group label on the Ledger tab (identifier only; its text stays "Data").
//   ledger-find-group     the Find group label on the Ledger tab, after the Data group. ledger-keep-typing sits under it.
//   ledger-group-view     the View group label. It must not exist on the Ledger tab.
//   canceled-card         the Canceled card at the top of the Ledger tab. canceled-count is its count text.
//   canceled-page         the Canceled page, a section labelled "Canceled orders".
//   BackButton            the system back button on the Canceled page, labelled "Ledger". iOS names it so and ignores the
//                         app's id, so the case queries it by that name and checks its label first.
//
// Every key here is fake. No request leaves the process.

import ManifestKit
import XCTest

@MainActor
final class FilterPopoverUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Opens the Filters popover from its button and waits for the card.
    func openFilters(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        ScreenKit.tap(app, "filters-button", .button, file: file, line: line)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").waitForExistence(timeout: 5),
                      "the Filters popover did not open", file: file, line: line)
    }

    // MARK: Packages: the popover's rows, its picks and its outside tap

    /// The button opens the popover, which holds Showing, Sorted by and Orders from in that order. Stamped is absent while no
    /// package is stamped (page item 153 b, and the row is absent at 0 stamped).
    func testFiltersButtonOpensThePopoverWithItsRowsInOrder() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        openFilters(app)
        let showing = ScreenKit.el(app, "filters-row-showing")
        let sorted = ScreenKit.el(app, "filters-row-sorted")
        let orders = ScreenKit.el(app, "filters-row-orders")
        XCTAssertTrue(showing.exists, "the popover has no Showing row")
        XCTAssertTrue(sorted.exists, "the popover has no Sorted by row")
        XCTAssertTrue(orders.exists, "the popover has no Orders from row")
        XCTAssertLessThan(showing.frame.minY, sorted.frame.minY, "Showing is not above Sorted by")
        XCTAssertLessThan(sorted.frame.minY, orders.frame.minY, "Sorted by is not above Orders from")
        XCTAssertFalse(ScreenKit.el(app, "filters-row-stamped").exists, "the Stamped row shows with no package stamped")
    }

    /// The Filters button sits left of the Find pill, on the pill's row, and the pill starts after it (design notes, the find row).
    func testTheFiltersButtonSitsLeftOfThePillOnOneRow() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        let button = ScreenKit.el(app, "filters-button", .button)
        let pill = ScreenKit.el(app, FindPillID.pill)
        XCTAssertTrue(button.waitForExistence(timeout: 5) && pill.exists, "the Filters button or the Find pill is missing on Packages")
        XCTAssertLessThan(button.frame.maxX, pill.frame.minX, "the Filters button is not left of the Find pill")
        XCTAssertEqual(button.frame.midY, pill.frame.midY, accuracy: 1, "the Filters button is not on the Find pill's row")
    }

    /// A pick keeps the popover open. A tap on a package row outside it shuts the popover and reaches no row: the line's box
    /// stays as it was.
    func testAPickKeepsThePopoverOpenAndATapOutsideShutsItWithoutReachingARow() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        openFilters(app)
        ScreenKit.tap(app, "filters-sort:seller", .button)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").exists, "a sort pick shut the popover")
        ScreenKit.tap(app, "filters-range:30", .button)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").exists, "a range pick shut the popover")
        // 30 days hides every May to July seed row, so the last pick is All time, which leaves the rows to tap.
        ScreenKit.tap(app, "filters-range:all", .button)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").exists, "a range pick shut the popover")

        let card = ScreenKit.el(app, "filters-popover")
        let rows = app.descendants(matching: .other).matching(NSPredicate(format: "identifier BEGINSWITH 'package-row:'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "scope: All time shows no package row to tap")
        let row = rows.allElementsBoundByIndex.first { $0.exists && !$0.frame.intersects(card.frame) }
        let outside = try XCTUnwrap(row, "scope: no package row lies outside the popover, so no tap outside can reach one")
        let slot = outside.identifier.replacingOccurrences(of: "package-row:", with: "card-slot:")
        let before = ScreenKit.el(app, slot).value as? String
        outside.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
        XCTAssertFalse(ScreenKit.el(app, "filters-popover").exists, "a tap outside the popover did not shut it")
        XCTAssertEqual(ScreenKit.el(app, slot).value as? String, before,
                       "the tap outside the popover reached the package row: its card slot changed")
    }

    /// The button reads plain Filters at the load defaults. Showing does not count, and Orders from counts only off All time
    /// (page item 154 a).
    func testTheButtonCountsOnlyOrdersFromOffAllTime() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        let button = ScreenKit.el(app, "filters-button", .button)
        XCTAssertTrue(button.waitForExistence(timeout: 5), "the Filters button is missing")
        XCTAssertEqual(button.label, "Filters", "at the load defaults the button does not read plain Filters")
        openFilters(app)
        ScreenKit.tap(app, "filters-showing", .button)
        XCTAssertEqual(button.label, "Filters", "Showing set to Everything counts toward the button")
        ScreenKit.tap(app, "filters-range:30", .button)
        ScreenKit.tap(app, "filters-button", .button)
        XCTAssertEqual(button.label, "Filters, 1 on", "Orders from off All time does not count as one")
    }

    /// Stamped is the popover's last Packages row once a package is stamped. It reads ○ N with the filter off, and a pick turns it
    /// on and keeps the popover open (page item 153 b).
    func testStampedRowAppearsOnceAPackageIsStampedAndAPickKeepsThePopoverOpen() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        ScreenKit.stamp(app, PackageStampUITests.a1, kind: "claim")
        openFilters(app)
        let stamped = ScreenKit.el(app, "filters-stamped", .button)
        XCTAssertTrue(stamped.waitForExistence(timeout: 5), "the popover has no Stamped row with a package stamped")
        XCTAssertEqual(stamped.label, "○ 1", "the Stamped row does not read ○ 1 with one package stamped")
        ScreenKit.tap(app, "filters-stamped", .button)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").exists, "the Stamped pick shut the popover")
        XCTAssertTrue(stamped.isSelected, "the Stamped filter is not on after the pick")
        XCTAssertEqual(stamped.label, "● 1", "the Stamped row does not read ● 1 once on")
    }

    // MARK: Tally: the find row, and no search field or sort menu of its own

    /// Tally holds the find row: the Filters button and the Find pill, as on Packages. Its own search field and sort menu are gone,
    /// and the sort is in the popover, with Tally's keys (page item 155 a).
    func testTallyHoldsTheFindRowAndNoSearchFieldOrSortMenu() throws {
        let app = ScreenKit.launch(width: 375, tab: "Tally")
        XCTAssertTrue(ScreenKit.el(app, "tally-find-row").waitForExistence(timeout: 5), "Tally has no find row")
        XCTAssertTrue(ScreenKit.el(app, "filters-button", .button).exists, "the Tally find row holds no Filters button")
        XCTAssertTrue(ScreenKit.el(app, FindPillID.pill).exists, "the Tally find row holds no Find pill")
        XCTAssertFalse(ScreenKit.el(app, "tally-search").exists, "Tally still has its own search field")
        XCTAssertFalse(ScreenKit.el(app, "tally-sort").exists, "Tally still has its own sort menu")
        openFilters(app)
        XCTAssertTrue(ScreenKit.el(app, "filters-row-sorted").exists, "Tally's popover has no Sorted by row")
        XCTAssertTrue(ScreenKit.el(app, "filters-sort:basis", .button).exists, "Sorted by does not offer Tally's Cost basis")
        XCTAssertFalse(ScreenKit.el(app, "filters-row-stamped").exists, "Tally's popover offers a Stamped row")
    }

    // MARK: Ledger: the Find group, and the Canceled card and page

    /// The Ledger tab has no View group. Keep typing sits in its own Find group after Data.
    func testLedgerTabHasAFindGroupAfterDataAndNoViewGroup() throws {
        let app = ScreenKit.launch(width: 375, tab: "Ledger")
        let find = ScreenKit.el(app, "ledger-find-group")
        XCTAssertTrue(find.waitForExistence(timeout: 5), "the Ledger tab has no Find group")
        XCTAssertFalse(ScreenKit.el(app, "ledger-group-view").exists, "the Ledger tab still has a View group")
        let data = ScreenKit.el(app, "ledger-group-data")
        XCTAssertTrue(data.exists, "scope: the Ledger tab has no Data group to order the Find group against")
        XCTAssertLessThan(data.frame.minY, find.frame.minY, "the Find group is not after Data")
        let keep = ScreenKit.el(app, "ledger-keep-typing")
        XCTAssertTrue(keep.exists, "Keep typing is not on the Ledger tab")
        XCTAssertLessThan(find.frame.minY, keep.frame.minY, "Keep typing is not under the Find group")
    }

    /// The Canceled card sits at the top of the Ledger tab and reads 0 with no canceled line. Tapping it opens the Canceled page,
    /// which holds no Find pill. ‹ Ledger returns to the Ledger tab.
    func testCanceledCardShowsAtZeroAndOpensThePageWithALedgerBack() throws {
        let app = ScreenKit.launch(width: 375, tab: "Ledger")
        let card = ScreenKit.el(app, "canceled-card")
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the Ledger tab has no Canceled card")
        XCTAssertEqual(ScreenKit.el(app, "canceled-count").label, "0", "the Canceled card does not read 0 with no canceled line")
        XCTAssertLessThan(card.frame.minY, ScreenKit.el(app, "ledger-group-data").frame.minY, "the Canceled card is not above Data")
        ScreenKit.tap(app, "canceled-card")
        XCTAssertTrue(ScreenKit.el(app, "canceled-page").waitForExistence(timeout: 5), "the Canceled card did not open its page")
        XCTAssertFalse(ScreenKit.el(app, FindPillID.pill).exists, "the Canceled page holds a Find pill")
        let back = ScreenKit.el(app, "BackButton", .button)
        XCTAssertTrue(back.waitForExistence(timeout: 5), "scope: the Canceled page has no system back button")
        XCTAssertEqual(back.label, "Ledger", "the back button on the Canceled page is not labelled Ledger")
        ScreenKit.tap(app, "BackButton", .button)
        XCTAssertFalse(ScreenKit.el(app, "canceled-page").exists, "‹ Ledger did not leave the Canceled page")
        XCTAssertTrue(app.tabBars.buttons["Ledger"].isSelected, "the Ledger tab is not current after ‹ Ledger")
    }
}
