// Card in Hand on the stacked iPhone Duo: the laptop pose (decision duo-card-in-hand, round 2 item 28 a; mockup
// pose 7 of docs/design/duo-card-in-hand on origin/archive/design/duo-round2).
// Hinge half (90 degrees), orientation landscape-left: the fold runs across the window, so the pages stack. (Measured on
// iPhone Duo, 2026-12-10: orient portrait at half gives the flat window, 951 x 669.) The answer page
// (hand-answer) is on top, the query page (hand-query) below, and the system tab bar sits at the bottom of the screen.
//
// How the pose is set. duo-ui.yml runs this class in its own pass, after the closed pass. The `stacked pose` step runs
// `scripts/ci-sim.sh pose stacked` (hinge half, then hinge orient landscape-left), and `make ui-duo-stacked` runs only this class.
// Locally: `~/.local/bin/hinge half`, then `~/.local/bin/hinge orient landscape-left`, then run only this class.
// Each test checks the window size first (DuoPose.stacked, 669 x 951 pt) and fails on another pose. It never skips.
//
// The large read-only top page of pose 7 is not built, and no test here pins it. The Tally and Orphaned tabs stay one
// page when stacked; those two tests pin that, so a wider spread would fail them.
//
// What the tests expect of the app:
//   system tab bar    the Packages, Tally and Orphaned buttons sit in the system bar at the bottom. duo-tab-bar is absent.
//   hand-open         shows on the Packages page in this pose (today it shows only side by side). A tap opens Card in Hand.
//   hand-answer       the answer page, the top page of the stacked pages.
//   hand-query        the query field, on the bottom page.
//   tally-row:<name>  Tally keeps one page: the row spans the window. tally-detail-title, the right page's heading, is absent.
//   envelope:<id>      Orphaned keeps one page: the envelope card spans the window. orphaned-detail-title is absent.
//                       The list cell orphaned-cell:<id> exists only on the two-page spread, never when stacked.
//
// Every key here is fake. Launch with -ManifestUITestSeed only (XCUIApplication.launchedOnSeed). Do not pass
// -ManifestUITestWidth: it frames the root to 375 pt.

import XCTest

@MainActor
final class DuoStackedUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false  // a missing control ends the test, so no later tap lands on nothing
    }

    override func tearDown() {
        let name = self.name
        MainActor.assumeIsolated { DuoShot.keep(name: name) }
        super.tearDown()
    }

    /// Pose: stacked (laptop, 669 x 951 pt). Packages opens Card in Hand over the stacked pages: the answer page on top,
    /// the query field below, and the system tab bar at the bottom of the screen under both.
    func testStackedCardInHandAnswerOnTopQueryBelowSystemBar() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.stacked) else { return }

        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the system tab bar is missing in the stacked pose")
        XCTAssertFalse(app.duoBar.exists, "the custom duo-tab-bar shows in the stacked pose; the system bar belongs at the bottom")
        openStackedCardInHand(app)

        expectStacked(app.element("hand-answer"), on: .top, in: app, "the answer page of Card in Hand")
        expectStacked(app.element("hand-query"), on: .bottom, in: app, "the query field of Card in Hand")
        keepShot(app, "stacked-card-in-hand")
        let win = app.window.frame
        XCTAssertGreaterThan(bar.frame.minY, win.midY + DuoMetrics.foldMargin - DuoMetrics.tolerance,
                             "the system tab bar sits above the fold, not at the bottom: \(bar.frame)")
    }

    /// Pose: stacked. Tally keeps one page: a row spans the window, and no right page of the spread shows.
    func testStackedTallyStaysOnePage() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.stacked) else { return }

        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the system tab bar is missing in the stacked pose")
        let tally = bar.buttons["Tally"]
        XCTAssertTrue(tally.waitForExistence(timeout: 5), "the Tally button is missing from the system tab bar")
        tally.tap()

        let row = app.element("tally-row:Lightning Bolt")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the Tally row Lightning Bolt is missing")
        let win = app.window.frame
        XCTAssertGreaterThan(row.frame.width, win.width * 0.9, "the Tally row is not full width, so Tally is not one page: \(row.frame)")
        XCTAssertFalse(app.element("tally-detail-title").exists, "a second Tally page shows when stacked; Tally stays one page")
    }

    /// Pose: stacked. Orphaned keeps one page: an envelope card spans the window, and no right page of the spread shows.
    func testStackedOrphanedStaysOnePage() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.stacked) else { return }

        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the system tab bar is missing in the stacked pose")
        let orphaned = bar.buttons["Orphaned"]
        XCTAssertTrue(orphaned.waitForExistence(timeout: 5), "the Orphaned button is missing from the system tab bar")
        orphaned.tap()
        app.recordEnvelope([("urza", "Urza's Saga")])  // the seed holds no orphaned envelopes; record one, as DuoSpreadUITests does

        let card = app.firstElement(prefix: "envelope:")
        XCTAssertTrue(card.waitForExistence(timeout: 5), "no Orphaned envelope card shows in the stacked pose")
        let win = app.window.frame
        XCTAssertGreaterThan(card.frame.width, win.width * 0.9, "the Orphaned envelope card is not full width, so Orphaned is not one page: \(card.frame)")
        XCTAssertFalse(app.element("orphaned-detail-title").exists, "a second Orphaned page shows when stacked; Orphaned stays one page")
    }

    /// Taps Packages in the system tab bar, then hand-open, so Card in Hand opens over the stacked pages. The caller checks the bar first.
    private func openStackedCardInHand(_ app: XCUIApplication) {
        let packages = app.tabBars.firstMatch.buttons["Packages"]
        XCTAssertTrue(packages.waitForExistence(timeout: 5), "the Packages button is missing from the system tab bar")
        packages.tap()

        let opener = app.element("hand-open")
        XCTAssertTrue(opener.waitForExistence(timeout: 5), "hand-open is missing in the stacked pose, so Card in Hand cannot open over the stacked pages")
        opener.tap()
    }
}
