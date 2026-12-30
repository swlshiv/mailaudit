// The Recent cell and panel on the Ledger tab (recent-checks-can-be-undone): what needs the screen. The rows, words and
// inverses are pinned in ManifestKitTests (RecentModelTests). Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class RecentUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private static let bolt = "A1|0|pLightningBolt"

    func testACheckInIsUndoneFromTheRecentPanel() {
        let app = ScreenKit.launch()
        ScreenKit.checkIn(app, Self.bolt)

        app.tabBars.buttons["Ledger"].tap()
        let value = ScreenKit.el(app, "recent-value")
        XCTAssertTrue(value.waitForExistence(timeout: UIWait.hang), "the Recent cell is missing after a check-in")
        ScreenKit.wait("label == 'Undo a tap'", for: value, "the Recent cell does not read Undo a tap")
        ScreenKit.attach(app, "recent-cell-closed", to: self)
        ScreenKit.tap(app, "recent", .button)
        let undo = ScreenKit.el(app, "recent-undo", .button)
        XCTAssertTrue(undo.waitForExistence(timeout: UIWait.hang), "the open panel has no Undo")
        ScreenKit.attach(app, "recent-panel-open", to: self)

        ScreenKit.tap(app, "recent-undo", .button)

        XCTAssertTrue(ScreenKit.el(app, "recent-end").waitForExistence(timeout: UIWait.hang), "the undone row shows no end state")
        ScreenKit.attach(app, "recent-row-undone", to: self)
        app.tabBars.buttons["Packages"].tap()
        let line = ScreenKit.el(app, "checkin:" + Self.bolt, .button)
        XCTAssertTrue(line.waitForExistence(timeout: UIWait.hang), "the line is not listed on Packages")
        ScreenKit.wait("NOT (label BEGINSWITH 'Undo check in')", for: line, "the line is still checked in")
    }
}
