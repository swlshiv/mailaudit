// Packages catches up when its tab comes back (decision three-views-share-one-switch).
//
// One smoke case: a Lightning Bolt copy checked in on Tally reads checked in on Packages once the tab comes back.
// The tab change calls catchUp (RootView.swift, the builder's change). Until then Packages keeps the counts it loaded.
//
// Red-first on a6c69d49 (the native parity audit merge): the last label check reads "Check in Lightning Bolt". Launch with -ManifestUITestSeed only,
// through ScreenKit.launch. Every key here is fake. The test reads no Keychain item.

import XCTest

@MainActor
final class PackagesCatchUpUITests: XCTestCase {
    static let bolt = "A1|0|pLightningBolt"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// The one way this class changes tab: waits for the tab-bar button, then taps it.
    func goTo(_ app: XCUIApplication, _ tab: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "the \(tab) tab is missing", file: file, line: line)
        button.tap()
    }

    func testPackagesShowsATallyCheckInWhenItsTabComesBack() {
        let app = ScreenKit.launch()
        ScreenKit.showEverything(app)  // Unreceived would drop the one-copy Bolt line once it is checked in
        XCTAssertTrue(ScreenKit.mount(app, "checkin:\(Self.bolt)"), "Packages shows no Lightning Bolt line")
        ScreenKit.wait("label == 'Check in Lightning Bolt'", for: ScreenKit.el(app, "checkin:\(Self.bolt)"),
                       "the Packages line did not start unchecked")

        goTo(app, "Tally")
        ScreenKit.openTallyRow(app, "Lightning Bolt", copy: Self.bolt)
        ScreenKit.checkIn(app, Self.bolt, prefix: "tally-checkin:")

        goTo(app, "Packages")
        XCTAssertTrue(ScreenKit.mount(app, "checkin:\(Self.bolt)"), "Packages lost its Lightning Bolt line on the tab change")
        ScreenKit.wait("label BEGINSWITH 'Undo check in'", for: ScreenKit.el(app, "checkin:\(Self.bolt)"),
                       "Packages still reads the Lightning Bolt line as unchecked after the Tally check-in")
    }
}
