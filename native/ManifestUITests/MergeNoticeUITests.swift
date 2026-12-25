// Merge notice UI tests (docs/design/native-merge-notice-notes.md items 1, 2, 4 and 5; decision
// `native-reply-waits-generation`).
//
// Not run where written: the lane that wrote them boots no simulator. They run by hand on the Mac through
// `make ui-test` (debt `native-ui-tests-not-in-ci`: no CI job runs them).
//
// Launch argument -ManifestUITestSyncStats <ms> (Debug only; ManifestApp.swift) starts the app on the stub in
// native/Manifest/UITestSyncStub.swift. Every request gets 200 after <ms> milliseconds, a GET included: a GET
// answers with the ledger the app started with, and a POST with the ledger it was sent. Each reply carries rev 8
// and the stats of one check-in added and one removed. The client adopts that reply, and the notice is
// mergeSummary of those stats. The real path runs from there.
//   The notice is one element with the identifier "merge-notice". It shows on Packages, Tally, Orphaned and
//   Ledger. Its Dismiss control is a button with the identifier "merge-notice-dismiss".
//   With no notice, neither element exists. No test reads the wording of the sentence.
//
// Every key here is fake. No request leaves the process.

import UIKit
import XCTest

@MainActor
final class MergeNoticeUITests: XCTestCase {
    static let noticeId = "merge-notice"
    static let dismissId = "merge-notice-dismiss"
    static let rowPrefix = "package-row:"
    static let tabs = ["Packages", "Tally", "Orphaned", "Ledger"]

    // MARK: helpers

    /// Launches on the seeded ledger. The app opens on Ledger, so a test that needs another tab opens it first.
    func launch(replyDelayMs: Int) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed", "-ManifestUITestWidth", "375",
                               "-ManifestUITestSyncStats", String(replyDelayMs)]
        app.launch()
        return app
    }

    func notice(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: Self.noticeId).firstMatch
    }

    func openTab(_ app: XCUIApplication, _ title: String) {
        app.tabBars.buttons[title].tap()
    }

    /// The notice on the open tab, or a failed assertion that names it.
    func needNotice(_ app: XCUIApplication, on tab: String) throws -> XCUIElement {
        let el = notice(app)
        return try XCTUnwrap(el.waitForExistence(timeout: 10) ? el : nil, "\(Self.noticeId) is missing on \(tab)")
    }

    /// The first package row on Packages, by its identifier prefix.
    func firstRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", Self.rowPrefix)).firstMatch
    }

    // MARK: the cases

    // The reply lands at launch, and the notice shows on each working tab and on Ledger (item 5).
    func testTheNoticeShowsOnEveryTabIncludingLedger() throws {
        let app = launch(replyDelayMs: 0)
        for tab in Self.tabs {
            openTab(app, tab)
            _ = try needNotice(app, on: tab)
        }
    }

    // Dismiss clears the client's notice, so it does not come back on another tab (item 4). The app opens on
    // Ledger, so the test opens Packages first.
    func testDismissRemovesTheNotice() throws {
        let app = launch(replyDelayMs: 0)
        openTab(app, "Packages")
        _ = try needNotice(app, on: "Packages")
        let dismiss = app.descendants(matching: .button).matching(identifier: Self.dismissId).firstMatch
        let control = try XCTUnwrap(dismiss.waitForExistence(timeout: 5) ? dismiss : nil,
                                    "\(Self.dismissId) is missing on Packages")
        control.tap()
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 5), "Dismiss removes the notice on Packages")
        openTab(app, "Ledger")
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 2), "the dismissed notice does not come back on Ledger")
    }

    // A row in view keeps its y when the notice lands (item 2; no-layout-shift-under-pointer). The stub answers
    // each request 4 seconds late, so the row is read before the notice exists and again after it lands. The app
    // opens on Ledger, so the test opens Packages first.
    func testARowInViewKeepsItsYWhenTheNoticeLands() throws {
        let app = launch(replyDelayMs: 4000)
        openTab(app, "Packages")
        let row = firstRow(app)
        _ = try XCTUnwrap(row.waitForExistence(timeout: 10) ? row : nil, "a package row is missing on Packages")
        XCTAssertFalse(notice(app).exists, "the reply is still held, so the notice has not landed when the row is read")
        let before = row.frame.minY
        _ = try needNotice(app, on: "Packages")
        XCTAssertEqual(row.frame.minY, before, accuracy: 0.5, "the row in view keeps its y when the notice lands")
    }
}
