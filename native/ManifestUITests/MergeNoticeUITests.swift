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
// The seeded ledger holds check-ins that the first GET does not carry, so a reply takes two requests: it lands
// about twice <ms> after launch. One launch hook is NEW in the product and not yet built: -ManifestUITestLedgerUnwritableAfterReply
// (a save that fails once the first reply is in). Its cases name it through MergeNotice.flags. The long-sentence case wraps the
// notice with the largest accessibility text (MergeNotice.largeText), which needs no hook.
//
// Every key here is fake. No request leaves the process.

import UIKit
import XCTest

/// The merge notice's identifiers, launch flags, waits and overlap check. One home for the phone cases here and for the open Duo's
/// cases (DuoSpreadUITests, DuoFindPillUITests).
enum MergeNotice {
    static let id = "merge-notice"
    static let dismissId = "merge-notice-dismiss"
    /// The height of a notice whose sentence fits on one line (MergeNoticeBar.shortHeight in the app).
    static let oneLineHeight: CGFloat = 72
    /// The stub's delay per request. A seeded launch makes two requests, so the reply lands about twice this after launch: long
    /// enough that a slow runner reads its rows first. Over the sync request timeout (SYNC_TIMEOUT_MS, 10 s in src/sync-rules.mjs), so
    /// `flags` also raises that timeout (-ManifestUITestSyncTimeoutMs, DEBUG, seeded runs): without it every request times out and no
    /// reply lands. The waits below are for the element, never for the clock.
    static let slowReplyMs = 20_000
    /// How long a wait for a notice that follows a slow reply runs.
    static let slowWait: TimeInterval = 60

    /// The launch flags of a reply that lands after `delayMs`. `unwritableAfterReply` makes the next save fail once the first reply is in
    /// (NEW hook -ManifestUITestLedgerUnwritableAfterReply, not yet built), so the check-in or Discard after it reports its error.
    static func flags(delayMs: Int, unwritableAfterReply: Bool = false) -> [String] {
        var out = ["-ManifestUITestSyncStats", String(delayMs)]
        if delayMs >= 9_000 { out += ["-ManifestUITestSyncTimeoutMs", String(delayMs + 20_000)] }  // a delay over the 10 s request timeout needs a longer one
        if unwritableAfterReply { out.append("-ManifestUITestLedgerUnwritableAfterReply") }
        return out
    }

    /// The launch flags that set the largest accessibility text, so the notice's sentence wraps. The value is the raw
    /// UIContentSizeCategory name, as the other cases in this folder pass it (FindPillUITests.swift, DuoHandUITests.swift).
    static let largeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// The notice on the app, or nil when it has not landed within `within` seconds.
    @MainActor static func landed(_ app: XCUIApplication, within: TimeInterval = 10) -> XCUIElement? {
        let notice = app.element(id)
        return notice.waitForExistence(timeout: within) ? notice : nil
    }

    /// Taps Dismiss on the notice, which must be on screen.
    @MainActor static func dismiss(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let control = app.descendants(matching: .button).matching(identifier: dismissId).firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 5), "\(dismissId) is missing", file: file, line: line)
        control.tap()
    }

    /// Whether two frames share more than the tolerance in both directions. Frames that only touch do not overlap.
    static func overlap(_ a: CGRect, _ b: CGRect) -> Bool {
        min(a.maxX, b.maxX) - max(a.minX, b.minX) > DuoMetrics.tolerance
            && min(a.maxY, b.maxY) - max(a.minY, b.minY) > DuoMetrics.tolerance
    }

    /// Each part has a frame that is on screen (an empty frame proves nothing), and no two parts overlap. The names say which meet.
    @MainActor static func expectApart(_ parts: [(name: String, frame: CGRect)], file: StaticString = #filePath, line: UInt = #line) {
        for part in parts {
            XCTAssertFalse(part.frame.isEmpty, "\(part.name) has an empty frame, so it proves nothing", file: file, line: line)
        }
        for (i, a) in parts.enumerated() {
            for b in parts.dropFirst(i + 1) where overlap(a.frame, b.frame) {
                XCTFail("\(a.name) \(a.frame) overlaps \(b.name) \(b.frame)", file: file, line: line)
            }
        }
    }
}

@MainActor
final class MergeNoticeUITests: XCTestCase {
    static let rowPrefix = "package-row:"
    static let tabs = ["Packages", "Tally", "Orphaned", "Ledger"]

    // MARK: helpers

    /// Launches on the seeded ledger. The app opens on Ledger, so a test that needs another tab opens it first.
    func launch(replyDelayMs: Int) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed", "-ManifestUITestWidth", "375"] + MergeNotice.flags(delayMs: replyDelayMs)
        app.launch()
        return app
    }

    func notice(_ app: XCUIApplication) -> XCUIElement {
        app.element(MergeNotice.id)
    }

    func openTab(_ app: XCUIApplication, _ title: String) {
        app.tabBars.buttons[title].tap()
    }

    /// The notice on the open tab, or a failed assertion that names it.
    func needNotice(_ app: XCUIApplication, on tab: String, within: TimeInterval = 10) throws -> XCUIElement {
        try XCTUnwrap(MergeNotice.landed(app, within: within), "\(MergeNotice.id) is missing on \(tab)")
    }

    /// The first package row on Packages, by its identifier prefix.
    func firstRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", Self.rowPrefix)).firstMatch
    }

    /// A row in view keeps its y when the notice lands (item 2; no-layout-shift-under-pointer). The list first moves `points` up,
    /// so the row read is not at the top. With `thenDismiss`, the row keeps its y again when Dismiss takes the notice away: Dismiss is
    /// brought into reach first, and the row is read once it is. The row is the topmost package row in view after that move.
    func checkARowKeepsItsY(scrolledBy points: CGFloat, thenDismiss: Bool) throws {
        let app = launch(replyDelayMs: MergeNotice.slowReplyMs)
        openTab(app, "Packages")
        XCTAssertTrue(firstRow(app).waitForExistence(timeout: 10), "a package row is missing on Packages")
        if points > 0 {
            app.dragUp(from: app.listBottom - 40, to: app.listBottom - 40 - points, x: app.dragX)
        }
        let top = app.listTop + 60, bottom = app.listBottom - 10
        let inView = app.elements(prefix: Self.rowPrefix).filter { $0.frame.minY > top && $0.frame.minY < bottom }  // a package card is about 410 pt tall: its top edge in view is the read
        guard let row = inView.min(by: { $0.frame.minY < $1.frame.minY }) else {
            let frames = app.elements(prefix: Self.rowPrefix).map { "\($0.identifier) \($0.frame)" }
            return XCTFail("no package row lies between \(top) and \(bottom) pt, so no row is in view to read; rows: \(frames)")
        }
        let id = row.identifier
        func rowY() -> CGFloat { app.element(id).frame.minY }

        XCTAssertFalse(notice(app).exists, "the reply is still held, so the notice has not landed when the row is read")
        let before = rowY()
        _ = try needNotice(app, on: "Packages", within: MergeNotice.slowWait)
        XCTAssertEqual(rowY(), before, accuracy: 0.5, "the row in view keeps its y when the notice lands")
        guard thenDismiss else { return }

        // Once the list has moved, the notice can stand above the view. Scroll back up a step at a time (a drag down) until Dismiss is in reach.
        let dismiss = app.descendants(matching: .button).matching(identifier: MergeNotice.dismissId).firstMatch
        var steps = 0
        while !app.isReachable(dismiss) && steps < 6 {
            app.dragUp(from: app.listTop + 150, to: app.listTop + 270, x: app.dragX)
            steps += 1
        }
        XCTAssertTrue(app.isReachable(dismiss), "Dismiss is not in reach after \(steps) steps back up, so the notice never came into view")
        let beforeDismiss = rowY()
        MergeNotice.dismiss(app)
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 5), "Dismiss did not remove the notice")
        XCTAssertTrue(app.element(id).exists, "the row left the screen when Dismiss ran, so its y cannot be read")
        XCTAssertEqual(rowY(), beforeDismiss, accuracy: 0.5, "the row in view moved when Dismiss took the notice away")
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
        MergeNotice.dismiss(app)
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 5), "Dismiss removes the notice on Packages")
        openTab(app, "Ledger")
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 2), "the dismissed notice does not come back on Ledger")
    }

    // A row in view keeps its y when the notice lands, with the list at the top. The reply comes after a slow stub, so the
    // row is read before the notice exists, and the wait for the notice is for the element, not for the clock. The app opens
    // on Ledger, so the test opens Packages first.
    func testARowInViewKeepsItsYWhenTheNoticeLands() throws {
        try checkARowKeepsItsY(scrolledBy: 0, thenDismiss: false)
    }

    // A row in view keeps its y when the notice lands below a list scrolled 120 pt, and when Dismiss takes it away (debt
    // merge-notice-rows-unpinned-mid-list). Extends testARowInViewKeepsItsYWhenTheNoticeLands (P12): the same check, with the
    // list moved first and a Dismiss. The step is one scroll, not the list's end, so the notice comes back into reach for Dismiss.
    func testAMidListRowKeepsItsYWhenTheNoticeLandsAndIsDismissed() throws {
        try checkARowKeepsItsY(scrolledBy: 120, thenDismiss: true)
    }
}
