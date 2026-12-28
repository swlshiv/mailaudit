// Tally copy rows UI tests (step 4, tally-row-lists-its-copies, native-tally-copy-no-flags, no-layout-shift-under-pointer).
//
// A Tally copy is drawn by step 3's item line, lifted to take the line state, the title, the detail and the actions,
// so Packages and Tally call one view. The web draws the same ItemRow for a copy, and its stepper shows for qty > 1.
// Colour is pinned in ManifestKitTests (PackageCard.token); these tests pin what needs the screen.
//
// Red-first and NOT RUN by the test-author (another agent holds the one simulator, one-simulator-per-mac). The builder
// runs them red before building, then green. They compile against this branch and fail on a missing element.
//
// Contract the tests name (the builder implements it). On an open Tally row, a copy with qty > 1 carries the
// Packages stepper, with the Packages identifiers keyed by the copy's item key:
//   got-qty:<key>      the got/qty read-out. Its label is "0/2" at rest.
//   step-minus:<key>, step-plus:<key>   buttons.
// A copy with qty 1 has no stepper. The existing ids of TallyUITests (tally-row:, tally-toggle:, tally-copy:,
// tally-checkin:) stay as they are, so that suite keeps passing.
//
// The seed is the shared fixture. Brainstorm is two lines of qty 2 (A1|2 and B1|2). Lightning Bolt is three copies of 1.
// Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class TallyCopyStepperUITests: XCTestCase {
    static let brainstormA = "A1|2|pBrainstorm"
    static let boltA = "A1|0|pLightningBolt"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: helpers

    func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed", "-ManifestUITestWidth", "375"]
        app.launch()
        return app
    }

    func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// The Tally tab with one row open and its first copy on screen.
    func open(_ app: XCUIApplication, _ name: String, firstCopy: String) throws {
        let tab = app.tabBars.buttons["Tally"]
        XCTAssertTrue(tab.waitForExistence(timeout: UIWait.hang), "the Tally tab is missing")
        tab.tap()
        let toggle = element(app, "tally-toggle:\(name)")
        XCTAssertTrue(toggle.waitForExistence(timeout: UIWait.hang), "the header button tally-toggle:\(name) is missing")
        toggle.tap()
        let copy = element(app, "tally-copy:\(firstCopy)")
        XCTAssertTrue(copy.waitForExistence(timeout: UIWait.hang), "row \(name) did not list its copies")
        app.reveal(copy)
    }

    func wait(_ format: String, for el: XCUIElement, _ message: String) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: el)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: UIWait.hang), .completed, message)
    }

    /// A point on a copy's title, which leads its text.
    func titlePoint(_ copy: XCUIElement) -> CGPoint { CGPoint(x: copy.frame.minX + 10, y: copy.frame.minY + 8) }

    /// A point on a copy's order id, the last line of its text.
    func orderIDPoint(_ copy: XCUIElement) -> CGPoint { CGPoint(x: copy.frame.minX + 6, y: copy.frame.maxY - 5) }

    // MARK: the cases

    /// A copy of qty 2 has the Packages stepper under its detail line, and + and - move its count by one.
    func testACopyOfTwoHasTheStepper() throws {
        let app = launch()
        ScreenKit.showEverything(app, then: "Tally")  // a checked copy stays listed
        try open(app, "Brainstorm", firstCopy: Self.brainstormA)
        let key = Self.brainstormA
        // Scoped to the Tally row: Packages, the opening tab, draws the same stepper identifiers for this line.
        let tallyRow = element(app, "tally-row:Brainstorm")
        app.reveal(tallyRow, whole: true)
        func inRow(_ id: String) -> XCUIElement { tallyRow.descendants(matching: .any).matching(identifier: id).firstMatch }
        let readout = inRow("got-qty:\(key)")
        XCTAssertTrue(readout.waitForExistence(timeout: UIWait.hang), "the Brainstorm copy has no got/qty read-out")
        XCTAssertEqual(readout.label, "0/2", "the copy reads 0/2 at rest")
        let plus = inRow("step-plus:\(key)")
        let minus = inRow("step-minus:\(key)")
        XCTAssertTrue(plus.waitForExistence(timeout: UIWait.hang), "the Brainstorm copy has no + button")
        XCTAssertTrue(minus.waitForExistence(timeout: UIWait.hang), "the Brainstorm copy has no - button")
        XCTAssertEqual(plus.elementType, .button)
        XCTAssertEqual(minus.elementType, .button)

        plus.tap()
        wait("label == '1/2'", for: readout, "+ did not raise the copy to 1/2")
        minus.tap()
        wait("label == '0/2'", for: readout, "- did not lower the copy to 0/2")

        // A tap on the copy's text checks the whole copy in, and again takes it out.
        let copy = inRow("tally-copy:\(key)")
        ScreenKit.tap(app, at: titlePoint(copy))
        wait("label == '2/2'", for: readout, "a tap on the copy's title did not check it in")
        ScreenKit.tap(app, at: titlePoint(copy))
        wait("label == '0/2'", for: readout, "a second tap on the copy's title did not take it out")

        // The stepper's area and the order id take no row tap. Each step after a tap there would read otherwise had
        // that tap checked the copy in or out.
        ScreenKit.tap(app, at: CGPoint(x: readout.frame.midX, y: readout.frame.midY))
        plus.tap()
        wait("label == '1/2'", for: readout, "a tap on the got/qty figure toggled the copy: + after it did not read 1/2")
        ScreenKit.tap(app, at: CGPoint(x: (minus.frame.maxX + readout.frame.minX) / 2, y: minus.frame.midY))
        minus.tap()
        wait("label == '0/2'", for: readout, "a tap between - and the figure toggled the copy: - after it did not read 0/2")
        ScreenKit.tap(app, at: CGPoint(x: plus.frame.maxX + 30, y: plus.frame.midY))
        plus.tap()
        wait("label == '1/2'", for: readout, "a tap right of + in the stepper's row toggled the copy: + after it did not read 1/2")
        ScreenKit.tap(app, at: orderIDPoint(copy))
        minus.tap()
        wait("label == '0/2'", for: readout, "a tap on the order id changed the count: - after it did not read 0/2")
    }

    /// As the web's ItemRow, a tap on a copy's title, detail or empty space checks it in or out, once. A tap on its
    /// order id leaves it alone.
    func testATapAnywhereOnACopyTogglesItOnceButNotOnItsOrderID() throws {
        let app = launch()
        ScreenKit.showEverything(app, then: "Tally")
        try open(app, "Lightning Bolt", firstCopy: Self.boltA)
        app.reveal(element(app, "tally-row:Lightning Bolt"), whole: true)
        let copy = element(app, "tally-copy:\(Self.boltA)")
        let box = element(app, "tally-checkin:\(Self.boltA)")
        XCTAssertTrue(box.label.hasPrefix("Check in"), "the copy did not start unchecked")

        ScreenKit.tap(app, at: titlePoint(copy))
        wait("label BEGINSWITH 'Undo check in'", for: box, "a tap on the copy's title did not check it in")
        ScreenKit.tap(app, at: orderIDPoint(copy))
        // The row's bottom padding, under the order id. Had the order id tap taken the copy out, this would check it in.
        ScreenKit.tap(app, at: CGPoint(x: copy.frame.midX, y: copy.frame.maxY + 6))
        wait("label BEGINSWITH 'Check in'", for: box, "a tap on the row's empty space did not take the copy out, or the order id toggled it")
        // The detail line, the middle of the three, at its right end.
        ScreenKit.tap(app, at: CGPoint(x: copy.frame.maxX - 10, y: copy.frame.midY))
        wait("label BEGINSWITH 'Undo check in'", for: box, "a tap on the copy's detail line did not check it in")
        box.tap()
        wait("label BEGINSWITH 'Check in'", for: box, "a tap on the box did not take the copy out once")
    }

    /// The stepper changes the count and nothing's size: a tap on + moves no row (no-layout-shift-under-pointer).
    func testTheStepperMovesNothing() throws {
        let app = launch()
        try open(app, "Brainstorm", firstCopy: Self.brainstormA)
        let key = Self.brainstormA
        // Scoped to the Tally row, as in testACopyOfTwoHasTheStepper: Packages draws the same stepper identifiers.
        let tallyRow = element(app, "tally-row:Brainstorm")
        func inRow(_ id: String) -> XCUIElement { tallyRow.descendants(matching: .any).matching(identifier: id).firstMatch }
        let copy = inRow("tally-copy:\(key)")
        let plus = inRow("step-plus:\(key)")
        XCTAssertTrue(plus.waitForExistence(timeout: UIWait.hang), "the Brainstorm copy has no + button")
        let before = [copy.frame, plus.frame]
        plus.tap()
        wait("label == '1/2'", for: inRow("got-qty:\(key)"), "+ did not raise the copy to 1/2")
        XCTAssertEqual([copy.frame, plus.frame], before, "a tap on + moved the copy or the button")
    }

    /// A copy of qty 1 keeps its single check-in control and gets no stepper, as on the web.
    func testACopyOfOneHasNoStepper() throws {
        let app = launch()
        try open(app, "Lightning Bolt", firstCopy: Self.boltA)
        // Scoped to the Tally row: an absence read app-wide would also see Packages' elements.
        let tallyRow = element(app, "tally-row:Lightning Bolt")
        func inRow(_ id: String) -> XCUIElement { tallyRow.descendants(matching: .any).matching(identifier: id).firstMatch }
        XCTAssertTrue(inRow("tally-checkin:\(Self.boltA)").waitForExistence(timeout: UIWait.hang), "the check-in control is missing")
        XCTAssertFalse(inRow("step-plus:\(Self.boltA)").exists, "a qty 1 copy must have no + button")
        XCTAssertFalse(inRow("got-qty:\(Self.boltA)").exists, "a qty 1 copy must have no read-out")
    }
}
