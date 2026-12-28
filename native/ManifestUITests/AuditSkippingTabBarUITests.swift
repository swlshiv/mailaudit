// Accessibility audit that skips what the tab bar covers (lane N8, native-build-lanes, N8 notes,
// owner ruling 2026-10-21, extended 2026-10-27 to every tab). The 225pt masthead pushes the 12-item fixture down,
// so the last rows sit under the glass tab bar and fail contrast there. The Packages audits and the Ledger,
// Orphaned and Tally tab audits call auditSkippingTabBar(), which skips an issue when its element shares any area with
// the bar or lies wholly below the window (owner item 148, pick b, 2026-11-06, audit-skips-measured-flags).
// Every other issue, and any issue with no element, still fails.
//
// The shared helper also skips a contrast finding under the Find pill (owner ruling 95 b): an element whose frame shares
// area with the pill's, read through isUnderFindPill and FindPillID. The helper reads the pill's frame itself and skips
// nothing when no pill is drawn, so the Ledger, Orphaned and Tally audits are unchanged. The pill is drawn on Packages
// only. Every skip the owner rules on lives here, in the shared area (audit-skips-measured-flags, owner item 99), except
// the disabled-element contrast that OrphanedUITests holds (inactiveContrast, ruled 2026-10-21).
// The helper's other ruled skips: skipMeasuredContrastFlags, the contrast skip on five named elements, and
// skipKeyboardPredictionCells, the system keyboard's cells in the two composer audits, and isRunningHeadTypeFlag, the
// Dynamic Type finding on the running head's two texts (owner item 160 a). The Tally audits call
// skipMeasuredContrastFlags. No skip covers the Tally meta line: its audit raises no finding
// (TallyUITests.testAccessibilityAuditTallyScreenWithATruncatedMetaLine). That test reads its skips back through
// auditNamingElements, which is auditSkippingTabBar with each failing issue named.
//
// This file also holds the narrowness proof. The app has no low-contrast element above the bar,
// so the on-device case moves the bar away and checks that the same issues now fail.
//
// Every key here is fake. The tests read no Keychain item.

import ManifestKit
import XCTest

/// The tab-bar skip, the owner's ruling of 2026-11-06 (item 148, pick b, audit-skips-measured-flags): true when any
/// element's frame shares any area with the bar, or lies wholly below the window's bottom edge. A finding with no
/// element, an empty frame, or a window or bar that did not resolve is never skipped on that side. An element that only
/// touches the bar's top edge shares no area, so it is kept.
func isUnderTabBar(_ element: CGRect?, bar: CGRect, window: CGRect) -> Bool {
    guard let element, !element.isEmpty else { return false }
    return !bar.intersection(element).isEmpty || (!window.isEmpty && element.minY >= window.maxY)
}

/// The contrast skip the owner ruled on (decision audit-skips-measured-flags): the Orphaned mini buttons Cancel, Edit
/// and Discard, the Tally "left" line, and the done line's detail text (owner item 45 a, 2026-11-08), whose colours
/// measure above the floor but flag in the audit. It skips an issue only when the audit type is contrast AND the element's
/// accessibility identifier is a ruled one: `orphaned-cancel` exactly, or the prefix `discard:`, `orphaned-edit:`,
/// `tally-left:` or `PackageCard.doneDetailIDPrefix` (the id of the envelope, the product name or the item key follows).
/// The done-detail prefix is read from the product constant, never copied. It never reads a label.
func isMeasuredContrastFlag(_ type: XCUIAccessibilityAuditType, identifier: String?) -> Bool {
    guard type == .contrast, let identifier else { return false }
    return identifier == "orphaned-cancel"
        || ["discard:", "orphaned-edit:", "tally-left:", PackageCard.doneDetailIDPrefix].contains(where: identifier.hasPrefix)
}

/// The ruled: closure of auditSkippingTabBar (the skipping: closure of auditNamingElements), over a real audit issue.
@MainActor func skipMeasuredContrastFlags(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
    isMeasuredContrastFlag(issue.auditType, identifier: issue.element?.identifier)
}

/// The Find pill skip's test-side entry (owner ruling 95 b). The product rule (ManifestKit, FindPillSkip.swift) takes a Bool for
/// the contrast type, since XCUIAccessibilityAuditType is XCTest's and the app links no XCTest. This reads the type and passes
/// the answer, so the shared helper and the on-frame cases call the same rule.
func isUnderFindPill(_ type: XCUIAccessibilityAuditType, identifier: String?, element: CGRect?, pill: CGRect?) -> Bool {
    isUnderFindPill(contrast: type == .contrast, identifier: identifier, element: element, pill: pill)
}

/// The system keyboard's prediction cell, which the app does not draw (decision audit-skips-measured-flags). The
/// audit reports it with no identifier and no label, and names its class only in the detailed description:
/// "This TUIPredictionViewCell is missing useful accessibility information." So it matches on that text, as one whole
/// word, and ignores the audit type: the ruling skips every type on this element. A class that only contains the name
/// does not match. Only the two composer audits use it (OrphanedUITests.composerAuditSkips).
func isKeyboardPredictionCell(detail: String) -> Bool {
    detail.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).contains("TUIPredictionViewCell")
}

/// The ruled: closure of auditSkippingTabBar (the skipping: closure of auditNamingElements), over a real audit issue.
@MainActor func skipKeyboardPredictionCells(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
    isKeyboardPredictionCell(detail: issue.detailedDescription)
}

/// The Dynamic Type skip on the running head's two texts, its title and its figure (owner, page item 160 a, 2026-12-04 22:22 CST;
/// decision audit-skips-measured-flags). The head holds 46 pt and the audit reports Dynamic Type on its two texts. They carry no
/// identifier, so the rule reads both the frame and the words: the element lies wholly inside the head's frame, is shorter than
/// it, and its label is non-empty and part of the head's own label (the head combines its title and figure). A text that scrolls
/// under the head, the head's own element, and every other type stay audited. `head` and `headLabel` are the frame and the label of
/// the `running-head` element, nil when none is on screen.
func isRunningHeadTypeFlag(_ type: XCUIAccessibilityAuditType, element: CGRect?, label: String?, head: CGRect?, headLabel: String?) -> Bool {
    guard type == .dynamicType, let element, let head, let label, let headLabel, !element.isEmpty, !head.isEmpty,
          !label.isEmpty, headLabel.range(of: label, options: .caseInsensitive) != nil else { return false }
    return element.height < head.height - 1 && head.insetBy(dx: -0.5, dy: -0.5).contains(element)
}

/// The element is on screen and its frame is at least 44pt each way: the hit region of every control the owner taps.
/// A frame comes back with float noise (a minHeight 44 row reads 43.99999999999997), so the floor has a thousandth
/// of a point of slack. A real miss is a third of a point or more short. OrphanedUITests and PackageStampUITests call it.
@MainActor func assertHitRegion(_ e: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(e.waitForExistence(timeout: UIWait.hang), "\(what) is not on screen", file: file, line: line)
    let f = e.frame
    XCTAssertGreaterThanOrEqual(f.width, 44 - 0.001, "\(what) is \(f.width)pt wide, under 44pt", file: file, line: line)
    XCTAssertGreaterThanOrEqual(f.height, 44 - 0.001, "\(what) is \(f.height)pt high, under 44pt", file: file, line: line)
}

/// The calls one audit is made of, in order. A call takes one screenshot when it starts, and contrast and element
/// detection judge that picture at the frames the elements have later in the call. The text-size checks move the screen
/// inside a call, so in one call with them the pixel checks read the wrong pixels and flag colours that pass (measured
/// 2026-11-29: the same boxes read 0.00 to 2.44 on the old picture and 4.51 or more on a later one). So the pixel
/// checks run first, in a call of their own, then every other type. No type is left out, and no call is empty.
func auditPasses(_ types: XCUIAccessibilityAuditType) -> [XCUIAccessibilityAuditType] {
    let pixels: XCUIAccessibilityAuditType = [.contrast, .elementDetection]
    return [types.intersection(pixels), types.subtracting(pixels)].filter { !$0.isEmpty }
}

extension XCUIApplication {
    /// The top of the band a list scrolls in: the status bar's foot, or the window's top when no status bar resolves.
    /// The status bar is not in the app's accessibility tree on the simulator runs so far, so this reads the window's
    /// top there, above the real band, where a list's first frame and a pinned running head sit. Only
    /// reveal(whole:) reads it. It is not the masthead's top, which is a container's union frame and starts below the
    /// masthead's own padding.
    var listTop: CGFloat {
        max(windows.firstMatch.frame.minY, statusBars.firstMatch.exists ? statusBars.firstMatch.frame.maxY : 0)
    }

    /// The Find pill's frame, the container `find-pill` (FindPill.swift), or nil when no pill is drawn on this screen.
    var findPillFrame: CGRect? {
        let pill = descendants(matching: .any).matching(identifier: FindPillID.pill).firstMatch
        return pill.exists && !pill.frame.isEmpty ? pill.frame : nil
    }

    /// The bottom of the band a list scrolls in: the top of the Find pill when one is drawn, else the top of the bar
    /// the list ends on. That bar is the system tab bar, or on the open Duo the custom bar (DuoMetrics.pill sits above it).
    /// The flat Duo hides the system bar (DuoSystemBar), so tabBars has no match there. The list ends above the pill, so a
    /// drag that starts on the pill moves nothing (a measured fact of XCTest, not a ruling), and a row under the pill is not free to read (the contrast skip, owner ruling 95 b).
    var listBottom: CGFloat {
        let bar = tabBars.firstMatch.exists ? tabBars.firstMatch.frame.minY
            : duoBar.exists ? duoBar.frame.minY
            : windows.firstMatch.frame.maxY
        return findPillFrame.map { min(bar, $0.minY) } ?? bar
    }

    /// Whether a tap on `element` reaches it: it exists, it is hittable, no tab bar covers its middle, and no Find pill covers its frame. XCTest reports an
    /// element under the pill as hittable, yet the pill takes the tap, so an overlap counts as not reachable. The pill's own
    /// container, field and clear control are exempt, since a tap on them is the point. reveal and ScreenKit.tap read this.
    func isReachable(_ element: XCUIElement) -> Bool {
        guard element.exists && element.isHittable else { return false }
        // XCTest also reports an element under the translucent tab bar as hittable, and the bar takes the tap and switches the
        // tab. The bar's own buttons are exempt, since a tap on them is the point.
        let bar = tabBars.firstMatch.exists ? tabBars.firstMatch : duoBar
        if bar.exists, bar.frame.contains(CGPoint(x: element.frame.midX, y: element.frame.midY)),
           !bar.buttons.allElementsBoundByIndex.contains(where: { $0.frame == element.frame }) {
            return false
        }
        guard let pill = findPillFrame, ![FindPillID.pill, FindPillID.field, FindPillID.clear].contains(element.identifier) else {
            return true
        }
        return pill.intersection(element.frame).isEmpty
    }

    /// Where reveal's drags start across: the strip left of the cards, inside the tab bar's width. A drag that starts on a
    /// control can end as its tap (a chip is picked, with no tap made), and the window's middle is on the chip row. nil on the
    /// Duo, which has no system tab bar, where the window's middle stays.
    var dragX: CGFloat? { tabBars.firstMatch.exists ? tabBars.firstMatch.frame.minX + 8 : nil }

    /// The least a drag travels. A drag under the scroll view's slop (about 10 pt) is a tap on whatever lies at its start, so a
    /// step that asks for a few points would press a line instead of moving the list. 24 pt moved the list 14 pt (measured).
    static let leastDrag: CGFloat = 24

    /// One drag up a list, from `from` to `to` in screen points, at `x` (the window's middle by default). It holds before it
    /// lifts, so it has no fling. It runs in the window's space: on the open Duo, app coordinates land on the outer display.
    /// A drag of less than `leastDrag` travels that far, in the direction asked (up when `to` is `from`).
    func dragUp(from: CGFloat, to: CGFloat, x: CGFloat? = nil) {
        let w = windows.firstMatch
        let dx = (x ?? w.frame.midX) - w.frame.minX
        func at(_ y: CGFloat) -> XCUICoordinate {
            w.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: dx, dy: y - w.frame.minY))
        }
        let travel = max(abs(from - to), Self.leastDrag)
        at(from).press(forDuration: 0.05, thenDragTo: at(to > from ? from + travel : from - travel), withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// The one scroll helper of these tests. Plain: scroll up until the element is reachable (isReachable), at most 5 times.
    /// A lazy list mounts a row only near the screen, so an element not there yet is scrolled toward, a second at a time.
    /// `whole`: for a test that records frames before a tap. A tap on an element that is off screen scrolls the
    /// list and moves every frame, so the element must lie fully between the status bar and listBottom first.
    /// It drags the list by the measured gap, at least `leastDrag` (a drag that holds before it lifts has no fling, so it
    /// overshoots by no more than that floor), then waits until the element's frame stops changing. A drag can start on a control, so a
    /// caller reads its at-rest state after this call, never before.
    func reveal(_ element: XCUIElement, whole: Bool = false) {
        guard whole else {
            // Plain: with no Find pill drawn, the scroll is swipeUp, as it was. With a pill, XCTest picks swipeUp's start, and a
            // start on the pill moves nothing, so the drag starts 40 pt above listBottom. A covered element moves by its own gap,
            // or the least drag when that is more, so it clears listBottom and the screen stays as near rest as it can. Any other element moves half a band.
            var swipes = 0
            while !isReachable(element) && swipes < 5 {
                if findPillFrame == nil {
                    swipeUp()
                } else {
                    let top = listTop, bottom = listBottom
                    if element.exists && element.frame.maxY > bottom {
                        // 1 pt clear of the pill's top edge, so float noise cannot leave the element under it
                        let gap = element.frame.maxY - bottom + 1
                        dragUp(from: bottom - 40, to: bottom - 40 - min(gap, bottom - top - 80), x: dragX)
                    } else {
                        dragUp(from: bottom - 40, to: bottom - 40 - (bottom - top - 80) / 2, x: dragX)
                    }
                }
                swipes += 1
            }
            return
        }
        guard element.waitForExistence(timeout: UIWait.hang), tabBars.firstMatch.exists || duoBar.exists else {
            XCTFail("reveal: the element or the bar is missing")
            return
        }
        let top = listTop
        let bottom = listBottom
        func inView() -> Bool { element.frame.minY >= top && element.frame.maxY <= bottom }
        func settle() {
            var last = element.frame
            _ = UIWait.until {
                Thread.sleep(forTimeInterval: 0.1)  // time-pinned-ok: one step between looks
                let now = element.frame
                if now == last { return true }
                last = now
                return false
            }
        }
        for _ in 0..<5 where !inView() {
            let gap = element.frame.midY - (top + bottom) / 2  // above zero: the list must move up
            let span = bottom - top - 80
            let from = gap > 0 ? bottom - 40 : top + 40
            let to = from - max(-span, min(span, gap))
            dragUp(from: from, to: to, x: dragX)
            settle()
        }
        settle()
        XCTAssertTrue(inView(), "reveal: the element ends at \(element.frame), outside the free band \(top) to \(bottom)")
    }

    /// True when the run turned audits on (TEST_RUNNER_MANIFEST_UI_AUDIT=1).
    static var auditsOn: Bool { ProcessInfo.processInfo.environment["MANIFEST_UI_AUDIT"] == "1" }

    /// The audit, one call per entry of auditPasses, each with the same handler.
    func auditContrastFirst(for types: XCUIAccessibilityAuditType = .all,
                            _ handler: @escaping (XCUIAccessibilityAuditIssue) throws -> Bool) throws {
        // Off by default (decision audit-skips-measured-flags): no audit call is made, and the test goes on with its other checks.
        guard Self.auditsOn else { return }
        for pass in auditPasses(types) { try performAccessibilityAudit(for: pass, handler) }
    }

    /// The accessibility audit, minus every issue whose element touches the tab bar or lies below the window
    /// (isUnderTabBar). The issues it skips and the issues it fails come back as text. `bar` and `window` replace the
    /// tab bar's and the window's frames, for the narrowness test. With `record: false` no issue is recorded, so a test
    /// can read them.
    /// `ruled` is another skip the owner ruled on, such as skipMeasuredContrastFlags. An issue it accepts is left
    /// out and is not counted in `skipped`, which means "under the bar" only. It comes back in `ruled` instead.
    /// `pill` replaces the Find pill's frame (findPillFrame), for the moves-away test. An issue the pill rule accepts
    /// (isUnderFindPill) comes back in `pillSkipped`, never in `skipped`. The bar rule runs first.
    @discardableResult
    func auditSkippingTabBar(bar override: CGRect? = nil, window windowOverride: CGRect? = nil, pill pillOverride: CGRect? = nil,
                             record: Bool = true, ruled: ((XCUIAccessibilityAuditIssue) -> Bool)? = nil) throws
        -> (skipped: [String], failing: [String], ruled: [String], pillSkipped: [String])
    {
        guard Self.auditsOn else { return ([], [], [], []) }
        let tabBar = tabBars.firstMatch
        let bar = try XCTUnwrap(tabBar.waitForExistence(timeout: UIWait.hang) ? override ?? tabBar.frame : nil, "the tab bar is missing")
        let window = windowOverride ?? windows.firstMatch.frame
        let pill = pillOverride ?? findPillFrame
        var skipped: [String] = [], failing: [String] = [], ruledText: [String] = [], pillText: [String] = []
        try auditContrastFirst { issue in
            let frame = issue.element?.frame
            let text = "\(issue.compactDescription) | id=\(issue.element?.identifier ?? "nil") label=\(issue.element?.label ?? "nil") | frame=\(frame.map(String.init(describing:)) ?? "nil") | bar=\(bar) | window=\(window)"
            if isUnderTabBar(frame, bar: bar, window: window) {
                print("AUDIT-SKIP \(text)")
                skipped.append(text)
                return true
            }
            if isUnderFindPill(issue.auditType, identifier: issue.element?.identifier, element: frame, pill: pill) {
                print("AUDIT-PILL \(text)")
                pillText.append(text)
                return true
            }
            if ruled?(issue) == true {
                print("AUDIT-RULED \(text)")
                ruledText.append(text)
                return true
            }
            print("AUDIT-FAIL \(text)")
            failing.append(text)
            return !record
        }
        return (skipped, failing, ruledText, pillText)
    }

    /// The whole audit with each failing issue named by its element: a bare performAccessibilityAudit() fails with
    /// "Contrast failed" and the result bundle does not say which element (palette-tokens-contrast-floor). It is
    /// auditSkippingTabBar with `skipping` as its `ruled:` skip, so the tab-bar skip and the AUDIT-* log lines have one
    /// home. An issue the handler accepts is never recorded by the audit itself, and the assertion below is the only
    /// failure. It returns the text of every issue let through, under the bar, under the Find pill or ruled, so a test can
    /// prove that no skip covers an element (the Tally meta line). The default `skipping` adds none.
    @discardableResult
    func auditNamingElements(skipping skip: @escaping (XCUIAccessibilityAuditIssue) -> Bool = { _ in false },
                             file: StaticString = #filePath, line: UInt = #line) throws -> [String] {
        let result = try auditSkippingTabBar(record: false, ruled: skip)
        XCTAssertEqual(result.failing, [], "the audit flagged these elements", file: file, line: line)
        return result.skipped + result.pillSkipped + result.ruled
    }
}

@MainActor
final class AuditSkippingTabBarUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// A bar frame no element can reach.
    static let farAway = CGRect(x: 0, y: -10_000, width: 400, height: 100)

    private func launchedPackages() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed"]
        app.launch()
        app.tabBars.buttons["Packages"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "masthead").firstMatch.waitForExistence(timeout: UIWait.hang), "masthead is missing")
        return app
    }

    // MARK: the audits are off unless the run turns them on (decision audit-skips-measured-flags)

    /// No audit runs by default: the shared entry, auditContrastFirst, returns before it calls performAccessibilityAudit, so no
    /// handler sees an issue and the test goes on with its other checks. The run turns audits on with
    /// TEST_RUNNER_MANIFEST_UI_AUDIT=1, and this case then does not apply.
    func testNoAuditRunsUnlessTheRunTurnsAuditsOn() throws {
        try XCTSkipIf(XCUIApplication.auditsOn, "the run turned audits on")
        let app = launchedPackages()
        var sawIssue = false
        XCTAssertNoThrow(try app.auditContrastFirst { _ in sawIssue = true; return true })
        XCTAssertFalse(sawIssue, "an audit issue reached its handler with audits off")
    }

    // MARK: the calls of one audit (measurements/audit-contrast-sampling)

    /// Contrast and element detection judge the screenshot taken when their call starts. The text-size checks move the
    /// screen, so the pixel checks run first, in a call of their own, and no check type is left out.
    func testThePixelChecksRunFirstInACallOfTheirOwn() {
        let pixels: XCUIAccessibilityAuditType = [.contrast, .elementDetection]
        let passes = auditPasses(.all)
        XCTAssertEqual(passes.count, 2, "a whole audit is two calls")
        XCTAssertEqual(passes.first, pixels, "the first call holds the pixel checks alone")
        XCTAssertTrue(passes.last?.isDisjoint(with: pixels) == true, "a pixel check runs beside the checks that move the screen")
        XCTAssertEqual(passes.reduce(into: XCUIAccessibilityAuditType()) { $0.formUnion($1) }, .all, "the two calls drop a check type")
    }

    /// A one-sided choice of types stays one call, and no call is empty.
    func testAOneSidedAuditStaysOneCall() {
        XCTAssertEqual(auditPasses(.contrast), [.contrast])
        XCTAssertEqual(auditPasses(.textClipped), [.textClipped])
        XCTAssertEqual(auditPasses([.textClipped, .dynamicType]), [[.textClipped, .dynamicType]])
        XCTAssertEqual(auditPasses([.contrast, .textClipped]), [.contrast, .textClipped])
    }

    // MARK: the bar skip, on frames
    //
    // The owner ruling of 2026-10-28 16:40 CDT (audit-skips-measured-flags, waiting item 34) replaced the old
    // more-than-half cover rule: 1/4 under the bar and exactly half under it were kept before, and are skipped now.

    /// A phone window, and the bar at its foot.
    static let window = CGRect(x: 0, y: 0, width: 375, height: 852)
    static let bar = CGRect(x: 0, y: 770, width: 375, height: 82)
    /// A window taller than anything can lie below, so only the bar can skip an issue.
    static let tallWindow = CGRect(x: 0, y: 0, width: 400, height: 100_000)

    private func skipped(_ element: CGRect?, bar: CGRect = AuditSkippingTabBarUITests.bar,
                         window: CGRect = AuditSkippingTabBarUITests.window) -> Bool {
        isUnderTabBar(element, bar: bar, window: window)
    }

    func testTheBarSkipCoversAnyOverlapWithTheBar() {
        XCTAssertTrue(skipped(CGRect(x: 20, y: 790, width: 100, height: 20)), "an element inside the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 760, width: 100, height: 40)), "3/4 under the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 750, width: 100, height: 40)), "exactly half under the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 740, width: 100, height: 40)), "1/4 under the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 750, width: 100, height: 21)), "1pt of the element inside the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 760, width: 100, height: 100)), "an element that spans the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 790, width: 100, height: 20), window: .zero), "a window that did not resolve")
    }

    func testTheBarSkipCoversWhatLiesWhollyBelowTheWindow() {
        XCTAssertTrue(skipped(CGRect(x: 20, y: 860, width: 100, height: 20)), "an element below the window and the bar")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 852, width: 100, height: 20)), "an element that starts at the window's bottom edge")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 5_000, width: 100, height: 20), bar: Self.farAway), "far below, with the bar elsewhere")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 860, width: 100, height: 20), bar: .zero), "below the window, with a bar that did not resolve")
        XCTAssertTrue(skipped(CGRect(x: 20, y: 860, width: 100, height: 20), bar: .null), "below the window, with a null bar")
    }

    func testTheBarSkipKeepsWhatIsAboveTheBarAndWhatHasNoFrame() {
        // kept: clear of the bar and inside the window
        XCTAssertFalse(skipped(CGRect(x: 20, y: 700, width: 100, height: 20)), "an element above the bar")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 749, width: 100, height: 20)), "an element 1pt above the bar")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 750, width: 100, height: 20)), "an element that only touches the bar's top edge")
        XCTAssertFalse(skipped(CGRect(x: 20, y: -50, width: 100, height: 20)), "an element above the window")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 790, width: 100, height: 20), bar: Self.farAway), "an element in the window with the bar elsewhere")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 840, width: 100, height: 40), bar: Self.farAway), "an element that crosses the window's bottom edge")
        // kept: no element, or no frame
        XCTAssertFalse(skipped(nil), "a finding with no element")
        XCTAssertFalse(skipped(CGRect.zero), "a zero frame")
        XCTAssertFalse(skipped(CGRect.null), "a null frame")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 790, width: 100, height: 0)), "an element inside the bar with no height")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 790, width: 0, height: 20)), "an element inside the bar with no width")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 900, width: 0, height: 0)), "an empty frame below the window")
        // kept: a bar or a window that did not resolve skips nothing on its side
        XCTAssertFalse(skipped(CGRect(x: 20, y: 790, width: 100, height: 20), bar: .zero), "a bar that did not resolve")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 790, width: 100, height: 20), bar: .null), "a null bar")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 100, width: 100, height: 20), window: .zero), "a window that did not resolve")
        XCTAssertFalse(skipped(CGRect(x: 20, y: 100, width: 100, height: 20), window: .null), "a null window")
    }

    // MARK: the running head's type skip

    /// The rule on its inputs (a real issue has no public init). Only the Dynamic Type finding on a text wholly inside the running
    /// head, whose label is part of the head's, is skipped. The head's own element, a text under the head with another label, an empty
    /// label, a text below it, and every other audit type on its texts still fail.
    func testTheTypeSkipNamesOnlyTheRunningHeadTexts() {
        let head = CGRect(x: 0, y: 60, width: 402, height: 46)
        let words = "MANIFEST, 0/14 · $67.50"
        let title = CGRect(x: 46, y: 75.7, width: 110, height: 18.7)
        let figure = CGRect(x: 299.7, y: 78.5, width: 86.3, height: 13)
        func skipped(_ type: XCUIAccessibilityAuditType = .dynamicType, _ element: CGRect? = nil, _ label: String? = "MANIFEST",
                     head: CGRect? = head, headLabel: String? = words) -> Bool {
            isRunningHeadTypeFlag(type, element: element ?? title, label: label, head: head, headLabel: headLabel)
        }
        XCTAssertTrue(skipped(), "Dynamic Type on the head's title")
        XCTAssertTrue(skipped(.dynamicType, figure, "0/14 · $67.50"), "Dynamic Type on the head's figure")
        XCTAssertFalse(skipped(.dynamicType, head, words), "Dynamic Type on the head itself")
        XCTAssertFalse(skipped(.dynamicType, title, "3 stamped"), "Dynamic Type on a text under the head, with another label")
        XCTAssertFalse(skipped(.dynamicType, title, ""), "an empty label")
        XCTAssertFalse(skipped(.dynamicType, title, nil), "no label")
        XCTAssertFalse(skipped(.dynamicType, CGRect(x: 28, y: 130, width: 82, height: 18), "MANIFEST"), "a text below the head")
        XCTAssertFalse(skipped(head: nil), "no head on screen")
        XCTAssertFalse(skipped(headLabel: nil), "a head with no label")
        XCTAssertFalse(isRunningHeadTypeFlag(.dynamicType, element: nil, label: "MANIFEST", head: head, headLabel: words), "no element")
        XCTAssertFalse(skipped(.contrast), "contrast on the head's title")
        XCTAssertFalse(skipped(.textClipped, figure, "0/14 · $67.50"), "clipped text on the head's figure")
    }

    // MARK: the measured contrast skip, on identifiers

    /// A real issue has no public init, so the rule is checked on its two inputs. Contrast on the ruled elements is
    /// skipped. Contrast anywhere else, and every other audit type on a ruled element, still fails.
    func testTheContrastSkipNamesOnlyTheRuledElements() {
        // skipped
        XCTAssertTrue(isMeasuredContrastFlag(.contrast, identifier: "orphaned-cancel"), "contrast on the composer's Cancel")
        XCTAssertTrue(isMeasuredContrastFlag(.contrast, identifier: "discard:env-1-abc"), "contrast on an envelope's Discard")
        XCTAssertTrue(isMeasuredContrastFlag(.contrast, identifier: "orphaned-edit:env-1-abc"), "contrast on an envelope's Edit")
        XCTAssertTrue(isMeasuredContrastFlag(.contrast, identifier: "tally-left:Lightning Bolt"), "contrast on a Tally row's left line")
        XCTAssertTrue(isMeasuredContrastFlag(.contrast, identifier: PackageCard.detailID(key: "A1|0|pLightningBolt", state: .done)),
                      "contrast on a done line's detail, the id the product gives it")
        // kept: contrast on another element
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "orphaned-save"), "contrast on Save, outside the ruling")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "tally-row:Lightning Bolt"), "contrast on a Tally row")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "tally-toggle:Lightning Bolt"), "contrast on a Tally row's toggle")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "orphaned-cancel-2"), "an identifier that only starts like Cancel")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "orphaned-edit"), "an Edit identifier with no envelope id")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "tally-leftover:x"), "an identifier that only starts like the left line")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "x-discard:1"), "an identifier that only contains the Discard prefix")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "x-orphaned-edit:1"), "an identifier that only contains the Edit prefix")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "x-tally-left:1"), "an identifier that only contains the left-line prefix")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "done-detail"), "the detail prefix without its colon")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "done-detailx:A1"), "an identifier that only starts like the detail prefix")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "x-done-detail:1"), "an identifier that only contains the detail prefix")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: PackageCard.detailID(key: "A1|0|pLightningBolt", state: .open)),
                       "an open line's detail carries no id, so it is kept")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "Discard"), "a label is not an identifier")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: "Edit"), "the Edit label is not an identifier")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: ""), "an element with no identifier")
        XCTAssertFalse(isMeasuredContrastFlag(.contrast, identifier: nil), "an issue with no element")
        // kept: another audit type on a ruled element
        for type in [XCUIAccessibilityAuditType.textClipped, .hitRegion, .dynamicType, .sufficientElementDescription] {
            for id in ["orphaned-cancel", "discard:env-1-abc", "orphaned-edit:env-1-abc", "tally-left:Lightning Bolt",
                       PackageCard.detailID(key: "A1|0|pLightningBolt", state: .done)] {
                XCTAssertFalse(isMeasuredContrastFlag(type, identifier: id), "audit type \(type.rawValue) on \(id)")
            }
        }
    }

    // MARK: the keyboard skip, on the issue's text

    /// The keyboard's prediction cell is skipped by the class its detailed description names, as one whole word.
    /// Another class, a class that only contains the name, and an issue with no text still fail. The audit type
    /// is not an input: a ruled cell is skipped under every type (audit-skips-measured-flags).
    func testTheKeyboardSkipNamesOnlyThePredictionCell() {
        // skipped: the text the audit raised on 2026-10-27, and the same cell under another audit type
        XCTAssertTrue(isKeyboardPredictionCell(detail: "This TUIPredictionViewCell is missing useful accessibility information."),
                      "the prediction cell, as the audit reported it")
        XCTAssertTrue(isKeyboardPredictionCell(detail: "Contrast failed for TUIPredictionViewCell"), "another audit type on the same cell")
        // kept: the app's own element, the container, another part of the keyboard, a look-alike class
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This SwiftUI.AccessibilityNode is missing useful accessibility information."),
                       "the app's own element with the same sentence")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "Element has no description"), "the short text, which names no class")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This TUIPredictionView is missing useful accessibility information."),
                       "the prediction bar, not its cell")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This UIKeyboardLayoutStar is missing useful accessibility information."),
                       "the keys of the keyboard")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This TUIPredictionViewCellX is missing useful accessibility information."),
                       "a class that only starts with the name")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This MyTUIPredictionViewCell is missing useful accessibility information."),
                       "a class that only ends with the name")
        XCTAssertFalse(isKeyboardPredictionCell(detail: "This tuipredictionviewcell is missing useful accessibility information."),
                       "the name in another case")
        XCTAssertFalse(isKeyboardPredictionCell(detail: ""), "an issue with no text")
    }

    // MARK: the Find pill skip, on frames
    //
    // The shared helper applies this rule to every Packages audit (owner ruling 95 b). Contrast is skipped on an element whose
    // frame shares area with the pill's frame. The pill's own field and clear control stay audited, and so does every other
    // audit type. No other audit type is skipped under the pill.

    /// A Find pill on a phone window: its top edge 731 pt down, 51 pt tall, so its bottom edge is at 782.
    static let pill = CGRect(x: 16, y: 731, width: 343, height: 51)

    private func underPill(_ element: CGRect?, type: XCUIAccessibilityAuditType = .contrast, identifier: String? = "stamp-button:C1",
                           pill: CGRect? = AuditSkippingTabBarUITests.pill) -> Bool {
        isUnderFindPill(type, identifier: identifier, element: element, pill: pill)
    }

    func testTheFindPillSkipCoversContrastThatOverlapsThePill() {
        XCTAssertTrue(underPill(CGRect(x: 20, y: 740, width: 100, height: 20)), "contrast inside the pill")
        XCTAssertTrue(underPill(CGRect(x: 20, y: 700, width: 100, height: 40)), "contrast across the pill's top edge")
        XCTAssertTrue(underPill(CGRect(x: 20, y: 770, width: 100, height: 40)), "contrast across the pill's bottom edge")
        XCTAssertTrue(underPill(CGRect(x: 20, y: 700, width: 100, height: 200)), "contrast on an element that spans the whole pill")
        XCTAssertTrue(underPill(CGRect(x: 20, y: 740, width: 100, height: 20), identifier: nil), "contrast on an element with no identifier")
    }

    func testTheFindPillSkipKeepsEveryOtherAuditType() {
        for type in [XCUIAccessibilityAuditType.textClipped, .hitRegion, .dynamicType, .sufficientElementDescription] {
            XCTAssertFalse(underPill(CGRect(x: 20, y: 740, width: 100, height: 20), type: type), "audit type \(type.rawValue) under the pill")
        }
    }

    func testTheFindPillSkipKeepsAnElementThatOnlyTouchesThePill() {
        XCTAssertFalse(underPill(CGRect(x: 20, y: 711, width: 100, height: 20)), "contrast that ends on the pill's top edge")
        XCTAssertFalse(underPill(CGRect(x: 20, y: 782, width: 100, height: 20)), "contrast that starts on the pill's bottom edge")
    }

    func testTheFindPillSkipKeepsAFindingWithNoElementOrNoPill() {
        XCTAssertFalse(underPill(nil, identifier: nil), "a finding with no element")
        XCTAssertFalse(underPill(CGRect(x: 20, y: 740, width: 100, height: 20), pill: nil), "no pill is drawn")
        XCTAssertFalse(underPill(CGRect(x: 20, y: 740, width: 100, height: 20), pill: .zero), "a pill frame that is empty")
        XCTAssertFalse(underPill(CGRect(x: 20, y: 740, width: 100, height: 20), pill: .null), "a null pill frame")
    }

    func testTheFindPillSkipKeepsItsOwnFieldAndClearControl() {
        XCTAssertFalse(underPill(CGRect(x: 20, y: 740, width: 300, height: 40), identifier: FindPillID.field), "contrast on the pill's field")
        XCTAssertFalse(underPill(CGRect(x: 300, y: 740, width: 44, height: 44), identifier: FindPillID.clear), "contrast on the pill's clear control")
    }

    // MARK: the same rule, on the device

    /// Moving the bar away and growing the window turn every skipped issue into a failure, so the rule hides nothing
    /// that an on-screen element clear of the bar would show. Skips when nothing sits under the bar or below the
    /// window, because the rule then hides nothing.
    func testTheSameIssuesFailOnceTheBarMovesAway() throws {
        let app = launchedPackages()

        let real = try app.auditSkippingTabBar(record: false)
        XCTAssertEqual(real.failing, [], "an issue outside the tab bar fails the Packages audit")
        try XCTSkipIf(real.skipped.isEmpty, "no audit issue sits under the tab bar, so the rule hides nothing")

        let away = try app.auditSkippingTabBar(bar: Self.farAway, window: Self.tallWindow, pill: Self.farAway, record: false)
        XCTAssertEqual(away.skipped, [], "a bar far from the screen and a tall window still skipped an issue")
        XCTAssertEqual(away.pillSkipped, [], "a Find pill far from the screen still skipped an issue")
        XCTAssertEqual(away.failing.count, real.skipped.count + real.pillSkipped.count + real.failing.count,
                       "the skipped issues did not all fail once the bar and the Find pill moved away and the window grew")
    }

    /// Moving the Find pill away turns every issue the pill rule skipped into a failure, so the pill rule hides nothing the
    /// screen would show. Skips when no issue sits under the pill, because the rule then hides nothing.
    func testTheSameIssuesFailOnceTheFindPillMovesAway() throws {
        let app = launchedPackages()

        let real = try app.auditSkippingTabBar(record: false)
        XCTAssertEqual(real.failing, [], "an issue outside the Find pill and the tab bar fails the Packages audit")
        try XCTSkipIf(real.pillSkipped.isEmpty, "no audit issue sits under the Find pill, so the rule hides nothing")

        let away = try app.auditSkippingTabBar(pill: Self.farAway, record: false)
        XCTAssertEqual(away.pillSkipped, [], "a Find pill far from the screen still skipped an issue")
        XCTAssertEqual(away.failing.count, real.failing.count + real.pillSkipped.count,
                       "the pill-skipped issues did not all fail once the pill moved away")
    }

    /// Orphaned's composer, open. The audit raises issues on it by itself, and the Orphaned composer audit has to skip
    /// them: Cancel's contrast flag (audit-skips-measured-flags, a bordered mini button flags in every container) and
    /// the contrast of the disabled Save. The Packages screen no longer raises one, so it cannot be the planted finding.
    /// These are the three steps OrphanedUITests runs (launch, openOrphaned, open the composer). They are repeated here
    /// because a test class cannot call another class's helpers, and moving the test there would change its id.
    private func launchedOrphanedComposer() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed"]
        app.launch()
        app.tabBars.buttons["Orphaned"].tap()
        let record = app.descendants(matching: .any).matching(identifier: "orphaned-record").firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: UIWait.hang), "the Orphaned view has no Record control")
        record.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "orphaned-input").firstMatch.waitForExistence(timeout: UIWait.hang),
                      "the composer did not open before the audit")
        return app
    }

    /// The filtered audit still records an issue outside the bar. The screen is a known one that raises issues (the open
    /// Orphaned composer), so the test proves the skip lets a real finding through. The bar is far away, so it covers
    /// nothing and every issue is outside it. The expected failure is strict, so the test goes red when the audit
    /// records nothing, as it does if the handler returns true for such an issue. It also goes red if the composer
    /// ever audits clean: the finding to plant is then another known one, not a looser check.
    func testAnIssueOutsideTheBarIsRecorded() throws {
        try XCTSkipUnless(XCUIApplication.auditsOn, "this case needs the audit to run; the run sets TEST_RUNNER_MANIFEST_UI_AUDIT=1")
        let app = launchedOrphanedComposer()
        continueAfterFailure = true  // the audit reports every issue it finds
        try XCTExpectFailure("an issue outside the tab bar fails the audit", strict: true) {
            try app.auditSkippingTabBar(bar: Self.farAway, window: Self.tallWindow, record: true)
        }
    }
}
