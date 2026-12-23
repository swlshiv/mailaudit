// The Recent cell and panel on the iPhone Duo, pictured for a design review (recent-checks-can-be-undone). Each case
// also records the frames of the first UNDO and of the tab bar as the panel opens, and asserts nothing about how they
// lie: the figures go to the owner. Poses, and how to set them: DuoWindowSupport.swift.
//
// Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class DuoRecentUITests: XCTestCase {
    private static let bolt = "A1|0|pLightningBolt"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false  // a missing part ends the test, so no later tap lands on nothing
    }

    override func tearDown() {
        let name = self.name
        MainActor.assumeIsolated { DuoShot.keep(name: name) }
        super.tearDown()
    }

    /// Pose: flat (open Duo, window 951 x 669 pt).
    func testFlatRecentPicturesAndFrames() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.flat) else { return }
        pictureRecent(app, bar: app.duoBar, pose: "flat")
    }

    /// Pose: closed (outer screen, window 466 x 678 pt).
    func testClosedRecentPicturesAndFrames() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        pictureRecent(app, bar: app.tabBars.firstMatch, pose: "closed")
    }

    private func pictureRecent(_ app: XCUIApplication, bar: XCUIElement, pose: String) {
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "no tab bar")
        bar.buttons["Packages"].tap()
        XCTAssertTrue(ScreenKit.mount(app, "checkin:" + Self.bolt, .button), "the line to check in does not come up on Packages")
        ScreenKit.checkIn(app, Self.bolt)

        bar.buttons["Ledger"].tap()
        let value = app.element("recent-value")
        XCTAssertTrue(value.waitForExistence(timeout: 5), "the Recent cell is missing after a check-in")
        ScreenKit.wait("label == 'Undo a tap'", for: value, "the Recent cell does not read Undo a tap")
        ScreenKit.attach(app, "recent-duo-\(pose)-cell-closed", to: self, window: true)
        ScreenKit.tap(app, "recent", .button)
        let undo = ScreenKit.el(app, "recent-undo", .button)
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "the open panel has no Undo")

        // Read before any scroll toward UNDO, so the figures show where the panel opens.
        let figures = "\(pose): first UNDO \(undo.settledFrame()), tab bar \(bar.frame), window \(app.window.frame)"
        print("DUO-RECENT \(figures)")
        let text = XCTAttachment(string: figures)
        text.name = "recent-duo-\(pose)-frames"
        text.lifetime = .keepAlways
        add(text)
        ScreenKit.attach(app, "recent-duo-\(pose)-panel-open", to: self, window: true)

        // UNDO is as high as its row, so a whole reveal clears the row too. It drags in window space: a swipe on the app
        // lands on the outer display.
        app.reveal(undo, whole: true)
        ScreenKit.attach(app, "recent-duo-\(pose)-row-clear", to: self, window: true)
        ScreenKit.tap(app, "recent-undo", .button)
        XCTAssertTrue(app.element("recent-end").waitForExistence(timeout: 5), "the undone row shows no end state")
        ScreenKit.attach(app, "recent-duo-\(pose)-row-undone", to: self, window: true)
        ScreenKit.tap(app, "recent", .button)
        ScreenKit.wait("label == 'Nothing to undo'", for: value, "the shut Recent cell does not read Nothing to undo")
        ScreenKit.attach(app, "recent-duo-\(pose)-cell-nothing-to-undo", to: self, window: true)
    }
}
