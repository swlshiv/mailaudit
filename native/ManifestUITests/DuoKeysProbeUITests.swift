import XCTest

// Probe for the Duo keyboard reading: is the keyboard up or parked off the window? Not a claim. Each method prints one PROBE
// line and then fails with the same text, so the run's log carries the readings. Each names the hinge pose it expects.

@MainActor
final class DuoKeysProbeUITests: XCTestCase {
    /// One reading as text: the window, the keyboards, the composer's input and the tab bar.
    func snap(_ app: XCUIApplication, _ tag: String) -> String {
        let keys = app.keyboards.firstMatch
        let input = app.byID("orphaned-input")
        let bar = app.tabBars.firstMatch
        let keysText = keys.exists ? "\(keys.frame)" : "absent"
        let inputText = input.exists ? "exists, hittable \(input.isHittable), value \(input.value as? String ?? "nil")" : "absent"
        let barText = bar.exists ? "\(bar.frame)" : "absent"
        return "[\(tag)] window \(app.window.frame) | keyboards.count \(app.keyboards.count) | keys \(keysText) | orphaned-input \(inputText) | tabBar \(barText)"
    }

    /// Prints the readings as one PROBE line, then fails with the same text, so the log carries it.
    func report(_ lines: [String]) {
        let text = "PROBE " + lines.joined(separator: "\n")
        print(text)
        XCTFail(text)
    }

    /// Taps the Orphaned tab (the closed Duo's system bar, or the open Duo's custom bar), then the record button.
    func openComposer(_ app: XCUIApplication) -> String {
        let system = app.tabBars.buttons["Orphaned"]
        let tab = system.waitForExistence(timeout: 5) ? system : app.duoBar.buttons["Orphaned"]
        guard tab.waitForExistence(timeout: 5) else { return "no Orphaned tab on either bar" }
        tab.tap()
        let record = app.byID("orphaned-record")
        guard record.waitForExistence(timeout: 5) else { return "no orphaned-record after the Orphaned tab opened" }
        record.tap()
        return "composer opened"
    }

    /// Bounded poll (0.25 s steps, 5 s at most) until a keyboard exists. Returns whether one does.
    func waitForKeys(_ app: XCUIApplication) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while app.keyboards.count == 0 && Date() < deadline { Thread.sleep(forTimeInterval: 0.25) }
        return app.keyboards.count > 0
    }

    // MARK: folded Duo, pose closed

    /// Run after `duo-fold <udid> folded`. Open Orphaned, let the composer autofocus, tap the input once, type "urza".
    func testProbeFoldedComposerKeys() {
        let app = XCUIApplication.launchedOnSeed()
        var lines = ["folded: \(openComposer(app))", "keyboard up within 5 s after record: \(waitForKeys(app))"]
        lines.append(snap(app, "autofocus"))
        let input = app.byID("orphaned-input")
        if input.exists { input.tap() }
        lines.append(snap(app, "after tap input"))
        if input.exists { input.typeText("urza") }
        lines.append(snap(app, "after typing urza"))
        report(lines)
    }

    // MARK: open Duo, pose flat

    /// Run after `duo-fold <udid> open`. The window must read 951 x 669; if it does not, poll the window frame every 0.5 s for
    /// up to 10 s. The hinge angle is not readable from XCUI: duo-fold's own read-back is the angle.
    func testProbeFlatComposerKeys() {
        let app = XCUIApplication.launchedOnSeed()
        func fits(_ f: CGRect) -> Bool { abs(f.width - 951) <= 2 && abs(f.height - 669) <= 2 }
        var frame = app.window.frame
        var lines = ["flat: window at launch \(frame), fits 951 x 669: \(fits(frame))"]
        let deadline = Date().addingTimeInterval(10)
        while !fits(frame) && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.5)
            frame = app.window.frame
            lines.append("poll: window \(frame), fits 951 x 669: \(fits(frame))")
        }
        lines.append("flat: \(openComposer(app))")
        lines.append("keyboard up within 5 s after record: \(waitForKeys(app))")
        lines.append(snap(app, "autofocus"))
        let input = app.byID("orphaned-input")
        if input.exists { input.tap() }
        lines.append(snap(app, "after tap input"))
        if input.exists { input.typeText("urza") }
        lines.append(snap(app, "after typing urza"))
        report(lines)
    }

    // MARK: facts that decide whether a software keyboard is allowed (either pose)

    /// Keyboards count, device orientation, and the composer's field after a tap. Run after either fold command. XCUIElement has
    /// no keyboard-focus member in this SDK (XCUIElement.h has none), so focus is not read; the field's value stands in for it.
    func testProbeKeyboardFacts() {
        let app = XCUIApplication.launchedOnSeed()
        var lines = ["facts: \(openComposer(app))"]
        lines.append("keyboards.count before tap: \(app.keyboards.count)")
        lines.append("orientation: \(XCUIDevice.shared.orientation)")
        let input = app.byID("orphaned-input")
        if input.exists { input.tap() }
        lines.append("orphaned-input after tap: exists \(input.exists), value \(input.exists ? (input.value as? String ?? "nil") : "absent")")
        lines.append("XCUIApplication().textFields.count \(XCUIApplication().textFields.count), textViews.count \(XCUIApplication().textViews.count)")
        lines.append("keyboards.count after tap: \(app.keyboards.count)")
        report(lines)
    }
}
