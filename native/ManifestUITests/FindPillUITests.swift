// The Find pill on Packages, one page (lane duo-find: the Packages cases of PR 387's FindPillUITests, ported onto main).
// The pill sits above the system tab bar. Its field filters the Packages list. Its clear control shows only while the
// field holds text (owner item 46, answer a, 2026-11-08 10:55 CST) and is 44 x 44 pt. Opening search moves no package row.
//
// Identifiers: FindPillID (ManifestKit) names find-pill, find-field and find-clear. Rows are package-row:<gk>.
// The seed is the shared fixture: D1 Delta Cards (Urza's Saga, one line), C1 Gamma Cards, A1 Alpha Cards, B1 Beta
// Games. Every key here is fake.
// Compile-checked only on this lane: no simulator is booted here. The run is owed to the Mac's one short check per batch.

import ManifestKit
import UIKit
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
        XCTAssertTrue(bar.waitForExistence(timeout: UIWait.hang), "scope: the system tab bar is missing on Packages")
        let pill = ScreenKit.el(app, FindPillID.pill)
        XCTAssertTrue(pill.waitForExistence(timeout: UIWait.hang), "the find pill \(FindPillID.pill) is missing on Packages")
        XCTAssertLessThanOrEqual(pill.frame.maxY, bar.frame.minY, "the find pill is not above the tab bar on Packages")
    }

    /// A query typed in the pill keeps the packages that hold a match. Urza's Saga is on one package (D1).
    func testTypingFiltersThePackagesList() throws {
        let app = ScreenKit.launch(width: 375)
        mountSeededPackages(app)
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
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
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        XCTAssertFalse(ScreenKit.el(app, FindPillID.clear).exists, "the find pill draws a clear control over an empty field")

        field.tap()
        field.typeText("Urza")
        let clear = ScreenKit.el(app, FindPillID.clear)
        XCTAssertTrue(clear.waitForExistence(timeout: UIWait.hang), "the find pill has no clear control while the field holds Urza")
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
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: UIWait.hang), "the keyboard did not open on the find field")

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
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "scope: the find field \(FindPillID.field) is missing on Packages")
        try app.auditContrastFirst(for: .hitRegion) { issue in
            issue.element?.identifier != FindPillID.field
        }
    }

    // MARK: Keep typing (the Ledger setting, saved on this device)
    //
    // The cases check in one line of A1 (three lines) under the query "Lightning". A1 stays listed: its other two lines are
    // unreceived. A one-line card would drop off the list on its own check-in under Unreceived, and these cases measure the
    // keyboard, not the list.

    /// Mounts A1 and types "Lightning" with the keys up. The Find pill holds the keys from here until they are put away.
    func typeLightning(_ app: XCUIApplication) {
        XCTAssertTrue(ScreenKit.mount(app, "package-row:" + PackageBulkUITests.a1), "scope: A1 is not on the Packages list")
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Lightning")
        _ = ScreenKit.requireKeysUp(app)
    }

    /// Mounts A1, types "Lightning", then puts the keys away with Return. The keys-away case starts here, so the check-in alone
    /// decides whether the keys come back.
    func typeLightningThenPutKeysAway(_ app: XCUIApplication) {
        typeLightning(app)
        let field = ScreenKit.el(app, FindPillID.field)
        field.typeText(XCUIKeyboardKey.return.rawValue)
        ScreenKit.wait("exists == false", for: app.keyboards.firstMatch, "Return did not put the keys away before the check-in")
        XCTAssertEqual(ScreenKit.el(app, FindPillID.field).value as? String, "Lightning", "anchor: Return left the query in the field")
    }

    /// Keep typing is on: a seeded launch clears the saved value, so it starts on. The keys are up at the check-in, so the Find
    /// pill holds them at the press. After it the query is selected, so one letter typed next replaces it.
    func testKeepTypingOnSelectsTheQueryAfterACheckIn() throws {
        let app = ScreenKit.launch(width: 375)
        typeLightning(app)
        _ = ScreenKit.requireKeysUp(app)  // scope: the keys are up when the check-in is pressed

        ScreenKit.checkIn(app, PackageBulkUITests.bolt)

        XCTAssertTrue(ScreenKit.el(app, "package-row:" + PackageBulkUITests.a1).exists,
                      "scope: A1 left the list on the check-in of one line; its other two are unreceived")
        _ = ScreenKit.requireKeysUp(app)  // scope: the keys are still up before the letter is typed
        app.typeText("B")
        XCTAssertEqual(ScreenKit.el(app, FindPillID.field).value as? String, "B",
                       "the query was not selected: one letter typed after the check-in did not replace it")
    }

    /// Keep typing is off (turned off on Ledger). The keys are up at the check-in, so the Find pill holds them at the press, and
    /// the setting alone must stop the refocus. A refocus would select the query, so one letter typed next would replace it.
    /// The query stays unselected, so the letter is added to it.
    func testKeepTypingOffLeavesTheQueryUnselectedAfterACheckIn() throws {
        let app = ScreenKit.launch(width: 375)
        app.tabBars.buttons["Ledger"].tap()
        ScreenKit.tap(app, "ledger-keep-typing")
        app.tabBars.buttons["Packages"].tap()
        typeLightning(app)

        ScreenKit.checkIn(app, PackageBulkUITests.bolt)

        XCTAssertTrue(ScreenKit.el(app, "package-row:" + PackageBulkUITests.a1).exists,
                      "scope: A1 left the list on the check-in of one line; its other two are unreceived")
        _ = ScreenKit.requireKeysUp(app)  // scope: the keys are still up before the letter is typed
        app.typeText("B")
        XCTAssertEqual(ScreenKit.el(app, FindPillID.field).value as? String, "LightningB",
                       "the query was selected after a check-in with Keep typing off: the letter replaced it")
    }

    /// Keep typing is on, and Return put the keys away before the check-in. The Find pill held no keys at the press, so the
    /// check-in must leave the keyboard away.
    func testKeepTypingOnLeavesTheKeyboardAwayAfterReturnAndACheckIn() throws {
        let app = ScreenKit.launch(width: 375)
        typeLightningThenPutKeysAway(app)

        ScreenKit.checkIn(app, PackageBulkUITests.bolt)

        XCTAssertTrue(ScreenKit.el(app, "package-row:" + PackageBulkUITests.a1).exists,
                      "scope: A1 left the list on the check-in of one line; its other two are unreceived")
        // checkIn has waited for the line to read Undo, and the refocus rides the same press: the keys are read after it.
        XCTAssertFalse(app.keyboards.firstMatch.exists,
                       "the keys came back after a check-in made with them put away by Return")
    }

    // MARK: centring: the typed text against the icons (owner report, 2026-11-28 23:48 CST)
    //
    // The field is a text view at least 44 pt tall, with its text in the middle (FindPill.swift). A frame measure reads the
    // layout box, so the typed-ink cases read the drawn ink from the pill's own screenshot as well. The clear control is
    // the icon the cases read: it shows only with text, and its 44 pt slot is centred on the pill. The magnifier has no
    // element of its own.

    /// Packages on a phone window, at the default size or at the given accessibility size (a UIPreferredContentSizeCategoryName).
    func launchPackages(size: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-ManifestUITestSeed", "-ManifestUITestWidth", "375"]
        if let size { args += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchArguments = args
        app.launch()
        app.tabBars.buttons["Packages"].tap()
        return app
    }

    /// The luma of one pixel of an RGBA buffer that is `width` pixels wide.
    func luma(_ px: [UInt8], _ width: Int, x: Int, y: Int) -> Int {
        let i = (y * width + x) * 4
        return (299 * Int(px[i]) + 587 * Int(px[i + 1]) + 114 * Int(px[i + 2])) / 1000
    }

    /// The vertical centre of the typed text's drawn ink, in points from the pill's top edge, read from the pill's screenshot.
    /// Only the field's columns count, so the magnifier and the clear control are out. The top and bottom stroke rows (1 pt
    /// each) are out too. A pixel is ink when its luma differs from the field's background by more than 60 of 255, where the
    /// background is read 2 pt below the top edge, in the field's middle column. Nil when no ink shows.
    func inkCentreFromTop(of pill: XCUIElement, field: XCUIElement) -> CGFloat? {
        guard let cg = pill.screenshot().image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        let scale = CGFloat(w) / pill.frame.width
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        let x0 = Int(((field.frame.minX - pill.frame.minX) * scale).rounded(.up))
        let x1 = Int(((field.frame.maxX - pill.frame.minX) * scale).rounded(.down))
        let edge = Int((1.5 * scale).rounded(.up))
        let background = luma(px, w, x: (x0 + x1) / 2, y: Int((2 * scale).rounded()))
        var first: Int?, last: Int?
        for y in edge..<(h - edge) {
            for x in x0..<x1 where abs(luma(px, w, x: x, y: y) - background) > 60 {
                if first == nil { first = y }
                last = y
                break
            }
        }
        guard let top = first, let bottom = last else { return nil }
        return CGFloat(top + bottom) / 2 / scale
    }

    /// The field's frame is centred on the clear control at the default size. The frame is the layout box; the ink cases
    /// below read where the text is drawn.
    func testFieldFrameIsCentredOnTheClearControl() throws {
        let app = launchPackages()
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Urza")
        let clear = ScreenKit.el(app, FindPillID.clear)
        XCTAssertTrue(clear.waitForExistence(timeout: UIWait.hang), "scope: the clear control is missing while the field holds Urza")
        XCTAssertEqual(field.frame.midY, clear.frame.midY, accuracy: 1, "the field's frame is not centred on the clear control")
    }

    /// The typed text's drawn ink is centred on the clear control at the default size, within 3 pt. The text sits in the
    /// middle of the field's 44 pt height, so the ink and the clear control share one centre.
    func testTypedInkIsCentredOnTheClearControlAtDefaultSize() throws {
        try assertTypedInkIsCentred(launchPackages(), "at the default size")
    }

    /// The same ink reading at accessibility size XXXL, where the field holds one line (FindPill.swift). The same 3 pt bound.
    func testTypedInkIsCentredOnTheClearControlAtAccessibilitySize() throws {
        try assertTypedInkIsCentred(launchPackages(size: "UICTContentSizeCategoryAccessibilityXXXL"), "at accessibility size XXXL")
    }

    func assertTypedInkIsCentred(_ app: XCUIApplication, _ what: String) throws {
        let pill = ScreenKit.el(app, FindPillID.pill)
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(pill.waitForExistence(timeout: UIWait.hang), "scope: the find pill is missing \(what)")
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "scope: the find field is missing \(what)")
        field.tap()
        field.typeText("Urza")
        let clear = ScreenKit.el(app, FindPillID.clear)
        XCTAssertTrue(clear.waitForExistence(timeout: UIWait.hang), "scope: the clear control is missing \(what)")
        guard let ink = inkCentreFromTop(of: pill, field: field) else {
            XCTFail("the typed text draws no ink in the pill's screenshot \(what)")
            return
        }
        let icon = clear.frame.midY - pill.frame.minY
        XCTAssertEqual(ink, icon, accuracy: 3,
                       "the typed text's ink centre is \(String(format: "%.1f", ink)) pt from the pill's top, the clear control's centre \(String(format: "%.1f", icon)) pt \(what)")
    }

    // MARK: a typed search's first match with the keyboard up (debt search-match-under-keys)

    /// A query that matches one package, typed with the keys up, must leave that package's first line wholly above the pill
    /// and the keyboard, and hittable: the masthead above it must not push the match under them. Red before the list scrolls
    /// to the match: the card's first line sat under the pill.
    func testATypedSearchShowsItsFirstMatchAboveTheKeyboard() throws {
        let app = launchPackages()
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Urza")
        let keyboard = app.keyboards.firstMatch
        _ = ScreenKit.requireKeysUp(app)
        XCTAssertTrue(ScreenKit.el(app, "package-row:D1::Delta Cards").waitForExistence(timeout: UIWait.hang), "scope: the Urza match is missing")
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'checkin:'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: UIWait.hang), "scope: the match shows no line")
        // The list scrolls to the match one turn after the query lands.
        let above = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            line.frame.maxY <= ScreenKit.el(app, FindPillID.pill).frame.minY && line.frame.minY > 0
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [above], timeout: UIWait.hang), .completed,
                       "the first matching line is not above the find pill: line \(line.frame), pill \(ScreenKit.el(app, FindPillID.pill).frame)")
        XCTAssertLessThanOrEqual(line.frame.maxY, keyboard.frame.minY, "the keyboard covers the first matching line")
        XCTAssertTrue(line.isHittable, "the first matching line is not hittable with the keyboard up")
    }

    // MARK: the empty list's Clear search with the keyboard up (owner report, 2026-11-28 23:48 CST)

    /// A query that matches nothing draws the list's one sentence and its Clear search (package-clear), in the place the web
    /// gives it (src/app.jsx, under the sentence). With the keyboard up, that button must be hittable and wholly above the
    /// keyboard and above the pill, so the keyboard does not cover it. The keys must be up: a minimized keyboard fails the guard
    /// first (ScreenKit.requireKeysUp). It is red on the old pill with the keys up: the Clear search sat under the find pill
    /// (496.7 pt against 486 pt).
    func testEmptyListClearSearchIsAboveTheKeyboard() throws {
        let app = launchPackages()
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("zzz-no-such-card")
        let keyboard = app.keyboards.firstMatch
        _ = ScreenKit.requireKeysUp(app)
        let clear = ScreenKit.el(app, "package-clear")
        XCTAssertTrue(clear.waitForExistence(timeout: UIWait.hang), "scope: the empty list's Clear search is missing for a query no package holds")
        XCTAssertTrue(clear.isHittable, "the empty list's Clear search is not hittable with the keyboard up")
        XCTAssertLessThanOrEqual(clear.frame.maxY, keyboard.frame.minY, "the keyboard covers the empty list's Clear search")
        XCTAssertLessThanOrEqual(clear.frame.maxY, ScreenKit.el(app, FindPillID.pill).frame.minY,
                                 "the empty list's Clear search sits under the find pill")
        // The pill is drawn over the list (findPill), so its own field's keys must lift it: a pill left under them hides the field.
        XCTAssertLessThanOrEqual(ScreenKit.el(app, FindPillID.pill).frame.maxY, keyboard.frame.minY,
                                 "the keyboard covers the find pill while its own field holds the keys")
    }

    // MARK: a check-in a few points under the pill (debt test-scroll-steps-tap-under-slop)

    /// After Return the second package's check-in rests a few points under the Find pill. ScreenKit.checkIn must scroll it
    /// clear and check it in. A drag under the scroll view's slop is a tap, so it would toggle the line instead of scrolling.
    func testACheckInAFewPointsUnderThePillLandsAfterReturn() throws {
        let app = ScreenKit.launch(width: 375)
        XCTAssertTrue(ScreenKit.mount(app, "package-row:" + PackageBulkUITests.a1), "scope: A1 is not on the Packages list")
        let field = ScreenKit.el(app, FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: UIWait.hang), "the find field \(FindPillID.field) is missing")
        field.tap()
        field.typeText("Lightning")
        _ = ScreenKit.requireKeysUp(app)
        field.typeText(XCUIKeyboardKey.return.rawValue)
        ScreenKit.wait("exists == false", for: app.keyboards.firstMatch, "Return did not put the keys away")
        let button = ScreenKit.el(app, "checkin:" + PackageBulkUITests.bolt)
        XCTAssertTrue(button.waitForExistence(timeout: UIWait.hang), "scope: A1's check-in is missing")
        let pill = ScreenKit.el(app, FindPillID.pill)
        let buttonFrame = button.settledFrame(), pillFrame = pill.settledFrame()  // after the keys' own slide
        let overlap = buttonFrame.maxY - pillFrame.minY
        XCTAssertTrue(overlap > 0 && overlap < 10, "scope: the check-in \(buttonFrame) does not rest a few points under the pill \(pillFrame)")

        ScreenKit.checkIn(app, PackageBulkUITests.bolt)
    }

    // MARK: the scroll steps move the list by a few points (debt test-scroll-steps-tap-under-slop)
    //
    // A drag under the scroll view's slop is a tap on whatever lies at its start. Each case below needs the three scroll steps of
    // the test helpers (reveal's plain path, reveal(whole:) and ScreenKit.clearRoomForAsk) to move the list when they ask for a
    // few points. All three reach the list through dragUp, the one place that sets the least drag.

    /// The topmost check-in line on the Packages list: in view at launch, and a tap at the list's foot never moves it.
    private func topCheckInLine(_ app: XCUIApplication) -> XCUIElement {
        let line = app.descendants(matching: .button).matching(NSPredicate(format: "identifier BEGINSWITH 'checkin:'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: UIWait.hang), "scope: no check-in line is on the Packages list")
        return line
    }

    /// dragUp, which reveal(whole:)'s two directions and the other two steps use, scrolls the list when asked for 3 points.
    func testADragUpOfAFewPointsScrollsTheList() throws {
        let app = ScreenKit.launch(width: 375)
        let line = topCheckInLine(app)
        let before = line.settledFrame().minY  // after the launch's own motion
        app.dragUp(from: app.listBottom - 40, to: app.listBottom - 43, x: app.dragX)
        let after = line.settledFrame().minY
        XCTAssertLessThan(after, before - 1, "a drag up of 3 pt left the list where it was: \(before) to \(after)")
    }

    /// clearRoomForAsk with a shortfall of 4 pt: the control ends with its `room` clear above the Find pill.
    func testClearRoomForAnAskWithAFewPointsShortMovesTheList() throws {
        let app = ScreenKit.launch(width: 375)
        let line = topCheckInLine(app)
        let start = line.settledFrame()  // after the launch's own motion
        let id = line.identifier
        XCTAssertGreaterThan(app.listBottom, start.maxY + 8, "scope: the line is not wholly in view above the pill")
        let room = app.listBottom - start.maxY + 4
        ScreenKit.clearRoomForAsk(app, id, .button, room: room)
        let end = line.settledFrame().maxY
        XCTAssertLessThanOrEqual(end + room, app.listBottom,
                                 "the control ends at \(end) with \(room) pt wanted below it, and the pill starts at \(app.listBottom)")
    }
}
