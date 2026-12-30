// The steps the Packages screen tests share: launch the seeded app, find an element by identifier, wait on a predicate,
// tap with a scroll, and read the whole accessibility tree once. They had lived in PackageStampUITests as instance methods
// that no other test class could call. They are free-standing now, so PackageStampUITests and PackageBulkUITests call
// one copy. A test class keeps a one-line method of its own name where its cases already call that name.
//
// The tree is read in ONE snapshot, never a query per element: an armed ask lapses after its length from the tap (4 s in
// the app, longAskLapseMs under launch(), stamp-band-opens-the-editor), and a query per element took about 2 seconds, so
// the last frames of a compare were read after the ask had gone. A scroll between two snapshots moves every frame alike,
// so a compare reads each frame relative to the card's own top.
//
// Every key here is fake. The tests read no Keychain item.

import ManifestKit
import XCTest

enum ScreenKit {
    /// What one snapshot read of an element: its frame, its label and whether it reports enabled.
    struct Seen {
        let frame: CGRect
        let label: String
        let isEnabled: Bool
    }

    /// The fixtures in shared/fixtures that a test seeds from by name. The bundled ledger.json is the default seed.
    static let twoOrdersSeed = "ledger-two-orders.json", oneOrderSeed = "ledger-one-order.json"

    /// The armed-ask lapse the UI tests run under, in ms (-ManifestUITestAskLapseMs). The app's own lapse is 4 s. This one outlasts
    /// UIWait.hang, so an ask that goes within a wait was disarmed by a press. A UI query
    /// on the CI runner takes 1 to 3 s, so an ask armed in a test lapsed before the test read it. Only the cases whose point
    /// is the lapse itself keep the app's 4 s (`realAskLapse`).
    static let longAskLapseMs = Int(2 * UIWait.hang * 1000)

    /// The seeded app on a tab (Packages unless told), at the width the shell tests pass (-ManifestUITestWidth). A nil width
    /// passes no width, so the app runs at the device's own width. `seed` is a fixture name, passed right after
    /// -ManifestUITestSeed (ManifestApp.seedResource reads it); nil seeds the bundled ledger.json. `realAskLapse` true keeps
    /// the app's 4 s lapse; false (the default) passes longAskLapseMs.
    @MainActor static func launch(width: Int? = 375, tab: String = "Packages", seed: String? = nil,
                                  realAskLapse: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-ManifestUITestSeed"]
        if let seed { args.append(seed) }
        if let width { args += ["-ManifestUITestWidth", String(width)] }
        if !realAskLapse { args += ["-ManifestUITestAskLapseMs", String(longAskLapseMs)] }
        app.launchArguments = args
        app.launch()
        app.tabBars.buttons[tab].tap()
        return app
    }

    /// The first element `id` of `type`. An untyped query (.any) walks the whole tree on each evaluation, which took seconds per
    /// check on the CI runner. Pass the type the SwiftUI view draws. A wrong type finds nothing, so a gone-check on it passes
    /// forever: a typed gone-check must reuse a query that found the element earlier in the same test.
    @MainActor static func el(_ app: XCUIApplication, _ id: String, _ type: XCUIElement.ElementType = .any) -> XCUIElement {
        app.descendants(matching: type).matching(identifier: id).firstMatch
    }

    @MainActor static func wait(_ predicate: String, for e: XCUIElement, _ message: String,
                                file: StaticString = #filePath, line: UInt = #line) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: e)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: UIWait.hang), .completed, message, file: file, line: line)
    }

    /// Waits for the element, scrolls it into reach when no tap would reach it (isReachable: not hittable, or under the Find
    /// pill), taps it.
    @MainActor static func tap(_ app: XCUIApplication, _ id: String, _ type: XCUIElement.ElementType = .any,
                               file: StaticString = #filePath, line: UInt = #line) {
        let e = el(app, id, type)
        XCTAssertTrue(e.waitForExistence(timeout: UIWait.hang), "\(id) is missing", file: file, line: line)
        if !app.isReachable(e) { app.reveal(e) }
        e.tap()
    }

    /// A tap at a point in the app's own coordinate space, whatever sits there. It scrolls nothing, so a point at or below
    /// the list's foot (the Find pill or the tab bar) fails here and is not tapped on a control that covers the list.
    @MainActor static func tap(_ app: XCUIApplication, at point: CGPoint, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThan(point.y, app.listBottom, "the point \(point) is under the Find pill or the tab bar", file: file, line: line)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }

    /// Room for an ask: the control that arms it is scrolled whole into reach, then up by the shortfall of `room` points below
    /// it (at least `leastDrag`) (the ask's height, unmeasured) above the Find pill. Run it before the arming tap, since the ask's window
    /// starts at that tap and tapAsk then runs no query.
    @MainActor static func clearRoomForAsk(_ app: XCUIApplication, _ id: String, _ type: XCUIElement.ElementType = .any, room: CGFloat = 130) {
        let trigger = el(app, id, type)
        app.reveal(trigger, whole: true)
        let short = trigger.frame.maxY + room - app.listBottom
        if app.findPillFrame != nil, short > 0 { app.dragUp(from: app.listBottom - 40, to: app.listBottom - 40 - short, x: app.dragX) }
    }

    /// Taps an ask's button inside the ask's window, which its arming tap starts. No wait and no query runs before the tap,
    /// since each query takes up to 3 seconds on a slow runner. The caller clears
    /// room first (clearRoomForAsk), so the ask's buttons lie above the Find pill and the tab bar.
    @MainActor static func tapAsk(_ app: XCUIApplication, _ id: String) {
        el(app, id, .button).tap()
    }

    /// Once the list is up, scrolls toward a missing element with reveal: the Packages list is lazy, so a card far down is not
    /// in the accessibility tree until the list has scrolled near it. Returns whether it exists. Pass the type the view draws:
    /// a package card is a container (PackagesView.swift, package-row), so it is .other.
    /// Only for a card the list already holds. One that an action is bringing back is waited for directly: this scrolls as soon as any row is up.
    @MainActor @discardableResult static func mount(_ app: XCUIApplication, _ id: String, _ type: XCUIElement.ElementType = .any) -> Bool {
        let e = el(app, id, type)
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'package-row:'"))
        _ = UIWait.until { e.exists || rows.firstMatch.exists }
        if !e.exists { app.reveal(e) }
        return e.waitForExistence(timeout: UIWait.hang)
    }

    /// A hand check-in on a line (Packages: checkin:, Tally: tally-checkin:), waited out until its label reads Undo.
    /// Both prefixes are one Button, the check-in Button with checkInID (ItemLine.swift), so every caller is typed .button here.
    @MainActor static func checkIn(_ app: XCUIApplication, _ key: String, prefix: String = "checkin:",
                                   file: StaticString = #filePath, line: UInt = #line) {
        tap(app, prefix + key, .button, file: file, line: line)
        wait("label BEGINSWITH 'Undo check in'", for: el(app, prefix + key, .button), "the check-in of \(key) did not land", file: file, line: line)
    }

    /// Opens the Tally row `name` by its toggle (a Button), waits for its copy `copy` to list, and brings the whole row on screen.
    /// The row is a container (`.accessibilityElement(children: .contain)`, TallyView.swift), so it is typed .other.
    @MainActor static func openTallyRow(_ app: XCUIApplication, _ name: String, copy: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app, "tally-toggle:\(name)", .button, file: file, line: line)
        XCTAssertTrue(el(app, "tally-copy:\(copy)").waitForExistence(timeout: UIWait.hang), "the \(name) row did not list its copies", file: file, line: line)
        app.reveal(el(app, "tally-row:\(name)", .other), whole: true)
    }

    /// The frame lies wholly between the window's top and the tab bar's top, so the tab bar covers none of it and an audit
    /// reads it whole. An empty frame fails, whether it is the subject's, the window's or the tab bar's. A zero frame would
    /// otherwise pass whenever the window top is 0, so each empty frame is its own failure.
    @MainActor static func assertFrameClearOfTheTabBar(_ app: XCUIApplication, _ f: CGRect, _ what: String,
                                                       file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch.frame, bar = app.tabBars.firstMatch.frame
        guard !f.isEmpty else { return XCTFail("\(what) reads as an empty frame, so it cannot be read clear of the tab bar", file: file, line: line) }
        guard !window.isEmpty else { return XCTFail("the window reads as an empty frame, so \(what) has no window top to sit below", file: file, line: line) }
        guard !bar.isEmpty else { return XCTFail("the tab bar reads as an empty frame, so \(what) has no bar top to sit above", file: file, line: line) }
        XCTAssertTrue(f.minY >= window.minY && f.maxY <= bar.minY,
                      "\(what) is \(f.minY) to \(f.maxY), not wholly between the window top \(window.minY) and the tab bar top \(bar.minY)", file: file, line: line)
    }

    /// The element `id` exists, and its frame is wholly clear of the tab bar (assertFrameClearOfTheTabBar). Called before an
    /// audit, so the audit reads the subject whole.
    @MainActor static func assertClearOfTheTabBar(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: UIWait.hang), "\(id) is missing before the audit", file: file, line: line)
        assertFrameClearOfTheTabBar(app, e.frame, id, file: file, line: line)
    }

    /// The frame is at least 44pt each way: the floor of every control the owner taps, on a frame already read (a snapshot).
    /// A frame comes back with float noise (a minHeight 44 row reads 43.99999999999997), so the floor has a thousandth of a
    /// point of slack, as assertHitRegion(_:) has. The global assertHitRegion takes an element and reads it itself.
    static func assertHitRegionFrame(_ f: CGRect, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(f.width, 44 - 0.001, "\(what) is \(f.width)pt wide, under 44pt", file: file, line: line)
        XCTAssertGreaterThanOrEqual(f.height, 44 - 0.001, "\(what) is \(f.height)pt high, under 44pt", file: file, line: line)
    }

    /// At least `atLeast` elements whose identifier starts with `prefix` come up, and each lies wholly clear of
    /// the tab bar (assertFrameClearOfTheTabBar). Read before an audit, as assertClearOfTheTabBar is.
    @MainActor static func assertRowsClearOfTheTabBar(_ app: XCUIApplication, prefix: String, atLeast: Int,
                                                      file: StaticString = #filePath, line: UInt = #line) {
        let nth = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).element(boundBy: atLeast - 1)
        wait("exists == true", for: nth, "fewer than \(atLeast) \(prefix) rows came up", file: file, line: line)
        let rows = snapshot(app, prefixes: [prefix], file: file, line: line)
        XCTAssertGreaterThanOrEqual(rows.count, atLeast, "\(rows.count) \(prefix) rows read, under \(atLeast)", file: file, line: line)
        for (id, seen) in rows.sorted(by: { $0.key < $1.key }) {
            assertFrameClearOfTheTabBar(app, seen.frame, id, file: file, line: line)
        }
    }

    /// Sets Showing to Everything in the Filters popover on Packages, shuts the popover, then opens `tab`. Showing is one choice
    /// for Packages and Tally, and it lives in that popover (ledger-tab-holds-options). Every load starts on Unreceived
    /// (ruled-head-showing-unreceived), so a case that needs a completed card to stay on the list calls this first. A value
    /// already on Everything is left as it is.
    @MainActor static func showEverything(_ app: XCUIApplication, then tab: String = "Packages",
                                          file: StaticString = #filePath, line: UInt = #line) {
        app.tabBars.buttons["Packages"].tap()
        tap(app, "filters-button", .button, file: file, line: line)
        let value = el(app, "filters-showing-value")
        XCTAssertTrue(value.waitForExistence(timeout: UIWait.hang), "the Showing row's value is missing from the Filters popover", file: file, line: line)
        if value.label.contains("Unreceived") { tap(app, "filters-showing", .button, file: file, line: line) }
        wait("label CONTAINS 'Everything'", for: value, "Showing did not change to Everything", file: file, line: line)
        tap(app, "filters-button", .button, file: file, line: line)  // the lit button shuts the popover
        app.tabBars.buttons[tab].tap()
    }

    /// Keeps one screenshot of the app in the test's results under `name`, kept past the run.
    @MainActor static func attach(_ app: XCUIApplication, _ name: String, to test: XCTestCase) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        test.add(shot)
    }

    /// The first stamp: Stamp, a kind, an optional note, Save. It ends with the editor gone.
    @MainActor static func stamp(_ app: XCUIApplication, _ gk: String, kind: String, note: String? = nil,
                                 file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(mount(app, "package-row:\(gk)", .other), "\(gk) is not on the list", file: file, line: line)  // a container
        tap(app, "stamp-button:\(gk)", .button, file: file, line: line)  // Stamp, Kind and Save are Buttons (StampViews.swift)
        // The editor is a container (StampViews.swift, stamp-editor). The gone-check after Save reuses this query, which finds it first.
        let editor = el(app, "stamp-editor:\(gk)", .other)
        XCTAssertTrue(editor.waitForExistence(timeout: UIWait.hang), "Stamp did not open the editor on \(gk)", file: file, line: line)
        tap(app, "stamp-kind:\(gk)|\(kind)", .button, file: file, line: line)
        if let note {
            tap(app, "stamp-note:\(gk)", file: file, line: line)
            el(app, "stamp-note:\(gk)").typeText(note)
        }
        tap(app, "stamp-save:\(gk)", .button, file: file, line: line)
        wait("exists == false", for: editor, "Save did not close the editor on \(gk)", file: file, line: line)
    }

    /// Each element whose identifier starts with one of `prefixes`, by identifier, from one snapshot of the app's tree.
    @MainActor static func snapshot(_ app: XCUIApplication, prefixes: [String], file: StaticString = #filePath, line: UInt = #line) -> [String: Seen] {
        var out: [String: Seen] = [:]
        func walk(_ s: XCUIElementSnapshot) {
            if prefixes.contains(where: { s.identifier.hasPrefix($0) }) { out[s.identifier] = Seen(frame: s.frame, label: s.label, isEnabled: s.isEnabled) }
            s.children.forEach(walk)
        }
        do { walk(try app.snapshot()) } catch { XCTFail("no accessibility snapshot of the app: \(error)", file: file, line: line) }
        return out
    }

    /// Each frame with `anchor`'s top left taken off, so a scroll between two snapshots changes nothing.
    static func relative(_ s: [String: CGRect], to anchor: String) -> [String: CGRect] {
        guard let a = s[anchor] else { return [:] }
        return s.mapValues { $0.offsetBy(dx: -a.minX, dy: -a.minY) }
    }

    /// Every frame in `before` (already relative to the card's top) that is still on screen sits where it did. `taken` is a
    /// snapshot the caller read at the moment that matters (an armed ask is live for its lapse only); without it the frames
    /// are read now, from `prefixes`.
    @MainActor static func assertStill(_ before: [String: CGRect], _ app: XCUIApplication, anchor: String, _ what: String, prefixes: [String],
                                       taken: [String: CGRect]? = nil, minimum: Int = 8, file: StaticString = #filePath, line: UInt = #line) {
        let after = relative(taken ?? snapshot(app, prefixes: prefixes, file: file, line: line).mapValues(\.frame), to: anchor)
        let common = before.keys.filter { after[$0] != nil }
        XCTAssertGreaterThanOrEqual(common.count, minimum, "too few frames to compare after \(what)", file: file, line: line)
        // Layout rounding gives one frame a float error (319.0000305 against 319.0), so each edge is compared to half a
        // point, as the other frame checks here are. A 1pt move shifts an edge by 1.0 and still fails.
        for id in common {
            guard let was = before[id], let now = after[id] else { continue }
            for (edge, a, b) in [("minX", now.minX, was.minX), ("minY", now.minY, was.minY), ("maxX", now.maxX, was.maxX), ("maxY", now.maxY, was.maxY)] {
                XCTAssertEqual(a, b, accuracy: 0.5, "\(id) moved when \(what): \(edge) \(b) to \(a)", file: file, line: line)
            }
        }
    }

    /// The system keys are up, whole inside the window: waits for them and returns their frame. A keyboard that is missing or
    /// off the window proves nothing about the space above it, so each of those fails. With the simulator preference
    /// AutomaticMinimizationEnabled true the keys come up minimized, off the window (debt duo-keys-minimize-pref).
    /// Measured keyboard heights: 263 pt on the open Duo, 245 pt folded, 226 pt on the 18 Pro.
    @MainActor static func requireKeysUp(_ app: XCUIApplication) -> CGRect {
        let keys = app.keyboards.firstMatch
        XCTAssertTrue(keys.waitForExistence(timeout: UIWait.hang), "the system keys are not up, so nothing here shows the space above them is clear; with a hardware keyboard attached the keys never draw (Simulator, I/O, Keyboard, Connect Hardware Keyboard off); with the simulator preference AutomaticMinimizationEnabled true they come up minimized (set it false: xcrun simctl spawn <udid> defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool false; debt duo-keys-minimize-pref)")
        let k = keys.frame, win = app.window.frame
        XCTAssertGreaterThan(k.height, 200, "the keyboard frame \(k) is too short to be the keys")
        XCTAssertGreaterThanOrEqual(k.minY, win.minY, "the keyboard frame \(k) starts above the window \(win)")
        XCTAssertLessThanOrEqual(k.maxY, win.maxY + DuoMetrics.tolerance, "the keyboard frame \(k) ends below the window \(win): the keys are not up")
        return k
    }
}
