// Duo spread UI tests (lane duo-tabs-spread, decision duo-card-in-hand round 2 item 24, mockup poses 9 and 11).
//
// On the open Duo, Tally and Orphaned spread over both pages: the list on the left page, the thing you open from it on the
// right page, nothing in the fold strip. Packages and Ledger keep the full width. Pose 9 of the mockup lays the parts out:
//   Tally     left: the product names with their ratios. Right: the selected name, and its copies.
//   Orphaned  left: one cell per envelope. Right: the selected envelope, and the packages it could have come from, each with Assign.
// A row tap changes the right page only (pose 9 text), so the list does not move when a name or envelope is picked.
//
// How to run. Flat and closed need different hinge poses, so each pose gets its own run. Set the pose first with
// `~/.local/bin/hinge open` (flat) or `~/.local/bin/hinge close` (closed), then run only that pose's tests, with the Duo's
// destination (record one-simulator-per-mac; see DuoShellUITests.swift). These tests are written but not run in the lane that
// wrote them (lane duo-tabs-spread-t): they build with `xcodebuild build-for-testing`.
// Each test names its pose and fails when the window is another size (DuoWindowSupport.swift). It never skips.
//
// testFlatBarLabelsFitThePillAtAccessibilityXXXL fails when a bar label passes its button or the pill at large text (debt duo-bar-dynamic-type-clips).
//
// Red on the code before the spread (the builder made them pass): testFlatTallySpreadsOverBothPages,
// testFlatTallyRightPageFollowsTheTappedRow, testFlatOrphanedSpreadsOverBothPages, testFlatBarTitlesShareOneBaseline.
// Red on the spread's first build (the builder's next round makes them pass): testFlatOrphanedArmedDiscardDoesNotCarryOver
// (no .id on the right page's card, so its armed state carries over), testFlatOrphanedPickedCellIsSelected and
// testFlatTallyPickedRowIsSelected (a colour overlay marks the pick, with no .isSelected trait).
// Guards, green on the old code: testFlatPackagesFullWidth, testClosedTallyIsOnePage. Ledger full width has one home,
// DuoShellUITests.testFlatLedgerFullWidth, which shares expectSpansFold with the Packages test here.
// testFlatTallyLastRowClearsTheBar and testFlatPackagesLastRowClearsTheBar guard the bar's column: the bar sits under the right
// page only (decision duo-card-in-hand, item 23), so a part hides under it only if it shares the bar's column. A left page row may
// run to the window's bottom edge. The Packages case is unrun, and Ledger has no case here (its home is DuoShellUITests).
//
// What the tests expect of the app. Identifiers already in the app are kept. The builder adds the ones marked NEW.
//   duo-tab-bar              the custom bar (DuoShellUITests). Its buttons carry the tab titles.
//   duo-tab-title:<title>    NEW. The title text of each bar button, as its own element that frames the text alone,
//                            for the four titles Ledger, Orphaned, Tally and Packages. SwiftUI folds a Button's Text into the
//                            Button, so the builder must keep the Text reachable as its own element and keep the Button's
//                            button trait and label (DuoShellUITests reads bar.buttons[title]). Any element type counts.
//   tally-row:<name>         Tally, flat: the list row, on the left page. Its header button tally-toggle:<name> selects the
//                            name. A tap there changes the right page and does not expand the row in place.
//   tally-detail-title       NEW. The right page's heading. Its label is the selected product name.
//   tally-copy:<key>         Tally, flat: one element per copy of the selected name, on the right page. The copies of any
//                            other name are not on screen.
//   orphaned-cell:<id>       NEW. Orphaned, flat: the envelope's cell in the left page's list. A tap on it selects the envelope.
//                            Its envelope card envelope:<id> may sit on the right page, or not exist.
//   orphaned-detail-title    NEW. The right page's heading for the selected envelope. Its label ends in the envelope's card count.
//   .isSelected trait        NEW. The picked cell has it and the other cell does not: orphaned-cell:<id> itself, and on Tally the
//                            tally-toggle:<name> button or its tally-row:<name> container, either one.
//   assign:<gk>              Orphaned, flat: a candidate's Assign button, on the right page.
//   discard:<id>             Orphaned: Discard sits on the right page's card only, and arms an ask "Tap Again to Discard N card(s)"
//                            that lapses by itself after 4 s. A pick starts the new envelope's card unarmed.
//   discard-lapses           NEW. Value: the decimal count of Discard asks that lapsed by the app's 4 s timer since launch.
//                            Only under -ManifestUITestSeed. A cancel, a re-tap or a pick that destroys the card never counts.
//   orphaned-record, orphaned-input, suggestion:<name>, orphaned-save   the composer (OrphanedRecordSupport.swift).
//   package-row:<gk>         Packages: a row spans the fold.
// The mockup draws no masthead, search, sort or Hide received control on Tally or Orphaned. Where they sit is unruled, so the
// tests do not place them. They must not reach into the fold strip, and the fold scan covers the tally- and orphaned- ids.
// The mockup draws a selected row at open. Whether the right page shows a name before any tap is unruled, so each test taps first.
// Tally's right page holds no state of its own (no @State read by a detail or by ItemLine; check-ins live in the model), so a
// pick has no carry-over to observe there, and no Tally case stands beside the Orphaned armed-ask one. The page's scroll offset
// is the one carry-over left, and the seed's 3 copies at most cannot drive it.
//
// Every key here is fake. Launch with -ManifestUITestSeed only. Do not pass -ManifestUITestWidth: it frames the root to 375 pt.

import ManifestKit
import XCTest

@MainActor
final class DuoSpreadUITests: XCTestCase {
    /// The seed (shared/fixtures/ledger.json): 8 product names. Lightning Bolt has three copies, Counterspell two.
    static let tallyRows = 8
    static let lightningCopies = ["A1|0|pLightningBolt", "B1|0|pLightningBolt", "C1|0|pLightningBolt"]
    static let counterspellCopies = ["A1|1|pCounterspell", "B1|1|pCounterspell"]
    static let orphanedPrefixes = ["orphaned-", "envelope:", "assign:", "exact:", "fit:", "discard:"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false  // a missing part ends the test, so no later tap lands on nothing
    }

    override func tearDown() {
        let name = self.name
        MainActor.assumeIsolated { DuoShot.keep(name: name) }
        super.tearDown()
    }

    // MARK: helpers

    /// The open Duo on the seed, the custom bar up, and `tab` opened through the bar (the system bar is hidden on the open Duo).
    /// `anchor` is an identifier, or the start of one, that only the opened tab draws. nil when the pose is wrong: requirePose has already failed the test.
    /// `extra` flags follow the seed flag (the merge notice cases pass MergeNotice.flags).
    func openFlat(_ tab: String, anchor: String, extra: [String] = []) -> XCUIApplication? {
        let app = XCUIApplication.launchedOnSeed(extra: extra)
        guard app.requirePose(.flat) else { return nil }
        let bar = app.duoBar
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the custom tab bar duo-tab-bar is missing on the open Duo")
        let button = bar.buttons[tab]
        XCTAssertTrue(button.exists && button.isHittable, "the \(tab) button of the custom bar cannot be tapped")
        button.tap()
        XCTAssertTrue(app.firstElement(prefix: anchor).waitForExistence(timeout: 5), "a tap on the \(tab) button did not open \(tab) (\(anchor) is missing)")
        return app
    }

    /// Polls `holds` for up to 5 s.
    func waitUntil(_ holds: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while !holds() && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        return holds()
    }

    func waitForLabel(_ element: XCUIElement, _ label: String) -> Bool { waitUntil { element.label == label } }

    /// The open Duo on Orphaned with two envelopes recorded, so a pick has something to change. A holds Urza's Saga (1 card,
    /// candidate D1). B holds Urza's Saga and Counterspell (2 cards, candidates A1, B1 and D1): the two headings differ by
    /// card count, and D1 is offered on both right pages. `ids` are the two cells' identifiers, the upper cell first.
    func openFlatOrphanedWithTwo() -> (app: XCUIApplication, ids: [String])? {
        guard let app = openFlat("Orphaned", anchor: "orphaned-record") else { return nil }
        app.recordEnvelope([("urza", "Urza's Saga")])
        app.recordEnvelope([("urza", "Urza's Saga"), ("counter", "Counterspell")])
        // recordEnvelope's own wait is already met by the first cell, so the second cell is waited for here.
        func cells() -> [String: CGFloat] {
            Dictionary(app.elements(prefix: "orphaned-cell:").map { ($0.identifier, $0.frame.minY) }, uniquingKeysWith: min)
        }
        XCTAssertTrue(waitUntil { cells().count == 2 }, "two recorded envelopes should give two cells, the app has \(cells().count)")
        return (app, cells().sorted { $0.value < $1.value }.map(\.key))
    }

    func waitUntilGone(_ element: XCUIElement) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)], timeout: 5) == .completed
    }

    func sameFrame(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 1 && abs(a.minY - b.minY) <= 1 && abs(a.width - b.width) <= 1 && abs(a.height - b.height) <= 1
    }

    /// The bar's rule: a part is under the bar when it shares a column with the bar (overlaps its x range by more than 1 pt) and
    /// ends below the bar's top edge. A part left of the bar never is, whatever its y. Fails when no part shares the bar's column,
    /// since then no part could fail and the check proves nothing.
    func expectClearsBar(_ parts: [XCUIElement], bar: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = bar.frame
        let shared = parts.filter { min($0.frame.maxX, b.maxX) - max($0.frame.minX, b.minX) > 1 }
        XCTAssertFalse(shared.isEmpty, "no \(what) part shares a column with the bar \(b), so this proves nothing", file: file, line: line)
        let hidden = shared.filter { $0.frame.maxY > b.minY + 0.5 }.map { "\($0.identifier) ends at \($0.frame.maxY) pt" }
        XCTAssertEqual(hidden, [], "\(what) parts end below the bar's top edge at \(b.minY) pt", file: file, line: line)
    }

    /// Where a drag on the left page starts, in window points from the top: 100 pt above the bottom edge, or 8 pt above the find
    /// row when the row lies on the left page. The row (Filters button and Find pill) is drawn over the foot of the list, so a
    /// drag that starts on it never reaches the scroll view. Packages' row spans the window, so it keeps the bottom start.
    func dragStartY(_ app: XCUIApplication, _ win: CGRect) -> CGFloat {
        let leftEdge = win.midX - DuoMetrics.foldMargin + DuoMetrics.tolerance
        let rowTops = [FindPillID.pill, "filters-button"].map { app.byID($0) }
            .filter { $0.exists && !$0.frame.isEmpty && win.intersects($0.frame) && $0.frame.maxX <= leftEdge }
            .map { $0.frame.minY - win.minY }
        // The floating merge notice is drawn over the list as well, so a drag that starts on it scrolls nothing (a tall one at the largest
        // text): the start is above its top edge.
        let noticeTops = [app.byID(MergeNotice.id)]
            .filter { $0.exists && !$0.frame.isEmpty && win.intersects($0.frame) && $0.frame.maxX <= leftEdge }
            .map { $0.frame.minY - win.minY }
        return min(win.height - 100, (rowTops + noticeTops).min().map { $0 - 8 } ?? win.height - 8)
    }

    /// Drags up on the left page's middle, from above the find row when it is there, until the list stops (40 drags at most: at the largest text a drag above the notice moves the list about 200 pt and the list is thousands tall).
    /// Returns whether the first drag moved it.
    /// The drag runs from the window's origin: on an open Duo, `app` coordinates land on the outer display.
    /// A LazyVStack loads rows below the viewport as it scrolls, so the lowest edge can grow while the list moves. Movement is
    /// therefore read from the top-most part that exists before the first drag: it moves up with the list. Once it scrolls away
    /// it is off screen in one of two ways: a LazyVStack unloads it, so it no longer exists, or it stays loaded above the window,
    /// so its frame no longer meets the window. The lowest edge decides the end only while that part is still on screen.
    func scrollToEnd(_ app: XCUIApplication, prefixes: [String], velocity: XCUIGestureVelocity = .slow) -> Bool {
        func parts() -> [XCUIElement] { prefixes.flatMap { app.elements(prefix: $0) } }
        func lowest() -> CGFloat { parts().map { $0.frame.maxY }.max() ?? 0 }
        guard let top = parts().min(by: { $0.frame.minY < $1.frame.minY }) else { return false }
        let anchor = top.identifier
        let anchorY = top.frame.minY
        let win = app.window.frame
        let x = (win.minX + win.midX - DuoMetrics.foldMargin) / 2 - win.minX  // the middle of the left page
        let origin = app.window.coordinate(withNormalizedOffset: .zero)
        let startY = dragStartY(app, win)
        var last = lowest()
        var lastAnchorY = anchorY
        var moved = false
        for drag in 0..<40 {
            origin.withOffset(CGVector(dx: x, dy: startY))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: x, dy: 100)), withVelocity: velocity, thenHoldForDuration: 0.3)
            Thread.sleep(forTimeInterval: 0.5)
            let now = lowest()
            let fixed = app.byID(anchor)
            // Not isHittable: it records a test failure for a loaded element outside the window. exists comes first, since an
            // unloaded element has no frame to read. An empty frame is off screen.
            let onScreen = fixed.exists && !fixed.frame.isEmpty && win.intersects(fixed.frame)
            if drag == 0 { moved = !onScreen || fixed.frame.minY < anchorY - 0.5 }
            let anchorMoved = onScreen && abs(fixed.frame.minY - lastAnchorY) >= 0.5
            if onScreen { lastAnchorY = fixed.frame.minY }
            if !anchorMoved && abs(now - last) < 0.5 { break }  // neither moved: the list has stopped, this is the end
            last = now
        }
        return moved
    }

    // MARK: open Duo, pose flat

    /// Pose: flat (open Duo, window 951 x 669 pt), mockup pose 9. Tally's rows sit on the left page, the selected name and its
    /// copies on the right page, and a row tap moves no row. Nothing of Tally reaches into the fold strip.
    func testFlatTallySpreadsOverBothPages() {
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt") else { return }

        let rows = app.elements(prefix: "tally-row:")
        XCTAssertEqual(rows.count, Self.tallyRows, "the seed's Tally has \(Self.tallyRows) rows")
        for row in rows { expect(row, on: .left, in: app, "the list row \(row.identifier)") }
        let before = Dictionary(rows.map { ($0.identifier, $0.frame) }, uniquingKeysWith: { first, _ in first })

        let toggle = app.byID("tally-toggle:Lightning Bolt")
        XCTAssertTrue(toggle.isHittable, "the Lightning Bolt row is not on screen: a tap would scroll the list and move every frame")
        toggle.tap()
        keepShot(app, "flat-tally-spread")

        let title = app.byID("tally-detail-title")
        expect(title, on: .right, in: app, "the right page's heading tally-detail-title")
        XCTAssertTrue(waitForLabel(title, "Lightning Bolt"), "the right page names \(title.label), not the tapped row, Lightning Bolt")
        for key in Self.lightningCopies {
            expect(app.byID("tally-copy:\(key)"), on: .right, in: app, "the copy tally-copy:\(key)")
        }

        Thread.sleep(forTimeInterval: 0.5)  // a row that does move has stopped by now
        let after = app.elements(prefix: "tally-row:")
        XCTAssertEqual(after.count, rows.count, "a tap on a row changed how many rows the list holds")
        for row in after {
            guard let was = before[row.identifier] else { XCTFail("a tap on a row added the list row \(row.identifier)"); continue }
            XCTAssertTrue(sameFrame(row.frame, was), "a tap on Lightning Bolt moved \(row.identifier) from \(was) to \(row.frame): a row tap must change the right page only")
        }

        let scan = app.partsInFoldStrip(prefixes: ["tally-"])
        XCTAssertGreaterThan(scan.seen, 0, "the fold scan found no tally- part, so it proves nothing")
        XCTAssertEqual(scan.inStrip, [], "Tally parts reach into the fold strip")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The right page follows the tapped row, and shows that name's copies only.
    func testFlatTallyRightPageFollowsTheTappedRow() {
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt") else { return }
        let title = app.byID("tally-detail-title")

        app.byID("tally-toggle:Counterspell").tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5), "the right page's heading tally-detail-title is missing after a tap on Counterspell")
        XCTAssertTrue(waitForLabel(title, "Counterspell"), "after a tap on Counterspell the right page names \(title.label)")
        for key in Self.counterspellCopies { expect(app.byID("tally-copy:\(key)"), on: .right, in: app, "the copy tally-copy:\(key)") }
        for key in Self.lightningCopies {
            XCTAssertTrue(waitUntilGone(app.byID("tally-copy:\(key)")), "Counterspell is selected, yet the right page still lists tally-copy:\(key)")
        }

        app.byID("tally-toggle:Lightning Bolt").tap()
        XCTAssertTrue(waitForLabel(title, "Lightning Bolt"), "after a tap on Lightning Bolt the right page names \(title.label)")
        for key in Self.lightningCopies { expect(app.byID("tally-copy:\(key)"), on: .right, in: app, "the copy tally-copy:\(key)") }
        for key in Self.counterspellCopies {
            XCTAssertTrue(waitUntilGone(app.byID("tally-copy:\(key)")), "Lightning Bolt is selected, yet the right page still lists tally-copy:\(key)")
        }
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The picked Tally row carries the selected trait and the other row does not.
    /// The trait sits on the tap target tally-toggle:<name> or on its row container tally-row:<name>.
    func testFlatTallyPickedRowIsSelected() {
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt") else { return }
        func picked(_ name: String) -> Bool { app.byID("tally-toggle:\(name)").isSelected || app.byID("tally-row:\(name)").isSelected }

        for (pick, other) in [("Counterspell", "Lightning Bolt"), ("Lightning Bolt", "Counterspell")] {
            app.byID("tally-toggle:\(pick)").tap()
            XCTAssertTrue(waitUntil { picked(pick) }, "after a tap on \(pick), neither its toggle nor its row has the selected trait")
            XCTAssertFalse(picked(other), "\(other) has the selected trait while \(pick) is picked")
        }
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The bar sits under the right page only, so scrolled to the end the left page's
    /// rows may run to the window's bottom edge, and the right page's parts (heading, copies) end above the bar's top edge.
    /// Both are one rule (expectClearsBar): a part that shares the bar's column ends above the bar's top. It fails if a right page
    /// part ends under the bar, or if the bar is widened over the left page while a row sits there.
    func testFlatTallyLastRowClearsTheBar() {
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt") else { return }
        let bar = app.duoBar
        let rows = { app.elements(prefix: "tally-row:") }

        XCTAssertEqual(rows().count, Self.tallyRows, "the seed's Tally has \(Self.tallyRows) rows")
        // Without this, a list that fits above the bar passes whatever the bottom inset is.
        XCTAssertGreaterThan(rows().map { $0.frame.maxY }.max() ?? 0, bar.frame.minY,
                             "the \(Self.tallyRows) rows end above the bar before any scroll, so this test proves nothing: add rows to the seed")

        app.byID("tally-toggle:Lightning Bolt").tap()  // the right page lists this name's copies
        let rightIDs = ["tally-detail-title"] + Self.lightningCopies.map { "tally-copy:\($0)" }
        for id in rightIDs { expect(app.byID(id), on: .right, in: app, "the right page part \(id)") }

        // A first drag that moves nothing is not "the end": the drag missed the scroll view.
        XCTAssertTrue(scrollToEnd(app, prefixes: ["tally-row:"]), "a drag on the left page did not move the list: the drag missed the scroll view")
        keepShot(app, "flat-tally-end")

        expectClearsBar(rows() + rightIDs.map { app.byID($0) }, bar: bar, "Tally")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). Packages keeps the full width, so its rows share the bar's column: scrolled to
    /// the end, the last row and check-in control end above the bar's top edge. A list that fits needs no scroll and passes.
    func testFlatPackagesLastRowClearsTheBar() {
        guard let app = openFlat("Packages", anchor: "package-row:") else { return }
        let prefixes = ["package-row:", "checkin:"]
        let bar = app.duoBar
        let parts = { prefixes.flatMap { app.elements(prefix: $0) } }
        let reachesBar = parts().contains { $0.frame.maxY > bar.frame.minY + 0.5 }
        let moved = scrollToEnd(app, prefixes: prefixes)
        // A list that fits above the bar does not move, and is not a failure. One that reaches the bar must move.
        if reachesBar { XCTAssertTrue(moved, "a drag did not move the Packages list, which reaches the bar's top at \(bar.frame.minY) pt. Either the drag missed the scroll view, or the list cannot scroll far enough to clear the bar") }
        keepShot(app, "flat-packages-end")

        expectClearsBar(parts(), bar: bar, "Packages")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt), mockup pose 9. Orphaned's envelope cells sit on the left page, and the
    /// picked envelope's heading and candidates on the right page. A tap on a cell changes the right page and moves no cell.
    /// The seed holds no envelope, so the test records two. Taps run upper, lower, upper: whichever envelope the right page
    /// shows at open, at least two of the three change it, so a pick that changes nothing, or always the same one, fails.
    func testFlatOrphanedSpreadsOverBothPages() {
        guard let two = openFlatOrphanedWithTwo() else { return }
        let app = two.app
        let upperCell = app.byID(two.ids[0]), lowerCell = app.byID(two.ids[1])
        let title = app.byID("orphaned-detail-title")

        expect(upperCell, on: .left, in: app, "the upper envelope's list cell \(two.ids[0])")
        expect(lowerCell, on: .left, in: app, "the lower envelope's list cell \(two.ids[1])")
        let upperBefore = upperCell.frame, lowerBefore = lowerCell.frame

        upperCell.tap()
        expect(title, on: .right, in: app, "the right page's heading orphaned-detail-title")
        Thread.sleep(forTimeInterval: 0.3)  // a tap that does change the pick has rendered by now
        let upper = title.label
        expect(app.byID("assign:D1::Delta Cards"), on: .right, in: app, "the candidate's button assign:D1::Delta Cards")

        lowerCell.tap()
        keepShot(app, "flat-orphaned-spread")
        XCTAssertTrue(waitUntil { title.label != upper }, "a tap on the lower cell left the right page on \(upper): a pick must change the envelope it shows")
        let lower = title.label
        expect(app.byID("assign:D1::Delta Cards"), on: .right, in: app, "the candidate's button assign:D1::Delta Cards")

        upperCell.tap()
        XCTAssertTrue(waitForLabel(title, upper), "a tap back on the upper cell left the right page on \(lower), not \(upper)")

        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(sameFrame(upperCell.frame, upperBefore), "a tap moved the upper cell from \(upperBefore) to \(upperCell.frame): a row tap must change the right page only")
        XCTAssertTrue(sameFrame(lowerCell.frame, lowerBefore), "a tap moved the lower cell from \(lowerBefore) to \(lowerCell.frame): a row tap must change the right page only")

        let scan = app.partsInFoldStrip(prefixes: Self.orphanedPrefixes)
        XCTAssertGreaterThan(scan.seen, 0, "the fold scan found no Orphaned part, so it proves nothing")
        XCTAssertEqual(scan.inStrip, [], "Orphaned parts reach into the fold strip")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). Discard armed on one envelope does not arm the next one a pick shows: the
    /// right page's card is that envelope's, with its own state. The guard reads the app's lapse count (discard-lapses), not
    /// runner wall time. A lapse re-arms the check once. It never passes without a conclusive attempt: an attempt counts only
    /// when no lapse fired during it.
    func testFlatOrphanedArmedDiscardDoesNotCarryOver() {
        guard let two = openFlatOrphanedWithTwo() else { return }
        let app = two.app
        let upperCell = app.byID(two.ids[0]), lowerCell = app.byID(two.ids[1])
        let title = app.byID("orphaned-detail-title")
        let ask = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tap Again to Discard")).firstMatch

        /// The app's lapse count, or nil once a failure is recorded.
        func lapseCount() -> Int? {
            let lapses = app.byID("discard-lapses")
            guard lapses.exists else {
                XCTFail("the app's lapse hook discard-lapses is missing, so the check proves nothing")
                return nil
            }
            let raw = (lapses.value as? String) ?? ""
            guard let count = Int(raw) else {
                XCTFail("discard-lapses holds \"\(raw)\", not a count of lapsed asks")
                return nil
            }
            return count
        }

        var upper: String?  // the upper envelope's heading, from the first attempt
        for _ in 1...2 {
            guard let before = lapseCount() else { return }

            upperCell.tap()
            XCTAssertTrue(title.waitForExistence(timeout: 5), "the right page's heading orphaned-detail-title is missing after a tap on the upper cell")
            if let upper = upper, !waitForLabel(title, upper) {
                XCTFail("a tap on the upper cell left the right page on \(title.label), not \(upper)")
                return
            }
            Thread.sleep(forTimeInterval: 0.3)
            let shown = title.label
            if upper == nil { upper = shown }
            let discard = app.firstElement(prefix: "discard:")
            XCTAssertTrue(discard.waitForExistence(timeout: 5), "the right page's card has no Discard (discard:<id>)")

            discard.tap()
            XCTAssertTrue(ask.waitForExistence(timeout: 2), "a tap on Discard did not arm it: there is no 'Tap Again to Discard' button, so the test would prove nothing")
            lowerCell.tap()
            XCTAssertTrue(waitUntil { title.label != shown }, "a tap on the lower cell left the right page on \(shown): no pick, so no carry-over to check")
            let carried = ask.exists  // read before the lapse count: an unchanged count means no lapse fired before the ask was read
            guard let after = lapseCount() else { return }
            if after != before { continue }  // the app's own lapse fired, so the absence proves nothing: re-arm and try again

            XCTAssertFalse(carried, "Discard was armed on the envelope \(shown). A pick to \(title.label) kept the 'Tap Again to Discard' ask: the card's state carried over to the next envelope")
            return
        }
        XCTFail("inconclusive twice: the app's own 4 s Discard lapse fired before the check on both attempts, so neither proves anything")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The picked Orphaned cell carries the selected trait and the other cell does not.
    func testFlatOrphanedPickedCellIsSelected() {
        guard let two = openFlatOrphanedWithTwo() else { return }
        let upperCell = two.app.byID(two.ids[0]), lowerCell = two.app.byID(two.ids[1])

        for (pick, other, name) in [(upperCell, lowerCell, "upper"), (lowerCell, upperCell, "lower")] {
            pick.tap()
            XCTAssertTrue(waitUntil { pick.isSelected }, "after a tap on the \(name) cell it lacks the selected trait")
            XCTAssertFalse(other.isSelected, "the other cell has the selected trait while the \(name) cell is picked")
        }
    }

    /// Pose: flat (open Duo, window 951 x 669 pt), mockup pose 11. The four bar titles share one baseline: their bottoms agree
    /// within 0.5 pt. Orphaned's envelope icon is shorter than the others, which put its title about 2 pt high; the fix is a
    /// fixed 22 x 22 icon frame. A button's frame is the same for all four by construction, so the test reads the title text.
    func testFlatBarTitlesShareOneBaseline() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.flat) else { return }
        let bar = app.duoBar
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the custom tab bar duo-tab-bar is missing on the open Duo")

        var bottoms: [String: CGFloat] = [:]
        for title in DuoShellUITests.tabTitles {
            let text = app.byID("duo-tab-title:\(title)")
            XCTAssertTrue(text.waitForExistence(timeout: 5), "the \(title) button has no title element duo-tab-title:\(title)")
            let button = bar.buttons[title]
            XCTAssertTrue(button.exists, "the custom tab bar has no \(title) button")
            XCTAssertLessThan(text.frame.height, button.frame.height / 2,
                              "duo-tab-title:\(title) is \(text.frame.height) pt high in a \(button.frame.height) pt button: it must frame the title text alone, or the test compares the buttons")
            bottoms[title] = text.frame.maxY
        }
        guard let low = bottoms.values.min(), let high = bottoms.values.max() else { return }
        XCTAssertLessThanOrEqual(high - low, 0.5, "the bar titles do not share one baseline, their bottoms are \(bottoms)")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt), launched at AccessibilityXXXL. Each tab's title lies inside the pill and fits its
    /// own button, so none is truncated. The title is fixed-size text, so one past the pill is clipped, not ellipsized (the
    /// duo-bar-dynamic-type-clips debt). The large content viewer is not checked: XCUITest has no read of it (the Xcode SDK
    /// headers name none), so a long-press probe would test the viewer's look, not whether it is offered.
    func testFlatBarLabelsFitThePillAtAccessibilityXXXL() {
        let app = XCUIApplication.launchedOnSeed(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        guard app.requirePose(.flat) else { return }
        let bar = app.duoBar
        guard bar.waitForExistence(timeout: 5) else {
            XCTFail("the custom tab bar duo-tab-bar is missing on the open Duo")
            return
        }
        continueAfterFailure = true  // every tab is checked, so one run shows each clipped title

        let pill = DuoMetrics.pill(under: bar.frame)
        let tol = DuoMetrics.tolerance
        for title in DuoShellUITests.tabTitles {
            let label = app.byID("duo-tab-title:\(title)")
            let button = bar.buttons[title]
            guard label.waitForExistence(timeout: 5), button.exists else {
                XCTFail("the \(title) tab has no title element duo-tab-title:\(title) or no button in the custom bar")
                continue
            }
            let f = label.frame, b = button.frame

            var past: [String] = []
            if f.minX < pill.minX - tol { past.append("left") }
            if f.maxX > pill.maxX + tol { past.append("right") }
            if f.minY < pill.minY - tol { past.append("top") }
            if f.maxY > pill.maxY + tol { past.append("bottom") }
            XCTAssertEqual(past, [], "the \(title) title \(f) runs past the pill \(pill) on its \(past.joined(separator: ", ")) side")

            let fits = f.minX >= b.minX - tol && f.maxX <= b.maxX + tol && f.minY >= b.minY - tol && f.maxY <= b.maxY + tol
            XCTAssertTrue(fits, "the \(title) title \(f) does not fit its button \(b): it is truncated")
        }
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). Packages keeps the full width, so the fold does not split it. A guard, not a
    /// red test: the app already draws Packages across the fold. It fails if the spread work reaches Packages too.
    func testFlatPackagesFullWidth() {
        guard let app = openFlat("Packages", anchor: "package-row:") else { return }
        expectSpansFold(app.firstElement(prefix: "package-row:"), in: app, "Packages page")
    }

    /// Pose: flat (open Duo, window 951 x 669 pt). The Orphaned composer on the left page with the keys up: the spread path, which
    /// scrolls Save to the keys' edge and keeps no keysRoom. Save is hittable, lies above the keys' drawn top, and does not reach
    /// under the fold strip (DuoMetrics.foldMargin each side of the middle). The keys' strip sits DuoHandUITests.keyboardDrawnAbove
    /// above their frame (duo-fold-and-keyboard).
    func testFlatOrphanedComposerSaveClearsTheKeys() {
        guard let app = openFlat("Orphaned", anchor: "orphaned-record") else { return }
        app.byID("orphaned-record").tap()
        app.addEnvelopeCard(typed: "urza", name: "Urza's Saga")
        let keys = app.requireComposerKeysUp()
        let save = app.byID("orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "the composer has no Save")
        let f = save.settledFrame()
        let win = app.window.frame
        XCTAssertLessThanOrEqual(f.maxX, win.midX - DuoMetrics.foldMargin + DuoMetrics.tolerance,
                                 "Save \(f) reaches under the fold strip, which starts at x \(win.midX - DuoMetrics.foldMargin)")
        let drawnTop = keys.minY - DuoHandUITests.keyboardDrawnAbove
        XCTAssertLessThanOrEqual(f.maxY, drawnTop,
                                 "Save \(f) reaches under the keys' drawn top at y \(drawnTop) (keyboard frame from y \(keys.minY))")
        XCTAssertTrue(save.isHittable, "Save \(f) is not hittable with the keys up (keyboard frame \(keys))")
    }

    // MARK: closed Duo, pose closed

    /// Pose: closed (outer screen, window 466 x 678 pt). Tally is one page: its rows run across the window, a tap opens the
    /// row in place, and there is no right page. A guard, not a red test: the app already draws one page when closed.
    func testClosedTallyIsOnePage() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        let tab = app.tabBars.buttons["Tally"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "the system tab bar has no Tally tab on the closed Duo")
        tab.tap()
        let row = app.byID("tally-row:Lightning Bolt")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "a tap on the Tally tab did not open Tally (tally-row:Lightning Bolt is missing)")

        let win = app.window.frame
        XCTAssertGreaterThan(row.frame.width, win.width * 0.85, "the Tally row is \(row.frame.width) pt wide in a \(win.width) pt window: Tally should be one page")
        app.byID("tally-toggle:Lightning Bolt").tap()
        let copy = app.byID("tally-copy:\(Self.lightningCopies[0])")
        XCTAssertTrue(copy.waitForExistence(timeout: 5), "a tap on the Lightning Bolt row did not list its copies")
        keepShot(app, "closed-tally")
        let tol = DuoMetrics.tolerance
        XCTAssertTrue(row.frame.insetBy(dx: -tol, dy: -tol).contains(copy.frame),
                      "the copy \(copy.frame) lies outside its row \(row.frame): closed, the copies open in place")
        XCTAssertFalse(app.byID("tally-detail-title").exists, "a closed Duo shows a right page (tally-detail-title)")
    }

    /// Pose: closed (outer screen, window 466 x 678 pt). The Orphaned composer on the one-page closed Duo with the keys up: the
    /// non-spread path, which keeps room under the composer for the keys (keysRoom). Save is hittable and lies above the keys'
    /// drawn top. The closed keys' strip is unmeasured, so the open Duo's 44 pt (DuoHandUITests.keyboardDrawnAbove) is used here.
    func testClosedOrphanedComposerSaveClearsTheKeys() {
        let app = XCUIApplication.launchedOnSeed()
        guard app.requirePose(.closed) else { return }
        let tab = app.tabBars.buttons["Orphaned"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "the system tab bar has no Orphaned tab on the closed Duo")
        tab.tap()
        XCTAssertTrue(app.byID("orphaned-record").waitForExistence(timeout: 5), "a tap on the Orphaned tab did not open Orphaned (orphaned-record is missing)")
        app.byID("orphaned-record").tap()
        app.addEnvelopeCard(typed: "urza", name: "Urza's Saga")
        let keys = app.requireComposerKeysUp()
        let save = app.byID("orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "the composer has no Save")
        let f = save.settledFrame()
        let drawnTop = keys.minY - DuoHandUITests.keyboardDrawnAbove
        keepShot(app, "closed-orphaned-keys")
        XCTAssertLessThanOrEqual(f.maxY, drawnTop,
                                 "Save \(f) reaches under the keys' drawn top at y \(drawnTop) (keyboard frame from y \(keys.minY))")
        XCTAssertTrue(save.isHittable, "Save \(f) is not hittable with the keys up (keyboard frame \(keys))")
    }

    // MARK: open Duo, the merge notice (native-reply-waits-generation; docs/design/native-merge-notice-notes.md item 2)
    // On Tally and Orphaned the notice floats over the left page (MastheadScreen.noticeLift, FindPillMetrics.duoTop): it never moves a row.
    // Packages is one page, so its notice sits in the list (DuoFindPillUITests has that case). Every case here waits for the notice before
    // it reads a frame. One launch hook makes a save fail once the first reply is in (-ManifestUITestLedgerUnwritableAfterReply, through
    // MergeNotice.flags). The long-sentence case needs no hook: it sets the largest text (MergeNotice.largeText).

    /// Pose: flat. Scrolled to the end, Tally's lowest row is the one a notice could move. The notice sits above the find row on the left page,
    /// and neither its landing nor Dismiss moves that row. Red on 3dce0794: the notice stood at the page foot, below the find row, not above it.
    func testFlatTallyNoticeSitsAboveTheFindRowAndMovesNoRow() {
        assertTallyNotice(largeText: false)
    }

    /// Pose: flat, at the largest accessibility text, so the notice's sentence wraps to several lines. As above otherwise.
    func testFlatTallyLongNoticeSitsAboveTheFindRowAndMovesNoRow() {
        assertTallyNotice(largeText: true)
    }

    /// Pose: flat. Tally's notice and the check-in error from one failed save (hook -ManifestUITestLedgerUnwritableAfterReply)
    /// share no area with the find row. Red on 3dce0794, once the hook is built there: the error bar rose into the find row.
    func testFlatTallyNoticeAndCheckInErrorDoNotOverlap() {
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt",
                                 extra: MergeNotice.flags(delayMs: 0, unwritableAfterReply: true)) else { return }
        guard let notice = MergeNotice.landed(app, within: MergeNotice.slowWait) else {
            return XCTFail("the merge notice did not land within \(Int(MergeNotice.slowWait)) s")
        }
        let copy = app.firstElement(prefix: "tally-checkin:")
        XCTAssertTrue(copy.waitForExistence(timeout: 5), "the right page's copy has no check-in control (tally-checkin:<key>)")
        copy.tap()
        let error = app.element("checkin-error")
        XCTAssertTrue(error.waitForExistence(timeout: 5),
                      "the check-in did not fail: no checkin-error. The save should fail once the reply is in (-ManifestUITestLedgerUnwritableAfterReply)")
        let find = app.element("tally-find-row")
        XCTAssertTrue(find.exists, "scope: the find row tally-find-row is missing on the open Duo's Tally")
        MergeNotice.expectApart([
            (name: "merge notice", frame: notice.frame),
            (name: "check-in error", frame: error.frame),
            (name: "find row", frame: find.frame),
        ])
    }

    /// Pose: flat. While Orphaned's composer is open the floating notice waits: it is not drawn over the composer, so Save, Cancel and the card
    /// count stay reachable. A Save whose write fails (the hook wrecks the ledger once the reply is in) shows the error bar with the notice
    /// still held; closing the composer brings the notice back, apart from the error bar. The web puts its notice in flow above the composer.
    func testFlatOrphanedNoticeWaitsWhileTheComposerIsOpen() {
        let extra = MergeNotice.flags(delayMs: 0, unwritableAfterReply: true)
        guard let app = openFlat("Orphaned", anchor: "orphaned-record", extra: extra) else { return }
        XCTAssertNotNil(MergeNotice.landed(app, within: MergeNotice.slowWait), "the merge notice did not land within \(Int(MergeNotice.slowWait)) s")
        app.byID("orphaned-record").tap()
        XCTAssertTrue(app.element(MergeNotice.id).waitForNonExistence(timeout: 5), "the notice still shows over the open composer")
        app.addEnvelopeCard(typed: "urza", name: "Urza's Saga")
        let save = app.byID("orphaned-save")
        let cancel = app.byID("orphaned-cancel")
        XCTAssertTrue(save.waitForExistence(timeout: 5) && cancel.exists, "the composer has no Save or Cancel")
        XCTAssertTrue(save.isHittable && cancel.isHittable, "Save or Cancel cannot be tapped with the notice waiting")
        save.tap()
        let error = app.element("orphaned-error")
        XCTAssertTrue(error.waitForExistence(timeout: 5),
                      "the Save did not fail: no orphaned-error. The write should fail once the reply is in (-ManifestUITestLedgerUnwritableAfterReply)")
        XCTAssertFalse(app.element(MergeNotice.id).exists, "the notice came back over the composer when the error showed")
        let errorFrame = error.frame
        // With no notice to clear, the error bar stands at the foot and covers no composer control (the label photo button lies lowest).
        let photo = app.buttons["Photo of the label"]
        XCTAssertTrue(photo.exists, "scope: the composer's 'Photo of the label' button is missing")
        MergeNotice.expectApart([(name: "error bar", frame: errorFrame), (name: "Photo of the label", frame: photo.frame)])
        cancel.tap()
        guard let notice = MergeNotice.landed(app, within: 5) else { return XCTFail("the notice did not come back when the composer closed") }
        XCTAssertTrue(error.exists, "the error bar went when the composer closed, so the apart check would prove nothing (cancel keeps the error)")
        MergeNotice.expectApart([
            (name: "merge notice", frame: notice.frame),
            (name: "error bar", frame: errorFrame),
        ])
    }

    /// The shared Tally check. The reply lands at launch; the list is then scrolled to its end with the notice up, and the lowest row is read at
    /// rest. The notice must sit above the find row, and Dismiss must move no row: the same row, read with the notice up and again with it
    /// gone, holds its y, so the notice takes no room from the list. The move at the landing itself is pinned by the one-page cases in
    /// MergeNoticeUITests, where a slow reply lets the row be read first.
    private func assertTallyNotice(largeText: Bool) {
        let extra = MergeNotice.flags(delayMs: 0) + (largeText ? MergeNotice.largeText : [])
        guard let app = openFlat("Tally", anchor: "tally-row:Lightning Bolt", extra: extra) else { return }
        guard let notice = MergeNotice.landed(app, within: MergeNotice.slowWait) else {
            let seen = app.descendants(matching: .any).matching(NSPredicate(format: "identifier CONTAINS[c] 'notice' OR identifier CONTAINS[c] 'merge'")).allElementsBoundByIndex.map { $0.identifier }
            return XCTFail("the merge notice did not land within \(Int(MergeNotice.slowWait)) s; notice-like ids on screen: \(seen)")
        }
        XCTAssertTrue(scrollToEnd(app, prefixes: ["tally-row:"], velocity: .default), "a drag on the left page did not move the list: the drag missed the scroll view")
        guard let lowest = app.elements(prefix: "tally-row:").max(by: { $0.frame.maxY < $1.frame.maxY }) else {
            return XCTFail("no Tally row is on the left page")
        }
        let rowID = lowest.identifier
        let before = app.element(rowID).frame.minY
        let find = app.element("tally-find-row")
        XCTAssertTrue(find.waitForExistence(timeout: 5), "scope: the find row tally-find-row is missing on the open Duo's Tally")
        expect(notice, on: .left, in: app, "the merge notice")
        if largeText {
            XCTAssertGreaterThan(notice.frame.height, MergeNotice.oneLineHeight,
                                 "scope: the notice is one line at the largest text, so its wrap is not under test")
        }
        XCTAssertLessThanOrEqual(notice.frame.maxY, find.frame.minY + DuoMetrics.tolerance,
                                 "the notice \(notice.frame) does not sit above the find row \(find.frame)")
        MergeNotice.dismiss(app)
        XCTAssertTrue(app.element(MergeNotice.id).waitForNonExistence(timeout: 5), "Dismiss did not remove the notice")
        XCTAssertEqual(app.element(rowID).frame.minY, before, accuracy: 0.5, "the lowest row moved when Dismiss took the notice away")
    }
}
