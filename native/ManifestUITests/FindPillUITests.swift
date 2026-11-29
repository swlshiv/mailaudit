// The Find pill on Packages, one page (lane duo-find: the Packages cases of PR 387's FindPillUITests, ported onto main).
// The pill sits above the system tab bar. Its field filters the Packages list. Its clear control shows only while the
// field holds text (owner item 46, answer a, 2026-11-08 10:55 CST) and is 44 x 44 pt. Opening search moves no package row.
//
// Identifiers: FindPillID (ManifestKit) names find-pill, find-field and find-clear. Rows are package-row:<gk>.
// The seed is the shared fixture: D1 Delta Cards (Urza's Saga, one line), C1 Gamma Cards, A1 Alpha Cards, B1 Beta
// Games. Every key here is fake.
// Compile-checked only on this lane: no simulator is booted here. The run is owed to the Mac's one short check per batch.

import ManifestKit
import XCTest

@MainActor
final class FindPillUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Each seeded package, mounted in turn. The list is lazy, so a row below the fold is not in the tree until the list
    /// scrolls to it, and ScreenKit.mount does that scroll.
    func mountSeededPackages(_ app: XCUIApplication) {
        for key in ["A1::Alpha Cards", "B1::Beta Games", "C1::Gamma Cards", "D1::Delta Cards"] {
            XCTAssertTrue(ScreenKit.mount(app, "package-row:" + key), "scope: \(key) is not on the Packages list")
        }
    }

    /// The identifiers of the package rows in the tree now, sorted.
    func packageRowIds(_ app: XCUIApplication) -> [String] {
        ScreenKit.snapshot(app, prefixes: ["package-row:"]).keys.sorted()
    }

    /// The pill sits above the system tab bar on Packages: its bottom edge is above the bar's top.
    func testPillSitsAboveTheTabBarOnPackages() throws {
        let app = ScreenKit.launch(width: 375)
        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "scope: the system tab bar is missing on Packages")
        let pill = ScreenKit.el(app, FindPillID.pill)
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "the find pill \(FindPillID.pill) is missing on Packages")
        XCTAssertLessThanOrEqual(pill.frame.maxY, bar.frame.minY, "the find pill is not above the tab bar on Packages")
    }

    /// A query typed in the pill keeps the packages that hold a match. Urza's Saga is on one package (D1).
    func testTypingFiltersThePackagesList() throws {
        let app = ScreenKit.launch(width: 375)
        mountSeededPackages(app)
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Urza")
        XCTAssertEqual(packageRowIds(app), ["package-row:D1::Delta Cards"],
                       "a search for Urza leaves a package other than Delta Cards, or drops Delta Cards")
    }

    /// The clear control shows only while the field holds a query, and one tap clears the query and the list returns.
    /// The button is 44 x 44 pt, the hit region the button rule requires.
    func testClearButtonShowsOnlyWithTextAndClears() throws {
        let app = ScreenKit.launch(width: 375)
        mountSeededPackages(app)
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing")
        XCTAssertFalse(ScreenKit.el(app, FindPillID.clear).exists, "the find pill draws a clear control over an empty field")

        field.tap()
        field.typeText("Urza")
        let clear = ScreenKit.el(app, FindPillID.clear)
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "the find pill has no clear control while the field holds Urza")
        assertHitRegion(clear, "the find pill's clear control")

        clear.tap()
        XCTAssertFalse(ScreenKit.el(app, FindPillID.clear).exists, "the clear control stayed after the query was cleared")
        mountSeededPackages(app)
    }

    /// Opening search moves no package row. Each row on screen before the tap keeps its frame once the field is focused.
    /// A row the lazy list unmounts while the keyboard is up is not compared: it is not on screen to compare.
    func testOpeningSearchMovesNoPackageRow() throws {
        let app = ScreenKit.launch(width: 375)
        mountSeededPackages(app)
        let before = ScreenKit.snapshot(app, prefixes: ["package-row:"]).mapValues(\.frame)
        XCTAssertFalse(before.isEmpty, "scope: no package row to measure before search opens")

        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing")
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the keyboard did not open on the find field")

        let after = ScreenKit.snapshot(app, prefixes: ["package-row:"]).mapValues(\.frame)
        let common = before.keys.filter { after[$0] != nil }.sorted()
        XCTAssertFalse(common.isEmpty, "scope: no package row is on screen both before and after search opened")
        for id in common {
            XCTAssertEqual(after[id], before[id], "\(id) moved when search opened (no-layout-shift-under-pointer)")
        }
    }

    /// The find field's hit region is at least 44pt tall on Packages. The audit reads a field's hit region, which a one-line
    /// field can make smaller than its frame. Only the find field's issues fail here: the closure ignores every other issue.
    func testFindFieldHitAreaIsAtLeast44ptTall() throws {
        let app = ScreenKit.launch(width: 375)
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "scope: the find field \(FindPillID.field) is missing on Packages")
        try app.performAccessibilityAudit(for: .hitRegion) { issue in
            issue.element?.identifier != FindPillID.field
        }
    }

    // MARK: Keep typing (the Ledger setting, saved on this device)

    /// Keep typing is on: a seeded launch clears the saved value, so it starts on. After a check-in under a query the keyboard
    /// comes back up on the Find field, and the whole query is selected, so one letter typed next replaces it.
    func testKeepTypingOnBringsTheKeyboardBackWithTheQuerySelected() throws {
        let app = ScreenKit.launch(width: 375)
        XCTAssertTrue(ScreenKit.mount(app, "package-row:" + PackageBulkUITests.d1), "scope: D1 is not on the Packages list")
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Urza")

        ScreenKit.checkIn(app, PackageBulkUITests.urza)

        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5),
                      "Keep typing is on, but no keyboard came back on the find field after the check-in")
        app.typeText("B")
        XCTAssertEqual(ScreenKit.el(app, FindPillID.field).value as? String, "B",
                       "the query was not selected: one letter typed after the check-in did not replace it")
    }

    /// Keep typing is off (turned off on Ledger): a check-in under a query leaves the keyboard down. Nothing refocuses the field.
    func testKeepTypingOffLeavesTheKeyboardDownAfterACheckIn() throws {
        let app = ScreenKit.launch(width: 375)
        app.tabBars.buttons["Ledger"].tap()
        ScreenKit.tap(app, "ledger-keep-typing")
        app.tabBars.buttons["Packages"].tap()
        XCTAssertTrue(ScreenKit.mount(app, "package-row:" + PackageBulkUITests.d1), "scope: D1 is not on the Packages list")
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Urza")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "anchor: the keyboard is up while the query is typed")

        ScreenKit.checkIn(app, PackageBulkUITests.urza)

        XCTAssertFalse(app.keyboards.firstMatch.exists, "Keep typing is off, but the check-in brought the keyboard back")
    }
}
