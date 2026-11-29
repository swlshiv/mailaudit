// The steps the Packages screen tests share: launch the seeded app, find an element by identifier, wait on a predicate,
// tap with a scroll, and read the whole accessibility tree once. They had lived in PackageStampUITests as instance methods
// that no other test class could call. They are free-standing now, so PackageStampUITests and PackageBulkUITests call
// one copy. A test class keeps a one-line method of its own name where its cases already call that name.
//
// The tree is read in ONE snapshot, never a query per element: an armed ask lapses 4 seconds after its tap (the stamp
// ask and the Clear ask both do, stamp-band-opens-the-editor), and a query per element took about 2 seconds, so the
// last frames of a compare were read after the ask had gone. A scroll between two snapshots moves every frame alike,
// so a compare reads each frame relative to the card's own top.
//
// Every key here is fake. The tests read no Keychain item.

import XCTest

enum ScreenKit {
    /// What one snapshot read of an element: its frame, its label and whether it reports enabled.
    struct Seen {
        let frame: CGRect
        let label: String
        let isEnabled: Bool
    }

    /// The seeded app on a tab (Packages unless told), at the width the shell tests pass (-ManifestUITestWidth). A nil width
    /// passes no width, so the app runs at the device's own width.
    @MainActor static func launch(width: Int? = 375, tab: String = "Packages") -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-ManifestUITestSeed"]
        if let width { args += ["-ManifestUITestWidth", String(width)] }
        app.launchArguments = args
        app.launch()
        app.tabBars.buttons[tab].tap()
        return app
    }

    @MainActor static func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor static func wait(_ predicate: String, for e: XCUIElement, _ message: String, timeout: TimeInterval = 5,
                                file: StaticString = #filePath, line: UInt = #line) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: e)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: timeout), .completed, message, file: file, line: line)
    }

    /// Waits for the element, scrolls it into reach when it is not hittable, taps it.
    @MainActor static func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: 5), "\(id) is missing", file: file, line: line)
        if !e.isHittable { app.reveal(e) }
        e.tap()
    }

    /// Waits 2 seconds for the element, then scrolls toward it with reveal: the Packages list is lazy, so a card far down is not
    /// in the accessibility tree until the list has scrolled near it. Returns whether it exists.
    @MainActor @discardableResult static func mount(_ app: XCUIApplication, _ id: String) -> Bool {
        let e = el(app, id)
        if !e.waitForExistence(timeout: 2) { app.reveal(e) }
        return e.exists
    }

    /// A hand check-in on a line (Packages: checkin:, Tally: tally-checkin:), waited out until its label reads Undo.
    @MainActor static func checkIn(_ app: XCUIApplication, _ key: String, prefix: String = "checkin:",
                                   file: StaticString = #filePath, line: UInt = #line) {
        tap(app, prefix + key, file: file, line: line)
        wait("label BEGINSWITH 'Undo check in'", for: el(app, prefix + key), "the check-in of \(key) did not land", file: file, line: line)
    }

    /// Opens the Tally row `name` by its toggle, waits for its copy `copy` to list, and brings the whole row on screen.
    @MainActor static func openTallyRow(_ app: XCUIApplication, _ name: String, copy: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app, "tally-toggle:\(name)", file: file, line: line)
        XCTAssertTrue(el(app, "tally-copy:\(copy)").waitForExistence(timeout: 5), "the \(name) row did not list its copies", file: file, line: line)
        app.reveal(el(app, "tally-row:\(name)"), whole: true)
    }

    /// Sets Showing to Everything on Ledger, then opens `tab`. Every load starts on Unreceived (ruled-head-showing-unreceived), so
    /// a case that needs a completed card to stay on the list calls this first. A value already on Everything is left as it is.
    @MainActor static func showEverything(_ app: XCUIApplication, then tab: String = "Packages",
                                          file: StaticString = #filePath, line: UInt = #line) {
        app.tabBars.buttons["Ledger"].tap()
        let value = el(app, "ledger-showing-value")
        XCTAssertTrue(value.waitForExistence(timeout: 5), "the Showing row's value is missing on Ledger", file: file, line: line)
        if value.label.contains("Unreceived") { tap(app, "ledger-showing", file: file, line: line) }
        wait("label CONTAINS 'Everything'", for: value, "Showing did not change to Everything", file: file, line: line)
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
        XCTAssertTrue(mount(app, "package-row:\(gk)"), "\(gk) is not on the list", file: file, line: line)
        tap(app, "stamp-button:\(gk)", file: file, line: line)
        tap(app, "stamp-kind:\(gk)|\(kind)", file: file, line: line)
        if let note {
            tap(app, "stamp-note:\(gk)", file: file, line: line)
            el(app, "stamp-note:\(gk)").typeText(note)
        }
        tap(app, "stamp-save:\(gk)", file: file, line: line)
        wait("exists == false", for: el(app, "stamp-editor:\(gk)"), "Save did not close the editor on \(gk)", file: file, line: line)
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
    /// snapshot the caller read at the moment that matters (an armed ask is live for 4 seconds only); without it the frames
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
        XCTAssertTrue(keys.waitForExistence(timeout: 5), "the system keys are not up, so nothing here shows the space above them is clear; with a hardware keyboard attached the keys never draw (Simulator, I/O, Keyboard, Connect Hardware Keyboard off); with the simulator preference AutomaticMinimizationEnabled true they come up minimized (set it false: xcrun simctl spawn <udid> defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool false; debt duo-keys-minimize-pref)")
        let k = keys.frame, win = app.window.frame
        XCTAssertGreaterThan(k.height, 200, "the keyboard frame \(k) is too short to be the keys")
        XCTAssertGreaterThanOrEqual(k.minY, win.minY, "the keyboard frame \(k) starts above the window \(win)")
        XCTAssertLessThanOrEqual(k.maxY, win.maxY + DuoMetrics.tolerance, "the keyboard frame \(k) ends below the window \(win): the keys are not up")
        return k
    }
}
