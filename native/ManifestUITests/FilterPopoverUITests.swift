// Filters popover, Find row and Canceled page (decisions ledger-tab-holds-options, canceled-orders-leave-the-list,
// date-filter-spans-ledger-views, package-sort-swaps-with-view, stamped-filter-on-the-pipeline, find-refocus-after-check-in;
// design docs/design/native-filter-popover-notes.md, owner picks 153 b to 158 a).
//
// Red-first. Only testAPickKeepsThePopoverOpenAndATapOutsideShutsItWithoutReachingARow has run on a simulator (green on the
// iPhone 18 Pro); the other cases are compiled only. Each case fails on a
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
//   filters-from          the From row, under Exact dates (shown by filters-range:month). A button; its value reads "none" or
//                         the date. Tapping it opens a calendar whose day buttons carry the day number as their label.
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
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").waitForExistence(timeout: UIWait.hang),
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
        XCTAssertTrue(button.waitForExistence(timeout: UIWait.hang) && pill.exists, "the Filters button or the Find pill is missing on Packages")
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
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: UIWait.hang), "scope: All time shows no package row to tap")
        guard let pick = outsideRowPoint(app, card: card.frame) else { return }
        let (row, point) = pick
        let slot = row.identifier.replacingOccurrences(of: "package-row:", with: "card-slot:")
        let before = ScreenKit.el(app, slot).value as? String
        let window = app.windows.firstMatch
        let frame = window.frame
        window.coordinate(withNormalizedOffset: CGVector(dx: (point.x - frame.minX) / frame.width,
                                                          dy: (point.y - frame.minY) / frame.height)).tap()
        XCTAssertFalse(ScreenKit.el(app, "filters-popover").exists, "a tap outside the popover did not shut it")
        XCTAssertEqual(ScreenKit.el(app, slot).value as? String, before,
                       "the tap outside the popover reached the package row: its card slot changed")
    }

    /// A point on screen, inside a package row and outside the popover's card, the find row and the tab bar, for the outside
    /// tap. A row is inset 16 pt each side, as the card is, so no strip lies beside the card. The point sits in the gap between
    /// the card and the find row, or in the band above the card. Nil, with a failure that names the frames, when neither holds.
    func outsideRowPoint(_ app: XCUIApplication, card: CGRect) -> (XCUIElement, CGPoint)? {
        let window = app.windows.firstMatch.frame
        let bar = app.tabBars.firstMatch.frame
        let findRow = ScreenKit.el(app, "packages-find-row").frame
        let floor = bar.isEmpty ? window.maxY : min(window.maxY, bar.minY)
        let rows = app.descendants(matching: .other).matching(NSPredicate(format: "identifier BEGINSWITH 'package-row:'"))
            .allElementsBoundByIndex
        let gap = (lo: card.maxY, hi: findRow.isEmpty ? floor : min(findRow.minY, floor))
        let band = (lo: window.minY, hi: card.minY)
        for (lo, hi) in [gap, band] {
            for row in rows where row.exists && !row.frame.isEmpty {
                let f = row.frame
                let top = max(lo, f.minY), bottom = min(hi, f.maxY)
                if bottom - top >= 4 { return (row, CGPoint(x: f.midX, y: (top + bottom) / 2)) }
            }
        }
        let seen = rows.prefix(5).map { "\($0.identifier) \($0.frame)" }.joined(separator: ", ")
        XCTFail("scope: no on-screen point of a package row lies outside the popover, the find row and the tab bar; "
                + "window \(window), card \(card), find row \(findRow), tab bar \(bar), rows \(seen)")
        return nil
    }

    /// The button reads plain Filters at the load defaults. Showing does not count, and Orders from counts only off All time
    /// (page item 154 a).
    func testTheButtonCountsOnlyOrdersFromOffAllTime() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        let button = ScreenKit.el(app, "filters-button", .button)
        XCTAssertTrue(button.waitForExistence(timeout: UIWait.hang), "the Filters button is missing")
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
        XCTAssertTrue(stamped.waitForExistence(timeout: UIWait.hang), "the popover has no Stamped row with a package stamped")
        XCTAssertEqual(stamped.label, "○ 1", "the Stamped row does not read ○ 1 with one package stamped")
        ScreenKit.tap(app, "filters-stamped", .button)
        XCTAssertTrue(ScreenKit.el(app, "filters-popover").exists, "the Stamped pick shut the popover")
        XCTAssertTrue(stamped.isSelected, "the Stamped filter is not on after the pick")
        XCTAssertEqual(stamped.label, "● 1", "the Stamped row does not read ● 1 once on")
    }

    // MARK: Packages: a day tap in the Exact dates From calendar

    /// Scrolls the popover's own body up, from its lower left margin, until `element` is reachable. The body is a scroll view
    /// under the popover's heading, so the list's reveal does not reach it.
    func scrollPopover(_ app: XCUIApplication, to element: XCUIElement) {
        let card = ScreenKit.el(app, "filters-popover")
        var drags = 0
        while !app.isReachable(element) && drags < 6 {
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.8))
                .press(forDuration: 0.05, thenDragTo: card.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.3)))
            drags += 1
        }
    }

    /// A day tap in the From calendar sets From. The popover's tap gesture took the calendar's taps, so no day set either end
    /// (fix a68541b3). Only the day tapped is asserted: the month and year follow the device clock, so the case does not read them.
    func testADayTapInTheFromCalendarSetsTheFromDate() throws {
        let app = ScreenKit.launch(width: 375, tab: "Packages")
        openFilters(app)
        let month = ScreenKit.el(app, "filters-range:month", .button)
        XCTAssertTrue(month.waitForExistence(timeout: UIWait.hang), "the Orders from grid has no By month button")
        scrollPopover(app, to: month)
        month.tap()
        let exact = ScreenKit.el(app, "filters-range:exact", .button)
        XCTAssertTrue(exact.waitForExistence(timeout: UIWait.hang), "By month shows no Exact dates button")
        scrollPopover(app, to: exact)
        exact.tap()
        let from = ScreenKit.el(app, "filters-from", .button)
        XCTAssertTrue(from.waitForExistence(timeout: UIWait.hang), "Exact dates shows no From row")
        XCTAssertEqual(from.value as? String, "none", "From does not read none before a day is tapped")
        scrollPopover(app, to: from)
        from.tap()
        let day = ScreenKit.el(app, "filters-popover").buttons
            .matching(NSPredicate(format: "label MATCHES %@", #".*\b15\b.*"#)).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: UIWait.hang), "the From calendar shows no day 15 to tap")
        scrollPopover(app, to: day)
        day.tap()
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value MATCHES %@", #".*\b15\b.*"#), object: from)
        XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: UIWait.hang), .completed,
                       "From does not show day 15 after the tap; it reads \(from.value as? String ?? "no value")")
        // A second tap on the picked day clears the grid's mark, and the end keeps its date: From still shows day 15.
        scrollPopover(app, to: day)
        day.tap()
        let kept = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value MATCHES %@", #".*\b15\b.*"#), object: from)
        XCTAssertEqual(XCTWaiter.wait(for: [kept], timeout: UIWait.hang), .completed,
                       "a second tap on day 15 cleared From; it reads \(from.value as? String ?? "no value")")
    }

    // MARK: Tally: the find row, and no search field or sort menu of its own

    /// Tally holds the find row: the Filters button and the Find pill, as on Packages. Its own search field and sort menu are gone,
    /// and the sort is in the popover, with Tally's keys (page item 155 a).
    func testTallyHoldsTheFindRowAndNoSearchFieldOrSortMenu() throws {
        let app = ScreenKit.launch(width: 375, tab: "Tally")
        XCTAssertTrue(ScreenKit.el(app, "tally-find-row").waitForExistence(timeout: UIWait.hang), "Tally has no find row")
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
        XCTAssertTrue(find.waitForExistence(timeout: UIWait.hang), "the Ledger tab has no Find group")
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
        XCTAssertTrue(card.waitForExistence(timeout: UIWait.hang), "the Ledger tab has no Canceled card")
        XCTAssertEqual(ScreenKit.el(app, "canceled-count").label, "0", "the Canceled card does not read 0 with no canceled line")
        XCTAssertLessThan(card.frame.minY, ScreenKit.el(app, "ledger-group-data").frame.minY, "the Canceled card is not above Data")
        ScreenKit.tap(app, "canceled-card")
        XCTAssertTrue(ScreenKit.el(app, "canceled-page").waitForExistence(timeout: UIWait.hang), "the Canceled card did not open its page")
        XCTAssertFalse(ScreenKit.el(app, FindPillID.pill).exists, "the Canceled page holds a Find pill")
        let back = ScreenKit.el(app, "BackButton", .button)
        XCTAssertTrue(back.waitForExistence(timeout: UIWait.hang), "scope: the Canceled page has no system back button")
        XCTAssertEqual(back.label, "Ledger", "the back button on the Canceled page is not labelled Ledger")
        ScreenKit.tap(app, "BackButton", .button)
        XCTAssertFalse(ScreenKit.el(app, "canceled-page").exists, "‹ Ledger did not leave the Canceled page")
        XCTAssertTrue(app.tabBars.buttons["Ledger"].isSelected, "the Ledger tab is not current after ‹ Ledger")
    }
}
