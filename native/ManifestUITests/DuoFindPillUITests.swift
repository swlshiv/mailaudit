// The Find pill on the iPhone Duo's Packages page (lane duo-find: the Packages cases of PR 387's DuoFindPillUITests,
// ported onto main). Packages is one page on every posture (DuoSpread.spreads(.packages) is false), so the pill stays on
// that page. `.closed` is the folded Duo and `.flat` the open one (DuoPose on main). Each case returns when the window is
// not that pose (requirePose). Launch with -ManifestUITestSeed only (XCUIApplication.launchedOnSeed).
// Compile-checked only on this lane: no simulator is booted here. The run is owed to the Mac's one short check per batch.

import ManifestKit
import XCTest

@MainActor
final class DuoFindPillUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Opens Packages on the Duo: the custom bar when the Duo draws one, else the system tab bar.
    func openPackages(_ app: XCUIApplication) {
        let bar = app.duoBar.exists ? app.duoBar : app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "scope: no tab bar is on the Duo")
        bar.buttons["Packages"].tap()
    }

    /// The folded Duo's Packages page draws the pill inside the window, with its field.
    func testClosedDuoPackagesShowsThePill() throws {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        openPackages(app)
        let pill = app.element(FindPillID.pill)
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "the find pill \(FindPillID.pill) is missing on the folded Duo's Packages")
        XCTAssertTrue(app.window.frame.contains(pill.frame), "the find pill is drawn outside the folded Duo's window: \(pill.frame)")
        XCTAssertTrue(app.element(FindPillID.field).exists, "the find field \(FindPillID.field) is missing on the folded Duo's Packages")
    }

    /// On the open Duo, the Packages page keeps the pill while a search runs, and the search narrows its rows to one.
    func testFlatDuoPackagesKeepsThePillWhileSearching() throws {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.flat) else { return }
        openPackages(app)
        let pill = app.element(FindPillID.pill)
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "the find pill \(FindPillID.pill) is missing on the open Duo's Packages")
        let field = app.element(FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing on the open Duo")
        field.tap()
        field.typeText("Urza")
        XCTAssertTrue(app.element(FindPillID.pill).exists, "the find pill left the open Duo's Packages page after a search")
        XCTAssertEqual(app.elements(prefix: "package-row:").count, 1, "a search for Urza leaves other than one package on the open Duo")
    }

    /// The folded Duo: a query that matches nothing draws the empty list's Clear search (package-clear), hittable and wholly
    /// above the keyboard and above the pill, as the phone case in FindPillUITests checks (owner report, 2026-11-28 23:48 CST).
    func testClosedDuoEmptyListClearSearchIsAboveTheKeyboard() throws {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        openPackages(app)
        let field = app.element(FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing on the folded Duo's Packages")
        field.tap()
        field.typeText("zzz-no-such-card")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "scope: the keyboard did not open on the folded Duo")
        let clear = app.element("package-clear")
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "scope: the empty list's Clear search is missing on the folded Duo")
        XCTAssertTrue(clear.isHittable, "the empty list's Clear search is not hittable with the keyboard up on the folded Duo")
        XCTAssertLessThanOrEqual(clear.frame.maxY, keyboard.frame.minY, "the keyboard covers the empty list's Clear search on the folded Duo")
        XCTAssertLessThanOrEqual(clear.frame.maxY, app.element(FindPillID.pill).frame.minY,
                                 "the empty list's Clear search sits under the find pill on the folded Duo")
    }
}
