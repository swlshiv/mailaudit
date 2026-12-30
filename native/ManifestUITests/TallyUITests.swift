// Tally UI tests (lane N6, native-build-lanes, card-tally-row-counts-first, tally-row-lists-its-copies,
// no-layout-shift-under-pointer).
//
// Red-first. The Tally tab is a placeholder on main. The builder draws the view and makes these pass.
// Each test checks that a row exists before it acts, so the red reads "rows missing" and never a tap on nothing.
//
// Contract the tests name (the builder implements all of it). The launch arguments are N5's:
// -ManifestUITestSeed (the shared fixture: 12 lines, 8 Tally rows) and -ManifestUITestWidth <pt>.
//   Tab: the tab bar button "Tally".
//   Row: identifier "tally-row:<product name>", for example "tally-row:Lightning Bolt". Its header button
//     has the identifier "tally-toggle:<product name>" and opens or closes the row.
//   Copy: an open row holds one element per shown copy, "tally-copy:<item key>". Its label holds the seller,
//     the order id, the set and the day of the month.
//   Copy control: "tally-checkin:<item key>", a 44pt hit region, labelled "Check in <name>" or
//     "Undo check in <name>" (the Packages control, same wording).
//   Sort: no sort menu on Tally (tally-sort is gone). The sort is the Sorted by row of the Filters popover (filters-button,
//     ledger-tab-holds-options, page item 155 a). Its six labels are buttons, and the chosen one reads isSelected.
//   Search: no search field on Tally (tally-search is gone). The query is typed in the Find pill (FindPillID.field) on the
//     find row, beside filters-button (tally-find-row, FilterPopoverUITests).
//   Empty search: no row, and exactly one button whose label has "clear" in it, labelled "Clear Search".
//     The Find pill's clear control counts, so a builder adding a second must not.
//
// testTextClippedAuditCanFail is a control, not a red-first case. It passes on main: the clipped-text audit does
// find clipped text in the existing screens at a very narrow width. That is all it shows. No Tally view exists,
// so no run has yet shown the audit flag a clipped sort label. The bounds check on the control is the other half.
//
// Every key here is fake. The tests read no Keychain item.

import ManifestKit
import XCTest

@MainActor
final class TallyUITests: XCTestCase {
    static let sortLabels = ["Most Missing", "Cost Basis", "Most Ordered", "$ Remaining", "Unit Rate", "Name A\u{2013}Z"]
    static let minHit: CGFloat = 44

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: helpers

    /// `size` is a UIContentSizeCategory name; pass it where a test depends on the default type size, so a
    /// simulator left at another size cannot move the result. `seed` names a fixture file to seed from; it must come
    /// right after the flag. nil seeds the bundled ledger, as every other case does.
    func launch(width: Int? = nil, size: String? = nil, seed: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-ManifestUITestSeed"] + (seed.map { [$0] } ?? [])
        if let width { args += ["-ManifestUITestWidth", String(width)] }
        if let size { args += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchArguments = args
        app.launch()
        return app
    }

    /// The one home for an element lookup is ScreenKit.el; `type` is the type the SwiftUI view draws.
    func element(_ app: XCUIApplication, _ id: String, _ type: XCUIElement.ElementType = .any) -> XCUIElement {
        ScreenKit.el(app, id, type)
    }

    func elements(_ app: XCUIApplication, prefix: String, _ type: XCUIElement.ElementType = .any) -> [XCUIElement] {
        app.descendants(matching: type)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).allElementsBoundByIndex
    }

    /// The Tally tab, open, with its rows loaded. `row` is the product whose row proves the load.
    func openTally(_ app: XCUIApplication, row: String = "Lightning Bolt") {
        let tab = app.tabBars.buttons["Tally"]
        XCTAssertTrue(tab.waitForExistence(timeout: UIWait.hang), "the Tally tab is missing")
        tab.tap()
        XCTAssertTrue(element(app, "tally-row:\(row)").waitForExistence(timeout: UIWait.hang),
                      "the Tally tab shows no rows (tally-row:\(row) is missing)")
    }

    /// Opens a row and waits for its copies.
    func open(_ app: XCUIApplication, _ name: String, firstCopy: String) {
        let toggle = element(app, "tally-toggle:\(name)")
        XCTAssertTrue(toggle.waitForExistence(timeout: UIWait.hang), "the header button tally-toggle:\(name) is missing")
        toggle.tap()
        XCTAssertTrue(element(app, "tally-copy:\(firstCopy)").waitForExistence(timeout: UIWait.hang), "row \(name) did not list its copies")
    }

    func frames(_ app: XCUIApplication) -> [String: CGRect] {
        var out: [String: CGRect] = [:]
        for prefix in ["tally-row:", "tally-copy:", "tally-checkin:"] {
            for el in elements(app, prefix: prefix) { out[el.identifier] = el.frame }
        }
        return out
    }

    func clearControls(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "clear"))
    }

    // MARK: accessibility audit, one screen state per method

    // The audit, app.auditSkippingTabBar(ruled:), lives in AuditSkippingTabBarUITests.swift.

    /// Seeded from the two-order fixture, so the four rows fit above the tab bar; each row is checked clear of it before the audit.
    func testAccessibilityAuditTallyScreenWithRows() throws {
        let app = launch(seed: ScreenKit.twoOrdersSeed)
        openTally(app)
        ScreenKit.assertRowsClearOfTheTabBar(app, prefix: "tally-row:", atLeast: 4)
        try app.auditSkippingTabBar(ruled: skipMeasuredContrastFlags)
    }

    /// The open row is audited alone. On the full list, opening Lightning Bolt adds three copies and pushes the last
    /// row (Ponder) under the glass tab bar. The audit reads that cut row as a contrast failure, which says nothing about
    /// the palette. A search that leaves one product leaves no row cut or hidden by the bar.
    func testAccessibilityAuditTallyScreenWithARowOpen() throws {
        let app = launch()
        openTally(app)
        // The query is typed in the Find pill on the find row. Untyped: typed as a text view the field was not found (3 of 3
        // local tries, 2026-11-29).
        let search = element(app, FindPillID.field)
        XCTAssertTrue(search.waitForExistence(timeout: UIWait.hang), "the Find field \(FindPillID.field) is missing on Tally")
        search.tap()
        search.typeText("Lightning\n")  // the return key closes the keyboard, so the tab bar shows
        // A row is a container (TallyView.swift:200-201), typed .other. The row list below reads the same type, and
        // Lightning Bolt must come back in it, so a wrong type fails the test there as well.
        let ponder = element(app, "tally-row:Ponder", .other)
        let ponderGone = NSPredicate(format: "exists == false")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ponderGone, object: ponder)], timeout: UIWait.hang),
                       .completed, "the search left the Ponder row on screen")
        XCTAssertEqual(elements(app, prefix: "tally-row:", .other).map(\.identifier), ["tally-row:Lightning Bolt"],
                       "the search should leave one product")
        open(app, "Lightning Bolt", firstCopy: "B1|0|pLightningBolt")

        let barTop = app.tabBars.firstMatch.frame.minY
        XCTAssertGreaterThan(barTop, 0, "the tab bar is not on screen")
        for (id, frame) in frames(app) {
            XCTAssertLessThanOrEqual(frame.maxY, barTop, "\(id) reaches under the tab bar, so the audit would read a cut row")
        }
        try app.auditSkippingTabBar(ruled: skipMeasuredContrastFlags)
    }

    /// The audit with an overflowing meta line. The Set Card meta is far wider than its column, so the row draws a "…"
    /// over the column's edge (owner ruling, decision audit-skips-measured-flags). No skip covers the line: the Text
    /// is hard-clipped, never truncated, so the audit raises no finding. A truncating Text raises a clipped-text issue
    /// that can come back with no identifier, so the test asserts no finding at all on the screen and does not look
    /// for one by id. The audit runs first, so a truncating build goes red there. Then the line's label is whole, and
    /// the Text is wider than the app window, so the "…" case runs on a line that really overflows. The window is the
    /// bound because the row's own frame is the union of its children and grows with the meta Text (measured on
    /// 2026-10-28: meta 722pt, row 855pt, window 402pt), so it cannot tell an overflowing line from a fitting one.
    /// A cut line must not widen its card: last, every card lies inside the 16pt gutters.
    func testAccessibilityAuditTallyScreenWithATruncatedMetaLine() throws {
        let app = launch(width: 375, size: "UICTContentSizeCategoryL", seed: Self.longSetSeed)
        openTally(app, row: Self.longSetRow)
        let ruled = try app.auditNamingElements(skipping: skipMeasuredContrastFlags)
        XCTAssertFalse(ruled.contains { $0.contains("id=tally-meta:") }, "an audit skip covers the meta line. Skipped: \(ruled)")
        let meta = wholeLongSetMeta(app)
        let window = app.windows.firstMatch
        XCTAssertGreaterThan(meta.frame.width, window.frame.width,
                             "the meta line does not overflow: meta \(meta.frame), window \(window.frame)")

        // Then no part of the row leaves the column. Every card keeps the 16pt gutters of the 375pt frame (the same
        // column and gutter SyncAdvisoryUITests reads), and the header button and the outstanding line lie inside the window.
        let gutter = SyncAdvisoryUITests.gutter, slack = SyncAdvisoryUITests.slack
        let left = (window.frame.width - SyncAdvisoryUITests.column) / 2 + gutter
        let right = left + SyncAdvisoryUITests.column - 2 * gutter
        let cards = elements(app, prefix: "tally-row:")
        XCTAssertFalse(cards.isEmpty, "the Tally tab shows no rows")
        var outside = cards.filter { $0.frame.minX < left - slack || $0.frame.maxX > right + slack }
            .map { "\($0.identifier) \($0.frame) (gutters \(left) to \(right))" }
        for id in ["tally-toggle:\(Self.longSetRow)", "tally-left:\(Self.longSetRow)"] {
            let part = element(app, id)
            XCTAssertTrue(part.exists, "\(id) is missing")
            if part.frame.minX < window.frame.minX - slack || part.frame.maxX > window.frame.maxX + slack {
                outside.append("\(id) \(part.frame) (window \(window.frame))")
            }
        }
        XCTAssertEqual(outside, [], "these frames lie outside their bounds")
    }

    // MARK: the copies list

    /// An open row lists every copy it counts, with the seller, the order id, the set and the date, and a 44pt control.
    func testOpenRowListsEveryCopyWithItsDetails() throws {
        let app = launch()
        openTally(app)
        open(app, "Lightning Bolt", firstCopy: "B1|0|pLightningBolt")
        let copies = [
            ("B1|0|pLightningBolt", "Beta Games", "B1", "29"),
            ("A1|0|pLightningBolt", "Alpha Cards", "A1", ""),
            ("C1|0|pLightningBolt", "Gamma Cards", "C1", ""),
        ]
        XCTAssertEqual(elements(app, prefix: "tally-copy:").count, 3, "the row should list its three copies")
        for (key, seller, order, day) in copies {
            let copy = element(app, "tally-copy:\(key)")
            XCTAssertTrue(copy.exists, "copy \(key) is missing")
            for part in [seller, order, "Test Set", day] where !part.isEmpty {
                XCTAssertTrue(copy.label.contains(part), "copy \(key) reads \u{201C}\(copy.label)\u{201D}, which lacks \(part)")
            }
            let control = element(app, "tally-checkin:\(key)")
            XCTAssertTrue(control.exists, "copy \(key) has no check-in control")
            XCTAssertGreaterThanOrEqual(control.frame.width, Self.minHit, "\(key) control is narrower than 44pt")
            XCTAssertGreaterThanOrEqual(control.frame.height, Self.minHit, "\(key) control is shorter than 44pt")
        }
    }

    // MARK: nothing moves when a copy completes

    /// Completing a copy moves nothing at 375pt: not the row, not the other rows, not the copies. The row keeps
    /// its outstanding line mounted, and the sort stays frozen (Urza's Saga would sort last if it re-sorted).
    func testNothingMovesWhenACopyCompletesAt375pt() throws {
        let app = launch(width: 375)
        openTally(app)
        open(app, "Urza's Saga", firstCopy: "D1|0|pUrzasSaga")
        // The control sits under the tab bar at 375pt. XCTest's tap scrolls the list to reach it and moves every row, so the
        // control is brought whole onto the screen first, and the before-frames are read after that.
        app.reveal(element(app, "tally-checkin:D1|0|pUrzasSaga"), whole: true)
        let controlId = "tally-checkin:D1|0|pUrzasSaga"
        let control = element(app, controlId)
        XCTAssertTrue(control.exists, "the copy has no check-in control")
        let before = frames(app)
        XCTAssertGreaterThanOrEqual(before.count, 10, "expected eight rows, one copy and its control")

        control.tap()
        let undone = NSPredicate(format: "label BEGINSWITH %@", "Undo check in")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: undone, object: control)], timeout: UIWait.hang),
                       .completed, "the check-in did not land")
        let after = frames(app)

        // Frames are fractional, so each edge and size is compared to half a point, not the whole rect exactly.
        for (id, frame) in before where id != controlId {
            guard let now = after[id] else {  // a throw would skip every id after this one
                XCTFail("\(id) left the screen when the copy completed")
                continue
            }
            for (part, was, then) in [("x", frame.minX, now.minX), ("y", frame.minY, now.minY),
                                      ("width", frame.width, now.width), ("height", frame.height, now.height)] {
                XCTAssertEqual(then, was, accuracy: 0.5, "\(id) moved when the copy completed (\(part))")
            }
        }
    }

    // MARK: the sort label

    /// Each of the six labels shows whole at 375pt in the Filters popover's Sorted by row: the option keeps to the frame, and the
    /// clipped-text audit finds nothing on it. A pick keeps the popover open, and the chosen option reads isSelected.
    func testEverySortLabelFitsAt375pt() throws {
        let app = launch(width: 375)
        openTally(app)
        ScreenKit.tap(app, "filters-button", .button)
        let card = element(app, "filters-popover")
        XCTAssertTrue(card.waitForExistence(timeout: UIWait.hang), "the Filters popover did not open on Tally")
        let inset = (app.windows.firstMatch.frame.width - 375) / 2

        for label in Self.sortLabels {
            let option = app.buttons[label]
            XCTAssertTrue(option.waitForExistence(timeout: UIWait.hang), "the Sorted by row has no \(label) option")
            option.tap()
            XCTAssertTrue(card.exists, "choosing \(label) shut the popover")
            XCTAssertTrue(option.isSelected, "after choosing \(label), that option does not read as the chosen sort")
            XCTAssertGreaterThanOrEqual(option.frame.minX, inset - 1, "\(label): the option starts outside the 375pt frame")
            XCTAssertLessThanOrEqual(option.frame.maxX, inset + 375 + 1, "\(label): the option ends outside the 375pt frame")

            var clipped: [String] = []
            try app.auditContrastFirst(for: .textClipped) { issue in
                guard let frame = issue.element?.frame, frame.intersects(option.frame) else { return true }
                clipped.append(issue.compactDescription)
                return false
            }
            XCTAssertEqual(clipped, [], "\(label) is clipped at 375pt")
        }
    }

    /// The control for the audit above: at a very narrow width the existing screens clip text, and the audit must say so.
    /// If this goes red, .textClipped cannot see truncation here and the sort-label case proves less than it claims.
    func testTextClippedAuditCanFail() throws {
        try XCTSkipUnless(XCUIApplication.auditsOn, "this control needs the audit to run; the run sets TEST_RUNNER_MANIFEST_UI_AUDIT=1")
        var found: [String] = []
        for width in [60, 90, 120] {
            let app = launch(width: width)
            let packages = app.tabBars.buttons["Packages"]
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: UIWait.hang), "the tab bar is missing")
            if packages.exists { packages.tap() }
            try app.auditContrastFirst(for: .textClipped) { issue in
                found.append("\(width)pt: \(issue.compactDescription)")
                return true
            }
            app.terminate()
        }
        XCTAssertFalse(found.isEmpty, "the clipped-text audit found nothing at 60, 90 or 120pt")
        add(XCTAttachment(string: found.joined(separator: "\n")))
    }

    // MARK: the meta line

    /// The meta line of a row ("2 sellers · 2 orders · Test Set") is one line at the default type size. The line
    /// height is the row's own rate line, a mono one-liner in the same header that cannot wrap (it is fixed to its
    /// width). A wrapped meta line is about twice that, so the cut is one and a half. At an accessibility type size the
    /// meta may wrap, so no case asserts there.
    func assertMetaIsOneLine(width: Int) {
        let app = launch(width: width, size: "UICTContentSizeCategoryL")
        openTally(app)
        let row = element(app, "tally-row:Counterspell")
        let meta = row.staticTexts["2 sellers \u{00B7} 2 orders \u{00B7} Test Set"]
        let rate = row.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "/ copy")).firstMatch
        XCTAssertTrue(meta.waitForExistence(timeout: UIWait.hang), "the Counterspell row has no meta line")
        XCTAssertTrue(rate.exists, "the Counterspell row has no rate line to measure a line by")
        XCTAssertLessThan(meta.frame.height, 1.5 * rate.frame.height,
                          "at \(width)pt the meta line is \(meta.frame.height)pt high, a wrapped line, against a one-line \(rate.frame.height)pt")
    }

    func testTheMetaLineIsOneLineAt320pt() { assertMetaIsOneLine(width: 320) }

    func testTheMetaLineIsOneLineAt375pt() { assertMetaIsOneLine(width: 375) }

    /// The seed that holds a long set name: ledger-long-seller.json, whose Set Card item has one (the fixture file is
    /// shared with PackageCardUITests, which reads only its L1 package).
    static let longSetSeed = "ledger-long-seller.json"
    static let longSetRow = "Set Card"
    static let longSet = "Fictional Anthology of the Northern Realm Commemorative Collector Edition Reprint Series"

    /// The long-set row's meta element, tally-meta:<name>, with its label checked: seller count, order count and the
    /// full set name. The line is cut on screen and drawn with a "…", but the element still holds the whole text.
    @discardableResult
    func wholeLongSetMeta(_ app: XCUIApplication) -> XCUIElement {
        let meta = element(app, "tally-meta:\(Self.longSetRow)")
        XCTAssertTrue(meta.waitForExistence(timeout: UIWait.hang), "the meta element tally-meta:\(Self.longSetRow) is missing")
        XCTAssertEqual(meta.label, "1 seller \u{00B7} 1 order \u{00B7} \(Self.longSet)", "the meta element's label is not the whole meta text")
        return meta
    }

    /// A set name far wider than the row ends in "…" on screen (owner ruling, decision audit-skips-measured-flags), and
    /// the meta element still holds the whole text in its label.
    func testALongSetNameIsWholeInTheMetaElementsLabel() throws {
        let app = launch(width: 375, seed: Self.longSetSeed)
        openTally(app, row: Self.longSetRow)  // red here, not on the identifier, if the seed has no Set Card item
        wholeLongSetMeta(app)
    }

    // MARK: an empty search

    /// A search with no hit shows no rows and exactly one Clear control. The control brings the rows back.
    func testEmptySearchShowsOneClearControl() throws {
        let app = launch()
        openTally(app)
        let search = element(app, FindPillID.field)
        XCTAssertTrue(search.waitForExistence(timeout: UIWait.hang), "the Find field \(FindPillID.field) is missing on Tally")
        search.tap()
        search.typeText("zzzz")

        let clear = clearControls(app)
        XCTAssertTrue(clear.firstMatch.waitForExistence(timeout: UIWait.hang), "an empty search shows no Clear control")
        XCTAssertEqual(elements(app, prefix: "tally-row:").count, 0, "rows still show for a search with no hit")
        XCTAssertEqual(clear.count, 1, "an empty search shows \(clear.count) Clear controls: \(clear.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(clear.firstMatch.label, "Clear Search")

        clear.firstMatch.tap()
        XCTAssertTrue(element(app, "tally-row:Lightning Bolt").waitForExistence(timeout: UIWait.hang), "Clear Search did not bring the rows back")
        XCTAssertEqual(clearControls(app).count, 0, "a Clear control remains with the search empty")
    }

    /// Tally has no "Hide received" switch: Showing is the one choice in the Filters popover, for Packages and Tally alike, and the
    /// Ledger tab has no View group to hold it. The scope is read first: the Tally tab must be the one on screen, or the absence
    /// would pass on any tab.
    func testTallyHasNoHideReceivedSwitch() throws {
        let app = launch()
        app.tabBars.buttons["Tally"].tap()
        XCTAssertTrue(app.tabBars.buttons["Tally"].isSelected, "scope: the Tally tab is not on screen")
        XCTAssertTrue(element(app, "tally-row:Lightning Bolt").waitForExistence(timeout: UIWait.hang), "scope: the Tally rows are not listed")
        XCTAssertFalse(app.switches["Hide received"].exists, "Tally has a Hide received switch; Showing is the Ledger row")
        XCTAssertFalse(app.buttons["Hide received"].exists, "Tally has a Hide received button; Showing is the Ledger row")
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Hide received")).count, 0,
            "Tally names a Hide received control somewhere in its tree")
    }
}
