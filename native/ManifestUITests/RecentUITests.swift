// The Recent cell and panel on the Ledger tab (recent-checks-can-be-undone): what needs the screen. The rows, words and
// inverses are pinned in ManifestKitTests (RecentModelTests). Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class RecentUITests: XCTestCase {
    private static let bolt = "A1|0|pLightningBolt"
    /// The package of ledger-long-seller.json with a seller name far longer than its row.
    private static let longSellerGk = "L1::Fictional Mega Cards Emporium and Trading Post of the Northern Realm Holdings Limited Incorporated"

    func testACheckInIsUndoneFromTheRecentPanel() {
        undoFromTheRecentPanel(width: 375, name: "375")
    }

    // Pictures for the design verdict, read from the CI run's artifacts.

    func testRecentPanelPicturesAtDeviceWidth() {
        undoFromTheRecentPanel(width: nil, name: "device")
    }

    func testRecentPanelPicturesAt320Points() {
        undoFromTheRecentPanel(width: 320, name: "320")
    }

    /// The row of a stamp takes the seller as its subject, the one-line text a card name takes. No bundled fixture has a
    /// long card name, so this stands in for one.
    func testARecentRowWithALongSubject() {
        let app = ScreenKit.launch(seed: "ledger-long-seller.json")
        ScreenKit.stamp(app, Self.longSellerGk, kind: "refunded")

        app.tabBars.buttons["Ledger"].tap()
        ScreenKit.tap(app, "recent", .button)
        XCTAssertTrue(ScreenKit.el(app, "recent-undo", .button).waitForExistence(timeout: 5), "the open panel has no Undo")
        ScreenKit.attach(app, "recent-row-long-subject", to: self)
    }

    /// Checks a line in, undoes it from the panel and shuts the panel, with a picture of each state named after `name`.
    private func undoFromTheRecentPanel(width: Int?, name: String) {
        let app = ScreenKit.launch(width: width)
        XCTAssertTrue(ScreenKit.mount(app, "checkin:" + Self.bolt, .button), "the line to check in does not come up on Packages")
        ScreenKit.checkIn(app, Self.bolt)

        app.tabBars.buttons["Ledger"].tap()
        let value = ScreenKit.el(app, "recent-value")
        XCTAssertTrue(value.waitForExistence(timeout: 5), "the Recent cell is missing after a check-in")
        ScreenKit.wait("label == 'Undo a tap'", for: value, "the Recent cell does not read Undo a tap")
        ScreenKit.attach(app, "recent-\(name)-cell-closed", to: self)
        ScreenKit.tap(app, "recent", .button)
        let undo = ScreenKit.el(app, "recent-undo", .button)
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "the open panel has no Undo")
        ScreenKit.attach(app, "recent-\(name)-panel-open", to: self)

        ScreenKit.tap(app, "recent-undo", .button)

        XCTAssertTrue(ScreenKit.el(app, "recent-end").waitForExistence(timeout: 5), "the undone row shows no end state")
        ScreenKit.attach(app, "recent-\(name)-row-undone", to: self)
        ScreenKit.tap(app, "recent", .button)
        ScreenKit.wait("label == 'Nothing to undo'", for: value, "the shut Recent cell does not read Nothing to undo")
        ScreenKit.attach(app, "recent-\(name)-cell-nothing-to-undo", to: self)
        app.tabBars.buttons["Packages"].tap()
        let line = ScreenKit.el(app, "checkin:" + Self.bolt, .button)
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the line is not listed on Packages")
        ScreenKit.wait("NOT (label BEGINSWITH 'Undo check in')", for: line, "the line is still checked in")
    }
}
