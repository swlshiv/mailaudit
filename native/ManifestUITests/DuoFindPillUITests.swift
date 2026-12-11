// The Find pill on the iPhone Duo's Packages page. Packages is one page on every posture (DuoSpread.spreads(.packages) is
// false), so the pill stays on that page. `.closed` is the folded Duo and `.flat` the open one (DuoPose). Each case returns
// when the window is not that pose (requirePose). Launch with -ManifestUITestSeed only (XCUIApplication.launchedOnSeed).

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
        _ = ScreenKit.requireKeysUp(app)
        let clear = app.element("package-clear")
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "scope: the empty list's Clear search is missing on the folded Duo")
        XCTAssertTrue(clear.isHittable, "the empty list's Clear search is not hittable with the keyboard up on the folded Duo")
        XCTAssertLessThanOrEqual(clear.frame.maxY, keyboard.frame.minY, "the keyboard covers the empty list's Clear search on the folded Duo")
        XCTAssertLessThanOrEqual(clear.frame.maxY, app.element(FindPillID.pill).frame.minY,
                                 "the empty list's Clear search sits under the find pill on the folded Duo")
    }

    /// The folded Duo: a query that matches one package leaves that package's first line wholly above the pill and the keyboard
    /// (debt search-match-under-keys), as the phone case in FindPillUITests checks.
    func testClosedDuoTypedSearchShowsItsFirstMatchAboveTheKeyboard() throws {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        openPackages(app)
        let field = app.element(FindPillID.field)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the find field \(FindPillID.field) is missing on the folded Duo's Packages")
        field.tap()
        field.typeText("Urza")
        let keyboard = ScreenKit.requireKeysUp(app)
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'checkin:'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 5), "scope: the Urza match shows no line on the folded Duo")
        // The list scrolls to the match one turn after the query lands.
        let above = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            line.frame.maxY <= app.element(FindPillID.pill).frame.minY && line.frame.minY > 0
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [above], timeout: 5), .completed,
                       "the first matching line is not above the find pill on the folded Duo: line \(line.frame), pill \(app.element(FindPillID.pill).frame)")
        XCTAssertLessThanOrEqual(line.frame.maxY, keyboard.minY, "the keyboard covers the first matching line on the folded Duo")
        XCTAssertTrue(line.isHittable, "the first matching line is not hittable with the keyboard up on the folded Duo")
    }

    /// Pose: flat. Packages is one page, so its merge notice sits in the list, above the rows, and the find row sits at the foot: at rest they
    /// share no area (native-reply-waits-generation, item 2). A guard: on 3dce0794 and a593ff25 the notice never floated on Packages.
    func testFlatDuoPackagesNoticeDoesNotOverlapTheFindRow() {
        let app = XCUIApplication.launchedOnSeed(extra: MergeNotice.flags(delayMs: 0))
        guard app.requirePose(.flat) else { return }
        openPackages(app)
        guard let notice = MergeNotice.landed(app, within: MergeNotice.slowWait) else {
            return XCTFail("the merge notice did not land on the open Duo's Packages")
        }
        let find = app.element("packages-find-row")
        XCTAssertTrue(find.waitForExistence(timeout: 5), "scope: packages-find-row is missing on the open Duo's Packages")
        MergeNotice.expectApart([
            (name: "merge notice", frame: notice.frame),
            (name: "find row", frame: find.frame),
        ])
    }
}
