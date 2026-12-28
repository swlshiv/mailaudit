// Duo shell UI tests (duo-spine-shell, decision duo-card-in-hand, round 2 items 23 and 24, mockup poses 9 and 11).
//
// How to run. Flat and closed need different hinge poses, so each pose gets its own run. Set the pose first with
// `~/.local/bin/hinge open` (flat) or `~/.local/bin/hinge close` (closed), then run only that pose's tests:
//   xcodebuild test -project native/Manifest.xcodeproj -scheme Manifest -destination 'platform=iOS Simulator,id=<Duo UDID>' \
//     -only-testing:ManifestUITests/DuoShellUITests/testFlatBarUnderRightPage   (and the other testFlat... cases)
//   xcodebuild test ... -only-testing:ManifestUITests/DuoShellUITests/testClosedKeepsSystemBar
// `sim-test` cannot target the Duo (record one-simulator-per-mac), so call `xcodebuild test` with the Duo's destination.
// Each test names its pose and fails when the window is another size (DuoWindowSupport.swift). It never skips.
//
// What the tests expect of the app:
//   Custom tab bar, open Duo: one view with the identifier "duo-tab-bar". Its buttons carry the tab titles
//     Ledger, Orphaned, Tally and Packages, and the active tab's button has the selected trait. It sits under the
//     right page, clear of the fold, 76 pt high at most. It is the only navigation, as the system bar is hidden.
//   Ledger, open Duo: the Ledger page keeps the full width. Ledger has no running head (the masthead shows on Packages
//     only), so the test reads the Backup row ("backup"), which every Ledger page draws.
//   Tally, open Duo: the tab shows its rows (tally-row:Lightning Bolt, the anchor TallyUITests uses).
//   Full-width lists, open Duo: Packages and Ledger scroll under the custom bar's strip, so each keeps room for it. Scrolled to
//     its end, the last row (and its controls) ends at or above the bar's top edge, wherever it overlaps the bar sideways.
//     The Packages rows are package-row:<gk> with checkin:<key> controls. The last Ledger row is "reset".
//   System tab bar: on the open Duo it is absent or not hittable. On the closed Duo it shows the four tab titles.
//   Custom tab bar, closed Duo: absent.
//
// Every key here is fake. Launch with -ManifestUITestSeed only. Do not pass -ManifestUITestWidth: it frames the root to 375 pt.

import XCTest

@MainActor
final class DuoShellUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    static let tabTitles = ["Ledger", "Orphaned", "Tally", "Packages"]
    // The numbers live in DuoMetrics (DuoWindowSupport.swift), shared with the other Duo UI tests.
    static let tolerance = DuoMetrics.tolerance
    static let foldMargin = DuoMetrics.foldMargin
    static let barHeight = DuoMetrics.barHeight
    static let bottomAllowance = DuoMetrics.bottomAllowance
    /// A list that is still moving after this many drags is not at an end (the seeded Packages list needs about five).
    static let maxDrags = 10

    func launch() -> XCUIApplication { .launchedOnSeed() }

    override func tearDown() {
        let name = self.name
        MainActor.assumeIsolated { DuoShot.keep(name: name) }
        super.tearDown()
    }

    func customBar(_ app: XCUIApplication) -> XCUIElement { app.duoBar }

    func element(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.byID(id) }

    // MARK: open Duo, pose flat

    /// Pose: flat (open Duo, window 951 x 669 pt). The custom bar sits under the right page, not across the fold.
    func testFlatBarUnderRightPage() {
        let app = launch()
        guard app.requirePose(.flat) else { return }

        let bar = customBar(app)
        XCTAssertTrue(bar.waitForExistence(timeout: UIWait.hang), "the custom tab bar duo-tab-bar is missing on the open Duo")
        for title in Self.tabTitles {
            XCTAssertTrue(bar.buttons[title].exists, "the custom tab bar has no \(title) button")
        }

        let win = app.window.frame
        let f = bar.frame
        XCTAssertGreaterThanOrEqual(f.minX, win.midX + Self.foldMargin - Self.tolerance, "the bar starts inside or left of the fold strip: it must sit under the right page")
        XCTAssertLessThanOrEqual(f.maxX, win.maxX + Self.tolerance, "the bar runs past the window's right edge")
        XCTAssertGreaterThan(f.width, win.width * 0.4, "the bar is narrower than a page")
        XCTAssertLessThan(f.width, win.width * 0.6, "the bar spans both pages, not the right one")
        XCTAssertLessThanOrEqual(f.height, Self.barHeight + Self.tolerance, "the bar's view is taller than the pill and its bottom gap")
        XCTAssertGreaterThanOrEqual(f.maxY, win.maxY - Self.bottomAllowance, "the bar is not at the bottom of the right page")
        XCTAssertLessThanOrEqual(f.maxY, win.maxY + Self.tolerance, "the bar runs past the bottom of the window")

        let system = app.tabBars.firstMatch
        XCTAssertFalse(system.exists && system.isHittable, "the system tab bar still shows across the open Duo")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). Ledger keeps the full width, so the fold does not split it.
    /// The custom bar must exist first. That shows the shell is in use, so a pass is not the old one-page layout.
    func testFlatLedgerFullWidth() {
        let app = launch()
        guard app.requirePose(.flat) else { return }
        XCTAssertTrue(customBar(app).waitForExistence(timeout: UIWait.hang), "the custom tab bar duo-tab-bar is missing on the open Duo")

        // Ledger has no running head: the masthead shows on Packages only. The Backup row is drawn on every Ledger page,
        // with or without a sync client or saved versions, and it is the anchor the other Ledger tests use.
        customBar(app).buttons["Ledger"].tap()
        let row = element(app, "backup")
        XCTAssertTrue(row.waitForExistence(timeout: UIWait.hang), "the Ledger Backup row is missing")

        expectSpansFold(row, in: app, "Ledger page")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The custom bar is the only navigation: a tap on Tally opens Tally,
    /// and a tap on Ledger brings Ledger back. The selected trait follows the tap.
    func testFlatBarSwitchesTabs() {
        let app = launch()
        guard app.requirePose(.flat) else { return }
        continueAfterFailure = false  // a missing button or anchor ends the test, so no later tap lands on nothing

        let bar = customBar(app)
        XCTAssertTrue(bar.waitForExistence(timeout: UIWait.hang), "the custom tab bar duo-tab-bar is missing on the open Duo")
        let ledger = bar.buttons["Ledger"]
        let tally = bar.buttons["Tally"]
        XCTAssertTrue(ledger.exists && tally.exists, "the custom tab bar has no Ledger or no Tally button")
        XCTAssertTrue(bar.buttons["Packages"].isSelected, "the app does not open on Packages: its button lacks the selected trait")
        ledger.tap()
        XCTAssertTrue(element(app, "backup").waitForExistence(timeout: UIWait.hang), "a tap on the Ledger button did not open Ledger (the Backup row is missing)")
        XCTAssertTrue(ledger.isSelected, "the Ledger button lacks the selected trait on Ledger")
        XCTAssertFalse(tally.isSelected, "the Tally button has the selected trait on Ledger")
        keepShot(app, "flat-ledger")

        XCTAssertTrue(tally.isHittable, "the Tally button is not hittable: nothing else on the open Duo can switch tabs")
        tally.tap()
        XCTAssertTrue(element(app, "tally-row:Lightning Bolt").waitForExistence(timeout: UIWait.hang),
                      "a tap on the Tally button did not open Tally (tally-row:Lightning Bolt is missing)")
        XCTAssertTrue(tally.isSelected, "the Tally button lacks the selected trait on Tally")
        XCTAssertFalse(ledger.isSelected, "the Ledger button keeps the selected trait on Tally")
        keepShot(app, "flat-tally")

        XCTAssertTrue(ledger.isHittable, "the Ledger button is not hittable on Tally")
        ledger.tap()
        XCTAssertTrue(element(app, "backup").waitForExistence(timeout: UIWait.hang), "a tap on the Ledger button did not return to Ledger (the Backup row is missing)")
        XCTAssertTrue(ledger.isSelected, "the Ledger button lacks the selected trait after the return")
        XCTAssertFalse(tally.isSelected, "the Tally button keeps the selected trait after the return")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). Packages and Ledger run the full width, so the custom bar floats over
    /// them. Each list, scrolled to its end, must leave its last row (and the controls in it) at or above the bar's top
    /// edge. Seed on 8af0ec3: Packages' last row ends at 627 pt against a bar top of 593 pt, so this test is red there.
    func testFlatFullWidthListsClearTheBar() {
        let app = launch()
        guard app.requirePose(.flat) else { return }

        let bar = customBar(app)
        guard bar.waitForExistence(timeout: UIWait.hang) else {
            XCTFail("the custom tab bar duo-tab-bar is missing on the open Duo")
            return
        }
        let barFrame = bar.frame

        // Packages: every package row the list has drawn.
        XCTAssertTrue(bar.buttons["Packages"].isHittable, "the Packages button is not hittable on the open Duo")
        bar.buttons["Packages"].tap()
        let packageQuery = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "package-row:"))
        guard packageQuery.firstMatch.waitForExistence(timeout: UIWait.hang) else {
            XCTFail("the Packages list shows no package row")
            return
        }
        let packageRows = { packageQuery.allElementsBoundByIndex }
        let lastPackage = scrollToEnd(app, tab: "Packages", bar: barFrame, rows: packageRows)
        keepShot(app, "flat-packages-end-shell")
        assertClearsBar(lastPackage, tab: "Packages", bar: barFrame)

        // Ledger: its four rows, top to bottom. Reset is the last, and it is drawn when saved versions exist (the seed has them).
        XCTAssertTrue(bar.buttons["Ledger"].isHittable, "the Ledger button is not hittable on Packages")
        bar.buttons["Ledger"].tap()
        guard element(app, "backup").waitForExistence(timeout: UIWait.hang) else {
            XCTFail("a tap on the Ledger button did not return to Ledger (the Backup row is missing)")
            return
        }
        XCTAssertTrue(element(app, "reset").exists, "the Ledger Reset row is missing: it is the last row")
        let ledgerRows = { ["sync", "history", "backup", "reset"].map { self.element(app, $0) }.filter { $0.exists } }
        assertClearsBar(scrollToEnd(app, tab: "Ledger", bar: barFrame, rows: ledgerRows), tab: "Ledger", bar: barFrame)
    }

    /// True when `f` shares any width with the bar. The bar is the right page's strip, so a row on the left page does not.
    func overlapsBar(_ f: CGRect, _ bar: CGRect) -> Bool { f.maxX > bar.minX && f.minX < bar.maxX }

    /// True when `f` lies over the bar's strip: it overlaps the bar sideways and ends below the bar's top edge.
    func underBar(_ f: CGRect, _ bar: CGRect) -> Bool { overlapsBar(f, bar) && f.maxY > bar.minY + Self.tolerance }

    /// The frame of each row the list has drawn, by identifier.
    func frames(_ rows: () -> [XCUIElement]) -> [String: CGRect] {
        Dictionary(rows().map { ($0.identifier, $0.frame) }, uniquingKeysWith: { $1 })
    }

    /// The frames, read again until two reads in a row agree, so a drag's last glide is over.
    func settled(_ rows: () -> [XCUIElement]) -> [String: CGRect] {
        var last = frames(rows)
        _ = UIWait.until {
            Thread.sleep(forTimeInterval: 0.1)  // time-pinned-ok: one step between looks
            let now = frames(rows)
            let agreed = now == last
            last = now
            return agreed
        }
        return last
    }

    /// One drag up the right page, from 40 pt above listBottom to 15 % of the window's height. On the open Duo listBottom is
    /// the top of the Find pill (findPillFrame), which floats 8 pt above the custom bar. The old start at 80 % of the
    /// height fell on that pill and moved nothing (measured in a run; owner ruling 95 b covers only the contrast skip). The drag holds before it lifts, so it has no fling
    /// (as reveal(_:whole:) does).
    func dragListUp(_ app: XCUIApplication) {
        let window = app.window.frame
        app.dragUp(from: app.listBottom - 40, to: window.minY + 0.15 * window.height, x: window.minX + 0.75 * window.width)
    }

    /// Drags a list up until a drag moves nothing, and returns its lowest row. A list whose rows reach the bar must move on
    /// the first drag. If it does not, it cannot scroll clear of the bar, and the test fails on that drag. Without that check,
    /// a list that never scrolled would pass on a row above the bar that is not its last.
    func scrollToEnd(_ app: XCUIApplication, tab: String, bar: CGRect, rows: () -> [XCUIElement]) -> XCUIElement? {
        var seen = settled(rows)
        let reachesBar = seen.values.contains { underBar($0, bar) }
        for drag in 1...Self.maxDrags {
            dragListUp(app)
            let now = settled(rows)
            if now == seen {
                if drag == 1 && reachesBar {
                    XCTFail("the \(tab) list reaches the custom bar, but it did not move on the first drag: its last row cannot scroll clear of the bar")
                }
                return rows().max { $0.frame.maxY < $1.frame.maxY }
            }
            seen = now
        }
        XCTFail("the \(tab) list was still moving after \(Self.maxDrags) drags, so it never reached an end")
        return rows().max { $0.frame.maxY < $1.frame.maxY }
    }

    /// The row, and every button or check-in control in it, ends at or above the bar's top edge wherever it overlaps the bar.
    func assertClearsBar(_ row: XCUIElement?, tab: String, bar: CGRect) {
        guard let row else {
            XCTFail("the \(tab) list shows no row to check against the custom bar")
            return
        }
        let checkIns = row.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "checkin:"))
        for el in [row] + row.buttons.allElementsBoundByIndex + checkIns.allElementsBoundByIndex {
            let f = el.frame
            guard overlapsBar(f, bar) else { continue }
            let name = el.identifier.isEmpty ? el.label : el.identifier
            XCTAssertLessThanOrEqual(f.maxY, bar.minY + Self.tolerance,
                                     "the \(tab) last row's \(name) ends at \(Int(f.maxY)) pt, below the custom bar's top edge at \(Int(bar.minY)) pt")
        }
    }

    // MARK: closed Duo, pose closed

    /// Pose: closed (outer screen, window 466 x 678 pt). One page, so the system tab bar shows and the custom bar does not.
    /// A guard, not a red test: the app already shows the system bar when closed.
    func testClosedKeepsSystemBar() {
        let app = launch()
        guard app.requirePose(.closed) else { return }

        let system = app.tabBars.firstMatch
        XCTAssertTrue(system.waitForExistence(timeout: UIWait.hang), "the system tab bar is missing on the closed Duo")
        for title in Self.tabTitles {
            XCTAssertTrue(system.buttons[title].exists, "the system tab bar has no \(title) tab")
        }
        keepShot(app, "closed-packages")
        XCTAssertFalse(customBar(app).exists, "the custom tab bar shows on a closed Duo")
    }

    // MARK: the sync line's pictures

    /// The longest sync line on each working tab, kept for the design verdict. The app is locked to light, so there is one theme.
    func testFlatSyncLineShots() {
        let app = launchUnreadablePhotos()
        guard app.requirePose(.flat) else { return }
        syncLineShots(app, .flat)
    }

    func testClosedSyncLineShots() {
        let app = launchUnreadablePhotos()
        guard app.requirePose(.closed) else { return }
        syncLineShots(app, .closed)
    }

    private func launchUnreadablePhotos() -> XCUIApplication {
        .launchedOnSeed(extra: ["-ManifestUITestSyncStatus", "404", "-ManifestUITestPhotosUnreadable"])
    }

    private func syncLineShots(_ app: XCUIApplication, _ pose: DuoPose) {
        for tab in ["Packages", "Tally", "Orphaned"] {
            let bar = pose == .flat ? customBar(app) : app.tabBars.firstMatch
            XCTAssertTrue(bar.waitForExistence(timeout: UIWait.hang), "no tab bar")
            bar.buttons[tab].tap()
            XCTAssertTrue(element(app, "sync-advisory").waitForExistence(timeout: UIWait.hang), "no sync line on \(tab)")
            let shot = XCTAttachment(screenshot: app.window.screenshot())
            shot.name = "sync-duo-\(pose)-\(tab)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
