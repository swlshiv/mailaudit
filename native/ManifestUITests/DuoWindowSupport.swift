import XCTest

// Duo window support (duo-spine-shell, decision duo-card-in-hand). An open iPhone Duo draws the app on the inner screen,
// so tests read the window, never `app`. The hinge pose is set outside the test, with the hinge command (ios-apps skill,
// "Folding the iPhone Duo simulator"). Each test names the pose it expects and checks the window size that pose gives.
// A run in the wrong pose fails on that size. It never skips.
//
//   flat     open Duo, 180 degrees, inner screen: window 951 x 669 pt
//   closed   closed Duo, outer screen: window 466 x 678 pt
//   stacked  laptop pose, hinge half (90 degrees), orientation landscape-left: window 669 x 951 pt, the fold across it
//
// The sizes come from the duo-card-in-hand mockup README and degen's Duo window helper. They are not re-measured here.
// The stacked size is the mockup's laptop size (pose 7). On iPhone Duo, `hinge half` plus `hinge orient landscape-left`
// gives it (2026-12-10); `hinge orient portrait` at half gives the flat window.

/// Numbers every Duo UI test shares.
enum DuoMetrics {
    static let tolerance: CGFloat = 2
    /// Half the fold strip (40 pt, centred): how far a full-width row must reach past the middle on each side
    /// (455.5 and 495.5 at a 951 pt window), and how far right of the middle the right page starts.
    static let foldMargin: CGFloat = 20
    /// The tallest the custom bar's view may be: the pill (64 pt) and the 12 pt under it.
    static var barHeight: CGFloat { pillHeight + pillLift }
    /// The room a bottom bar may keep above the window's bottom edge. The outer screen's bottom inset is 34 pt; the inner one is unmeasured.
    static let bottomAllowance: CGFloat = 40
    /// The custom bar's pill, as DuoBar draws it (DuoSpine.swift: 24 pt side padding, DuoBarMetrics.lift and .pill): 24 pt in from each side, 12 pt up from the bar's bottom, 64 pt high.
    /// The pill has no identifier, so a test derives it from the bar's frame.
    static let pillInset: CGFloat = 24
    static let pillLift: CGFloat = 12
    static let pillHeight: CGFloat = 64

    /// The pill inside the custom bar's frame `bar`.
    static func pill(under bar: CGRect) -> CGRect {
        CGRect(x: bar.minX + pillInset, y: bar.maxY - pillLift - pillHeight, width: bar.width - 2 * pillInset, height: pillHeight)
    }
}

/// A page of the open Duo's spread: left of the fold strip, or right of it.
enum DuoPage { case left, right }

/// A page of the stacked Duo's spread: above the fold strip, or below it.
enum DuoStackedPage { case top, bottom }

enum DuoPose {
    case flat, closed, stacked

    var windowSize: CGSize {
        switch self {
        case .flat: CGSize(width: 951, height: 669)
        case .closed: CGSize(width: 466, height: 678)
        case .stacked: CGSize(width: 669, height: 951)
        }
    }
}

extension XCUIApplication {
    /// The app launched on the fake seed (shared/fixtures/ledger.json). Never -ManifestUITestWidth: it frames the root to 375 pt.
    /// `extra` flags follow the seed flag, which the app reads as a fixture name only when the next argument has no dash.
    @MainActor static func launchedOnSeed(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed"] + extra
        app.launch()
        DuoShot.app = app
        return app
    }

    /// The first element with this accessibility identifier, whatever its type.
    func element(_ id: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// The window the app draws on. Frames and taps anchor here: on an open Duo, `app` coordinates land on the outer display.
    var window: XCUIElement { windows.firstMatch }

    /// Waits up to 5 s for the window to reach the size of `pose`. On a mismatch it records a failure and returns false,
    /// so the caller returns. It never skips: a wrong pose is a red test.
    @MainActor @discardableResult
    func requirePose(_ pose: DuoPose, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let want = pose.windowSize
        func fits(_ f: CGRect) -> Bool { abs(f.width - want.width) < 2 && abs(f.height - want.height) < 2 }
        let deadline = Date().addingTimeInterval(5)
        while !fits(window.frame) && Date() < deadline { Thread.sleep(forTimeInterval: 0.2) }
        let got = window.frame
        guard fits(got) else {
            XCTFail("Wrong hinge pose. This test expects \(pose), a window of \(Int(want.width)) x \(Int(want.height)) pt. The window is \(Int(got.width)) x \(Int(got.height)) pt. Set the pose with the hinge command, then run again.", file: file, line: line)
            return false
        }
        return true
    }
}

/// One kept screenshot of the app window per Duo test, for the duo-ui CI run to export from the result bundle.
/// `launchedOnSeed` records the app, and each Duo class calls `keep` from tearDown. XCTest screenshots may come back black on the Duo
/// simulator (see `keepShot`), so the exported images show whether this route works.
@MainActor
enum DuoShot {
    static var app: XCUIApplication?

    /// Attaches the window of the app the test launched, kept past the run. Attaches nothing when the app is gone, so a crash
    /// shows as the test's own failure and tearDown adds none.
    static func keep(name: String) {
        let launched = Self.app
        Self.app = nil
        guard let launched, launched.state == .runningForeground, launched.window.exists else { return }
        let shot = XCTAttachment(screenshot: launched.window.screenshot())
        shot.name = "\(name) window"
        shot.lifetime = .keepAlways
        XCTContext.runActivity(named: "\(name) window") { $0.add(shot) }
    }
}

extension XCTestCase {
    /// Holds the screen for the run script's shot. XCTest's own screenshots and recordings come back black on the Duo
    /// simulator, so the script watches for the marker and captures the display with `simctl io` while the test waits.
    /// Off unless the run sets TEST_RUNNER_DUO_SHOTS.
    func keepShot(_ app: XCUIApplication, _ name: String) {
        guard ProcessInfo.processInfo.environment["DUO_SHOTS"] != nil else { return }
        print("DUO-SHOT \(name)")
        Thread.sleep(forTimeInterval: 4)
    }
}

extension XCUIApplication {
    /// The custom tab bar of the open Duo.
    var duoBar: XCUIElement { byID("duo-tab-bar") }

    func byID(_ id: String) -> XCUIElement { element(id) }

    func elements(prefix: String) -> [XCUIElement] {
        descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).allElementsBoundByIndex
    }

    /// The first element whose identifier starts with `prefix`. It resolves when used, so a caller can wait for it.
    func firstElement(prefix: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
    }

    /// Of every element whose identifier starts with one of `prefixes`: how many exist, and the identifiers whose frame
    /// reaches more than 1 pt into the fold strip (the window's middle, `foldMargin` each side). A caller asserts
    /// `seen > 0` too, so a scan that found nothing cannot pass.
    func partsInFoldStrip(prefixes: [String]) -> (seen: Int, inStrip: [String]) {
        let win = window.frame
        let lo = win.midX - DuoMetrics.foldMargin, hi = win.midX + DuoMetrics.foldMargin
        var seen = 0
        var inStrip: [String] = []
        for prefix in prefixes {
            for part in elements(prefix: prefix) {
                seen += 1
                let f = part.frame
                if min(f.maxX, hi) - max(f.minX, lo) > 1 { inStrip.append("\(part.identifier) \(f)") }
            }
        }
        return (seen, inStrip)
    }
}

extension XCTestCase {
    /// Waits for `element`, then checks its frame lies on `page` of the flat Duo: between the window's left edge and the fold strip,
    /// or between the strip and the window's right edge.
    @MainActor func expect(_ element: XCUIElement, on page: DuoPage, in app: XCUIApplication, _ what: String,
                           file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(what) is missing", file: file, line: line)
        let win = app.window.frame, f = element.frame, tol = DuoMetrics.tolerance, margin = DuoMetrics.foldMargin
        switch page {
        case .left:
            XCTAssertGreaterThanOrEqual(f.minX, win.minX - tol, "\(what) starts left of the window: \(f)", file: file, line: line)
            XCTAssertLessThanOrEqual(f.maxX, win.midX - margin + tol, "\(what) is not on the left page, it reaches \(f.maxX) pt: \(f)", file: file, line: line)
        case .right:
            XCTAssertGreaterThanOrEqual(f.minX, win.midX + margin - tol, "\(what) is not on the right page, it starts at \(f.minX) pt: \(f)", file: file, line: line)
            XCTAssertLessThanOrEqual(f.maxX, win.maxX + tol, "\(what) runs past the window's right edge: \(f)", file: file, line: line)
        }
    }

    /// A page that keeps the full width: `element` starts left of the fold strip, ends right of it, and covers most of the window.
    @MainActor func expectSpansFold(_ element: XCUIElement, in app: XCUIApplication, _ what: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        let win = app.window.frame, f = element.frame
        XCTAssertLessThan(f.minX, win.midX - DuoMetrics.foldMargin, "the \(what) starts right of the fold", file: file, line: line)
        XCTAssertGreaterThan(f.maxX, win.midX + DuoMetrics.foldMargin, "the \(what) stops at the fold", file: file, line: line)
        XCTAssertGreaterThan(f.width, win.width * 0.9, "the \(what) is not full width", file: file, line: line)
    }

    /// Waits for `element`, then checks its frame lies on `page` of the stacked Duo: above the fold strip, or below it.
    /// The fold runs across the window (DuoMetrics.foldMargin each side of its middle).
    @MainActor func expectStacked(_ element: XCUIElement, on page: DuoStackedPage, in app: XCUIApplication, _ what: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(what) is missing", file: file, line: line)
        let win = app.window.frame, f = element.frame, tol = DuoMetrics.tolerance, margin = DuoMetrics.foldMargin
        switch page {
        case .top:
            XCTAssertLessThanOrEqual(f.maxY, win.midY - margin + tol, "\(what) is not on the top page, it reaches \(f.maxY) pt: \(f)", file: file, line: line)
        case .bottom:
            XCTAssertGreaterThanOrEqual(f.minY, win.midY + margin - tol, "\(what) is not on the bottom page, it starts at \(f.minY) pt: \(f)", file: file, line: line)
        }
    }
}
