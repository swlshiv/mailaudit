// Each armed Clear, Remove Stamp and Discard ask runs under the lapse of the UI tests' launch argument, -ManifestUITestAskLapseMs
// (ScreenKit.launch sets longAskLapseMs), not the app's own 4 s, which a slow CI query outlasted. Each case here arms
// one ask and reads the lapse it shows (ask-lapse, in ms), so no case waits a lapse out.
//
// Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class ArmedAskLongLapseUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// The lapse the armed ask on screen runs under is the launched one.
    static func expectLongLapse(_ app: XCUIApplication, _ ask: String, file: StaticString = #filePath, line: UInt = #line) {
        let lapse = ScreenKit.el(app, "ask-lapse")
        XCTAssertTrue(lapse.waitForExistence(timeout: UIWait.hang), "the \(ask) ask shows no lapse value (ask-lapse)", file: file, line: line)
        let want = String(ScreenKit.longAskLapseMs)
        XCTAssertEqual(lapse.value as? String, want, "the \(ask) ask does not run under -ManifestUITestAskLapseMs: its lapse in ms is not \(want)", file: file, line: line)
    }

    /// Packages Clear: one copy in, the first tap arms it under the long lapse.
    func testPackagesClearAskArmsUnderTheLaunchedLapse() throws {
        let app = ScreenKit.launch()
        let gk = PackageBulkUITests.a1
        ScreenKit.checkIn(app, PackageBulkUITests.brain)
        ScreenKit.clearRoomForAsk(app, "bulk-clear:\(gk)", .button)
        ScreenKit.tap(app, "bulk-clear:\(gk)", .button)
        let confirm = ScreenKit.el(app, "bulk-clear-confirm:\(gk)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: UIWait.hang), "Packages Clear did not arm: its ask is not on screen after the first tap")
        Self.expectLongLapse(app, "Packages Clear")
    }

    /// Tally Clear: the Brainstorm row open with its copy in, the first tap arms Clear under the long lapse.
    func testTallyClearAskArmsUnderTheLaunchedLapse() throws {
        let app = ScreenKit.launch(tab: "Tally")
        let name = "Brainstorm"
        ScreenKit.openTallyRow(app, name, copy: PackageBulkUITests.brainA)
        ScreenKit.checkIn(app, PackageBulkUITests.brainA, prefix: "tally-checkin:")
        app.reveal(ScreenKit.el(app, "tally-row:\(name)", .other), whole: true)
        let confirm = ScreenKit.el(app, "tally-bulk-clear-confirm:\(name)", .button)
        ScreenKit.tap(app, "tally-bulk-clear:\(name)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: UIWait.hang), "Tally Clear did not arm: its ask is not on screen after the first tap")
        Self.expectLongLapse(app, "Tally Clear")
    }

    /// Stamp Remove: a stamped card's editor open, the first tap on Remove Stamp arms it under the long lapse.
    func testStampRemoveAskArmsUnderTheLaunchedLapse() throws {
        let app = ScreenKit.launch()
        let gk = PackageStampUITests.a1
        ScreenKit.stamp(app, gk, kind: "claim")
        app.reveal(ScreenKit.el(app, "stamp-band:\(gk)"), whole: true)
        ScreenKit.tap(app, "stamp-band:\(gk)", .button)
        XCTAssertTrue(ScreenKit.el(app, "stamp-editor:\(gk)", .other).waitForExistence(timeout: UIWait.hang), "the band did not open the editor on \(gk)")
        let confirm = ScreenKit.el(app, "stamp-ask-confirm:\(gk)", .button)
        ScreenKit.clearRoomForAsk(app, "stamp-remove:\(gk)", .button)
        ScreenKit.tap(app, "stamp-remove:\(gk)", .button)
        XCTAssertTrue(confirm.waitForExistence(timeout: UIWait.hang), "Stamp Remove did not arm: its ask is not on screen after the first tap")
        Self.expectLongLapse(app, "stamp Remove")
    }

    /// Orphaned Discard: one envelope recorded, the first tap on its Discard arms it under the long lapse.
    func testOrphanedDiscardAskArmsUnderTheLaunchedLapse() throws {
        let app = ScreenKit.launch(tab: "Orphaned")
        XCTAssertTrue(ScreenKit.el(app, "orphaned-record", .button).waitForExistence(timeout: UIWait.hang), "the Orphaned view has no Record control")
        app.recordEnvelope([("urza", "Urza's Saga")])
        let discard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "discard:")).firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: UIWait.hang), "the recorded envelope's card has no Discard (discard:<id>)")
        if !app.isReachable(discard) { app.reveal(discard) }
        discard.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tap Again to Discard")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UIWait.hang), "Orphaned Discard did not arm: its ask is not on screen after the first tap")
        Self.expectLongLapse(app, "Orphaned Discard")
    }
}
