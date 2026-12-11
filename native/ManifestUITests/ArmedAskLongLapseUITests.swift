// Each armed Clear and Remove Stamp ask stays up for its whole lapse under the UI tests' launch argument,
// -ManifestUITestAskLapseMs (ScreenKit.launch sets longAskLapseMs, 30 s). The app's ask lapse was a hardcoded 4 s, which a
// slow CI query outlasted. Each case here arms one ask, waits 6 s, and reads its confirm as a Button.
//
// Red on main: each ask still lapses at 4 s, so each case fails on its own message. With the app reading the argument, each
// passes. The 6 s is the elapsed time the case is about. The app's lapse is a real timer, so no synthetic clock reaches it.
//
// Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class ArmedAskLongLapseUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Six seconds: past the app's 4 s lapse, inside the 30 s the UI tests launch with.
    static func sixSeconds() {
        Thread.sleep(forTimeInterval: 6)
    }

    /// Packages Clear: one copy in, the first tap arms it, and six seconds on the ask is still on screen.
    func testPackagesClearAskStillArmedAfterSixSeconds() throws {
        let app = ScreenKit.launch()
        let gk = PackageBulkUITests.a1
        ScreenKit.checkIn(app, PackageBulkUITests.brain)
        ScreenKit.clearRoomForAsk(app, "bulk-clear:\(gk)", .button)
        ScreenKit.tap(app, "bulk-clear:\(gk)", .button)
        let confirm = ScreenKit.el(app, "bulk-clear-confirm:\(gk)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Packages Clear did not arm: its ask is not on screen after the first tap")
        Self.sixSeconds()
        XCTAssertTrue(confirm.exists, "the Packages Clear ask lapsed before 6 s: it lapses at the app's hardcoded 4 s, not at -ManifestUITestAskLapseMs")
    }

    /// Tally Clear: the Brainstorm row open with its copy in, the first tap arms Clear, and six seconds on the ask is still there.
    func testTallyClearAskStillArmedAfterSixSeconds() throws {
        let app = ScreenKit.launch(tab: "Tally")
        let name = "Brainstorm"
        ScreenKit.openTallyRow(app, name, copy: PackageBulkUITests.brainA)
        ScreenKit.checkIn(app, PackageBulkUITests.brainA, prefix: "tally-checkin:")
        app.reveal(ScreenKit.el(app, "tally-row:\(name)", .other), whole: true)
        let confirm = ScreenKit.el(app, "tally-bulk-clear-confirm:\(name)", .button)
        ScreenKit.tap(app, "tally-bulk-clear:\(name)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Tally Clear did not arm: its ask is not on screen after the first tap")
        Self.sixSeconds()
        XCTAssertTrue(confirm.exists, "the Tally Clear ask lapsed before 6 s: it lapses at the app's hardcoded 4 s, not at -ManifestUITestAskLapseMs")
    }

    /// Stamp Remove: a stamped card's editor open, the first tap on Remove Stamp arms it, and six seconds on the ask is still there.
    func testStampRemoveAskStillArmedAfterSixSeconds() throws {
        let app = ScreenKit.launch()
        let gk = PackageStampUITests.a1
        ScreenKit.stamp(app, gk, kind: "claim")
        app.reveal(ScreenKit.el(app, "stamp-band:\(gk)"), whole: true)
        ScreenKit.tap(app, "stamp-band:\(gk)", .button)
        XCTAssertTrue(ScreenKit.el(app, "stamp-editor:\(gk)", .other).waitForExistence(timeout: 5), "the band did not open the editor on \(gk)")
        let confirm = ScreenKit.el(app, "stamp-ask-confirm:\(gk)", .button)
        ScreenKit.clearRoomForAsk(app, "stamp-remove:\(gk)", .button)
        ScreenKit.tap(app, "stamp-remove:\(gk)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Stamp Remove did not arm: its ask is not on screen after the first tap")
        Self.sixSeconds()
        XCTAssertTrue(confirm.exists, "the stamp Remove ask lapsed before 6 s: it lapses at the app's hardcoded 4 s, not at -ManifestUITestAskLapseMs")
    }
}
