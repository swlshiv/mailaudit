// Orphaned UI tests (lane N7, native-build-lanes, orphan-entry-takes-one-input,
// orphaned-mail-never-decides, assign-checks-recorded-cards, undo-removes-only-its-delta).
//
// Red-first. The builder replaces the Orphaned placeholder in native/Manifest/RootView.swift
// with the Orphaned views and makes these pass. These tests run against the placeholder today,
// so each fails on an assertion about an element that is not there.
//
// Contract the tests name (the builder implements all of it). Identifiers:
//   orphaned-record        the "Record an Envelope" button; it opens the composer
//   orphaned-input         the one card-name field of the composer; its value is the typed text
//   suggestion:<name>      one suggestion row per outstanding card, e.g. "suggestion:Urza's Saga"
//   orphaned-save          Save in the composer
//   orphaned-cancel        Cancel in the composer; it closes the composer and keeps the draft
//   envelope:<id>          one card per live envelope in the pile
//   assign:<gk>            the "This One" button of a candidate row, gk = "orderId::seller"
//   exact:<gk>             the "explains all" marker of a candidate; present only on an emphasized one
//   orphaned-tie           the tie line; its label is the line
//   orphaned-undo          the Undo button of the notice an assign leaves
//   orphaned-undo-dismiss  the close button of that notice
//   discard:<id>           the Discard button of an envelope card
//   orphaned-empty         the empty-state text of an empty pile; its label is the line
// Behaviour: assign is one tap (no "Tap Again" ask anywhere). The composer is autofocused. A view
// change keeps the draft, and returns to the composer that was open. A drag on the list hides the
// composer's keys. The Undo notice survives a trip to Packages (web group 14). Every control has a hit
// region of at least 44pt.
//
// Launch argument -ManifestUITestSeed gives the app the shared fixture ledger: no envelopes.
// A and B (A1, B1) hold the same cards, so they tie. D1 holds Urza's Saga alone.
// The empty-state line is the web copy (src/app.jsx), curly apostrophe included.
//
// Every key here is fake. The tests read no Keychain item.

import XCTest

@MainActor
final class OrphanedUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    static let minHit: CGFloat = 44
    static let emptyLine = "Nothing waiting: record a package here when you can\u{2019}t tell who sent it."
    static let tieLine2 = "2 packages fit these cards equally well \u{2014} pick the right one yourself."
    static let a1 = "A1::Alpha Cards", b1 = "B1::Beta Games", d1 = "D1::Delta Cards"
    static let sagaControl = "checkin:D1|0|pUrzasSaga"

    // MARK: helpers

    func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed"]
        app.launch()
        return app
    }

    func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func count(_ app: XCUIApplication, prefix: String) -> Int {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).count
    }

    func tab(_ app: XCUIApplication, _ title: String) -> XCUIElement { app.tabBars.buttons[title] }

    /// The Orphaned tab, and an element only the real view has, so no check below passes on the placeholder.
    func openOrphaned(_ app: XCUIApplication) {
        tab(app, "Orphaned").tap()
        XCTAssertTrue(el(app, "orphaned-record").waitForExistence(timeout: UIWait.hang), "the Orphaned view has no Record control")
    }

    /// Types `typed` into the one input and taps the suggestion named `name` (OrphanedRecordSupport.swift).
    func addCard(_ app: XCUIApplication, typed: String, name: String) { app.addEnvelopeCard(typed: typed, name: name) }

    /// Records one envelope through the UI: open the composer, add each card, Save (OrphanedRecordSupport.swift).
    func record(_ app: XCUIApplication, _ cards: [(typed: String, name: String)]) { app.recordEnvelope(cards) }

    func recordSaga(_ app: XCUIApplication) { record(app, [("urza", "Urza's Saga")]) }

    func recordTie(_ app: XCUIApplication) {
        // Lightning Bolt, Counterspell and Brainstorm x2: A1 and B1 both fit exactly.
        el(app, "orphaned-record").tap()
        addCard(app, typed: "bolt", name: "Lightning Bolt")
        addCard(app, typed: "counter", name: "Counterspell")
        addCard(app, typed: "brain", name: "Brainstorm")
        addCard(app, typed: "brain", name: "Brainstorm")
        el(app, "orphaned-save").tap()
        XCTAssertTrue(el(app, "orphaned-tie").waitForExistence(timeout: UIWait.hang), "a tie of two packages shows the tie line")
    }

    func sagaLabel(_ app: XCUIApplication) -> String {
        tab(app, "Packages").tap()
        // D1 is the fourth card; Packages builds its rows lazily, so an off-screen card has no element until it is scrolled in.
        app.reveal(el(app, Self.sagaControl))
        let control = el(app, Self.sagaControl)
        XCTAssertTrue(control.waitForExistence(timeout: UIWait.hang), "the Packages view has no \(Self.sagaControl)")
        return control.label
    }

    // MARK: empty state

    /// An empty pile shows one sentence, and the Record control.
    func testEmptyStateIsOneSentence() throws {
        let app = launch()
        openOrphaned(app)
        let line = el(app, "orphaned-empty")
        XCTAssertTrue(line.waitForExistence(timeout: UIWait.hang), "the empty pile shows no empty-state line")
        XCTAssertEqual(line.label, Self.emptyLine, "the empty-state line differs from the web copy")
        XCTAssertEqual(line.label.filter { ".!?".contains($0) }.count, 1, "the empty state is one sentence")
        XCTAssertEqual(count(app, prefix: "envelope:"), 0, "the empty pile lists an envelope")
    }

    // MARK: assign

    /// One tap on "This One" checks the card in and leaves an Undo. Nothing asks "Tap Again".
    func testAssignIsOneTapWithUndoAndNoArm() throws {
        let app = launch()
        ScreenKit.showEverything(app, then: "Orphaned")  // Unreceived hides the package once its copy is checked in
        openOrphaned(app)
        recordSaga(app)
        XCTAssertEqual(sagaLabel(app), "Check in Urza's Saga", "anchor: the card starts unchecked")
        tab(app, "Orphaned").tap()
        let assign = el(app, "assign:\(Self.d1)")
        XCTAssertTrue(assign.waitForExistence(timeout: UIWait.hang), "the saga envelope offers its one package")
        XCTAssertTrue(el(app, "exact:\(Self.d1)").exists, "a single perfect fit carries the exact marker")

        assign.tap()

        XCTAssertTrue(el(app, "orphaned-undo").waitForExistence(timeout: UIWait.hang), "one tap leaves an Undo")
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Tap Again")).count, 0,
            "assign asks for a second tap")
        XCTAssertEqual(count(app, prefix: "envelope:"), 0, "the assigned envelope left the pile")
        XCTAssertEqual(sagaLabel(app), "Undo check in Urza's Saga", "the one tap checked the card in")
    }

    /// The Undo survives a trip to Packages, and it takes the card back out and brings the envelope back.
    func testUndoSurvivesATripToPackagesAndRestoresTheEnvelope() throws {
        let app = launch()
        ScreenKit.showEverything(app, then: "Orphaned")  // Unreceived hides the package once its copy is checked in
        openOrphaned(app)
        recordSaga(app)
        let assign = el(app, "assign:\(Self.d1)")
        XCTAssertTrue(assign.waitForExistence(timeout: UIWait.hang), "the saga envelope offers its one package")
        assign.tap()
        XCTAssertTrue(el(app, "orphaned-undo").waitForExistence(timeout: UIWait.hang), "anchor: an Undo after the assign")

        XCTAssertEqual(sagaLabel(app), "Undo check in Urza's Saga", "anchor: the card is checked in")
        tab(app, "Orphaned").tap()
        let undo = el(app, "orphaned-undo")
        XCTAssertTrue(undo.waitForExistence(timeout: UIWait.hang), "the Undo is gone after a trip to Packages")
        undo.tap()

        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "envelope:")).firstMatch
                .waitForExistence(timeout: UIWait.hang), "Undo did not bring the envelope back")
        XCTAssertFalse(el(app, "orphaned-undo").exists, "the notice stays after Undo")
        XCTAssertEqual(sagaLabel(app), "Check in Urza's Saga", "Undo took the card back out")
    }

    // MARK: ties

    /// A and B fit equally. The tie line shows, both rows are offered, neither carries the exact marker or is
    /// selected, the rows are the same size, and nothing is checked in.
    func testATieShowsEveryTiedCandidateTheSameAndChecksNothingIn() throws {
        let app = launch()
        openOrphaned(app)
        recordTie(app)

        XCTAssertEqual(el(app, "orphaned-tie").label, Self.tieLine2, "the tie line differs from the web copy")
        let a = el(app, "assign:\(Self.a1)"), b = el(app, "assign:\(Self.b1)")
        XCTAssertTrue(a.waitForExistence(timeout: UIWait.hang), "A is not offered")
        XCTAssertTrue(b.exists, "B is not offered")
        XCTAssertEqual(count(app, prefix: "exact:"), 0, "a tied candidate carries the exact marker")
        XCTAssertFalse(a.isSelected, "A is preselected")
        XCTAssertFalse(b.isSelected, "B is preselected")
        // Layout rounding gives two equal rows frames that differ by a fraction, so a size is compared to half a point.
        XCTAssertEqual(a.frame.width, b.frame.width, accuracy: 0.5, "the tied rows differ in width")
        XCTAssertEqual(a.frame.height, b.frame.height, accuracy: 0.5, "the tied rows differ in height")
        XCTAssertFalse(el(app, "orphaned-undo").exists, "recording an envelope checked something in")
        // Count before sagaLabel scrolls: the scroll can unmount rows A1 and B1, which would hide a wrong check-in.
        tab(app, "Packages").tap()
        for row in [Self.a1, Self.b1] {
            XCTAssertTrue(el(app, "package-row:\(row)").waitForExistence(timeout: UIWait.hang), "anchor: the \(row) row is not built on Packages")
        }
        XCTAssertEqual(
            app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Undo check in")).count, 0,
            "recording checked a card in")
        XCTAssertEqual(sagaLabel(app), "Check in Urza's Saga", "the card stays unchecked")
    }

    // MARK: drafts

    /// A drag on the list hides the composer's keys, and the draft stays in the input.
    func testDraggingTheListHidesTheComposerKeysAndKeepsTheDraft() throws {
        let app = launch()
        openOrphaned(app)
        app.typeInComposer("Light")

        app.dragToHideKeys()
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: UIWait.hang), "the list drag did not hide the keys")
        XCTAssertEqual(el(app, "orphaned-input").value as? String, "Light", "the drag cleared the draft")
    }

    /// The draft survives a change of view, and the composer that was open comes back on it. The keys hide first, on a
    /// drag of the list, so the tab bar under them can be tapped.
    func testComposerDraftSurvivesAViewChange() throws {
        let app = launch()
        openOrphaned(app)
        app.typeInComposer("Light")

        app.dragToHideKeys()
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: UIWait.hang), "the list drag did not hide the keys")
        tab(app, "Packages").tap()
        // The Filters button sits in the find row on Packages at every count with items, so it shows the tab opened.
        XCTAssertTrue(el(app, "filters-button").waitForExistence(timeout: UIWait.hang), "anchor: the Packages view opened")
        tab(app, "Orphaned").tap()

        let back = el(app, "orphaned-input")
        XCTAssertTrue(back.waitForExistence(timeout: UIWait.hang), "the composer did not come back")
        XCTAssertEqual(back.value as? String, "Light", "the draft was lost on a view change")
    }

    /// Cancel closes the composer and keeps the draft: reopening finds the typed text.
    func testCancelKeepsTheDraft() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        let input = el(app, "orphaned-input")
        XCTAssertTrue(input.waitForExistence(timeout: UIWait.hang), "the composer has no input")
        if !app.keyboards.element.exists { input.tap() }
        input.typeText("Light")

        let cancel = el(app, "orphaned-cancel")
        XCTAssertTrue(cancel.waitForExistence(timeout: UIWait.hang), "the composer has no Cancel")
        cancel.tap()
        XCTAssertFalse(el(app, "orphaned-input").exists, "Cancel left the composer open")

        el(app, "orphaned-record").tap()
        let again = el(app, "orphaned-input")
        XCTAssertTrue(again.waitForExistence(timeout: UIWait.hang), "the composer did not reopen")
        XCTAssertEqual(again.value as? String, "Light", "Cancel threw the draft away")
    }

    // MARK: accessibility and hit regions

    /// The audit runs on a view only the real Orphaned view has: first the composer, then an envelope with a tie.
    /// The empty composer's Save is disabled, and WCAG 1.4.3 exempts inactive components, so a contrast issue on a
    /// disabled element is skipped. So is the ruled contrast flag on Cancel (skipMeasuredContrastFlags) and the system
    /// keyboard's prediction cells (skipKeyboardPredictionCells). Every other issue, and any other enabled element's
    /// contrast, still fails.
    func testAccessibilityAuditOrphanedComposer() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        XCTAssertTrue(el(app, "orphaned-input").waitForExistence(timeout: UIWait.hang), "the composer did not open before the audit")
        continueAfterFailure = true  // the audit reports every issue it finds
        try app.auditSkippingTabBar(ruled: Self.composerAuditSkips)
    }

    /// The one exemption of the empty composer's audit: a contrast issue on a disabled element (WCAG 1.4.3).
    static func inactiveContrast(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        issue.auditType == .contrast && issue.element?.isEnabled == false
    }

    /// What the empty composer's audits skip: a disabled element's contrast, and the ruled Cancel flag.
    static func composerContrastSkips(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        inactiveContrast(issue) || skipMeasuredContrastFlags(issue)
    }

    /// What the two composer audits skip, and no other audit: the contrast skips, and the system keyboard's
    /// prediction cells, which the open composer's keyboard draws (audit-skips-measured-flags).
    static func composerAuditSkips(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        composerContrastSkips(issue) || skipKeyboardPredictionCells(issue)
    }

    /// Waits until the keyboard is on screen and its frame has held still for three reads, 0.2s apart. Returns what
    /// it saw, for the log. The composer autofocuses, so the keyboard slides up on its own after the composer opens.
    /// A keyboard that exists but sits below the window (its frame starts past the bottom edge) is not settled: it is
    /// still sliding up, or it is not drawn at all. The log says which reading it ended on.
    func settleKeyboard(_ app: XCUIApplication) -> String {
        let keyboard = app.keyboards.firstMatch
        let bottom = app.windows.firstMatch.frame.maxY
        let start = Date()
        guard keyboard.waitForExistence(timeout: UIWait.hang) else { return "no keyboard after \(UIWait.hang)s" }
        var last = keyboard.frame, still = 0
        _ = UIWait.until {
            Thread.sleep(forTimeInterval: 0.1)  // time-pinned-ok: one step between looks
            let now = keyboard.frame
            still = now == last && now.maxY <= bottom + 1 ? still + 1 : 0
            last = now
            return still >= 3
        }
        let took = String(format: "%.1f", Date().timeIntervalSince(start))
        return "keyboard frame \(last) in a window \(bottom)pt high, \(last.maxY <= bottom + 1 ? "on screen" : "NOT on screen"), still reads \(still) of 3 after \(took)s"
    }

    /// Probe for an intermittent audit issue on the composer: "Potentially inaccessible text" with no element
    /// (debt `native-orphaned-colours-unbuilt`). This waits for the keyboard to settle first, then audits, and logs
    /// every issue the audit raises (the exempt ones too, except the tab bar's, which print as AUDIT-SKIP lines) with
    /// its type, element and frame, plus the screen's accessibility tree as an attachment. It adds no skip beyond the
    /// ones the empty composer's audit already has. Run it with several iterations (-test-iterations) and read the
    /// PROBE-AUDIT lines of the log: they say whether the keyboard was on screen when the audit ran, and what each
    /// iteration's audit raised. A green run with the keyboard off screen proves nothing about the settle.
    func testAccessibilityAuditOrphanedComposerAfterTheKeyboardSettles() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        XCTAssertTrue(el(app, "orphaned-input").waitForExistence(timeout: UIWait.hang), "the composer did not open before the audit")
        let settled = settleKeyboard(app)
        var seen: [String] = []
        defer {
            let log = (["settle: \(settled)"] + (seen.isEmpty ? ["the audit raised no issue"] : seen)).joined(separator: "\n")
            print("PROBE-AUDIT\n\(log)")
            add(XCTAttachment(string: log + "\n\n" + app.debugDescription))
        }
        continueAfterFailure = true  // the audit reports every issue it finds
        try app.auditSkippingTabBar(ruled: { issue in
            let element = issue.element.map { "id=\($0.identifier) label=\($0.label) frame=\($0.frame)" } ?? "no element"
            seen.append("\(issue.auditType.rawValue) | \(issue.compactDescription) | \(issue.detailedDescription) | \(element)")
            return Self.composerAuditSkips(issue)
        })
    }

    /// The composer's fields keep what VoiceOver and Voice Control read: the card-name field is labelled
    /// "Card name", and both fields expose their placeholder text.
    func testComposerFieldsKeepTheirLabelAndPlaceholder() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        let input = el(app, "orphaned-input"), note = el(app, "orphaned-note")
        XCTAssertTrue(input.waitForExistence(timeout: UIWait.hang), "the composer has no input")
        XCTAssertTrue(note.exists, "the composer has no note field")
        XCTAssertEqual(input.label, "Card name", "the card-name field lost its accessibility label")
        XCTAssertFalse((input.placeholderValue ?? "").isEmpty, "orphaned-input exposes no placeholder")
        XCTAssertFalse((note.placeholderValue ?? "").isEmpty, "orphaned-note exposes no placeholder")
    }

    /// The ready composer: a card is added, so Save is enabled and its contrast is audited like any control.
    /// Only the ruled contrast flag on Cancel is skipped (skipMeasuredContrastFlags), so Save is not exempt.
    func testAccessibilityAuditOrphanedComposerReady() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        addCard(app, typed: "urza", name: "Urza's Saga")
        XCTAssertTrue(el(app, "orphaned-save").isEnabled, "a card is added but Save is still disabled before the audit")
        continueAfterFailure = true  // the audit reports every issue it finds
        try app.auditSkippingTabBar(ruled: skipMeasuredContrastFlags)
    }

    /// With the keys up and a card added, Save lies wholly above the keys' drawn top and a tap can reach it (debt
    /// `orphaned-composer-contrast`: the keyboard covered Save). The keys draw their prediction strip above the keyboard
    /// element's frame, by `DuoHandUITests.keyboardDrawnAbove` (44 pt: strip top y 546, element from y 590 on the iPhone 18
    /// Pro). So the top that counts is the element's minY less that offset, not the element's frame. Measured in the
    /// window's points, no audit involved.
    func testSaveStaysClearOfTheKeyboard() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        addCard(app, typed: "urza", name: "Urza's Saga")
        let settled = settleKeyboard(app)
        let keys = app.keyboards.firstMatch
        XCTAssertTrue(keys.exists, "the keys are not up, so the test proves nothing (\(settled))")
        let screen = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(keys.frame.maxY, screen.maxY,
                                 "the keys are not on screen (keyboard frame \(keys.frame) in a window \(screen)), so the test proves nothing (\(settled))")
        let save = el(app, "orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        let drawnTop = keys.frame.minY - DuoHandUITests.keyboardDrawnAbove
        let f = save.frame
        print("KEYS-UP save \(f) drawnTop \(drawnTop) keyboard \(keys.frame)")
        XCTAssertLessThanOrEqual(f.maxY, drawnTop, "Save \(f) reaches under the keys' drawn top at y \(drawnTop) (keyboard element from y \(keys.frame.minY), \(settled))")
        XCTAssertTrue(save.isHittable, "Save \(f) is not hittable with the keys up (keyboard element \(keys.frame))")
    }

    /// Once the keys drop, the page keeps no room that the keys held. The composer pads its card by the keys' height only
    /// while they are up (`keysRoom`), so a stale room would let the page scroll with the keys down. A list drag hides the
    /// keys but also scrolls the page, so Save's movement from the drop itself is not read here. The room is read by a drag
    /// up the list with the keys down, which must not move Save (no-layout-shift-under-pointer).
    func testSaveStaysPutWithTheKeysDownAndNoRoomIsLeft() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        addCard(app, typed: "urza", name: "Urza's Saga")
        let settled = settleKeyboard(app)
        let keys = app.keyboards.firstMatch
        XCTAssertTrue(keys.exists, "the keys are not up before the drop, so the drop proves nothing (\(settled))")
        let screen = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(keys.frame.maxY, screen.maxY,
                                 "the keys are not on screen before the drop (keyboard frame \(keys.frame) in a window \(screen)), so the drop proves nothing (\(settled))")
        let save = el(app, "orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        app.dragToHideKeys()
        guard keys.waitForNonExistence(timeout: UIWait.hang) else {
            XCTFail("the list drag did not hide the keys (keyboard frame \(keys.frame)), so the drop proves nothing")
            return
        }
        let down = save.settledFrame()
        XCTAssertTrue(save.isHittable, "Save \(down) is not hittable with the keys down")
        app.dragUpTheList()
        let dragged = save.settledFrame()
        print("KEYS-DOWN save down \(down) after drag up \(dragged) delta \(dragged.minY - down.minY)")
        XCTAssertLessThanOrEqual(abs(dragged.minY - down.minY), 1,
                                 "Save moved from y \(down.minY) to y \(dragged.minY) on a drag up with the keys down: the page kept room the keys held")
    }

    /// Save reports its real state to VoiceOver: disabled while the composer holds no card, enabled once it does.
    func testSaveReportsDisabledUntilACardIsAdded() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        let save = el(app, "orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        XCTAssertFalse(save.isEnabled, "the empty composer's Save reports enabled")
        addCard(app, typed: "urza", name: "Urza's Saga")
        XCTAssertTrue(save.isEnabled, "Save still reports disabled after a card was added")
    }

    /// The card name field changes no word as it is typed, and capitalizes each word, as the web's input does. It taps the
    /// keys, because typeText goes past the keyboard's correction and capitals.
    func testCardNameHasNoAutocorrectAndCapitalizesWords() throws {
        let app = launch()
        openOrphaned(app)
        app.typeInComposer("")
        let keys = app.keyboards.keys
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: UIWait.hang), "the keys are not up")
        for letter in "teh l " {
            let low = String(letter), high = low.uppercased()
            let key = letter == " " ? keys["space"] : keys[low].exists ? keys[low] : keys[high]
            XCTAssertTrue(key.waitForExistence(timeout: UIWait.hang), "no key for \(low)")
            key.tap()
        }
        XCTAssertEqual(el(app, "orphaned-input").value as? String, "Teh L ")
    }

    /// A smart quote is no difference from the ledger's straight one, so there is nothing to add as typed.
    func testASmartQuoteOffersNoAddAsTyped() throws {
        let app = launch()
        openOrphaned(app)
        app.typeInComposer("urza\u{2019}s saga")
        XCTAssertTrue(el(app, "suggestion:Urza's Saga").waitForExistence(timeout: UIWait.hang), "anchor: the suggestion shows")
        XCTAssertFalse(el(app, "orphaned-add-typed").exists, "Add as Typed shows beside its own match")
    }

    /// The note is one line: Return adds nothing.
    func testReturnAddsNoLineToTheNote() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        let note = el(app, "orphaned-note")
        XCTAssertTrue(note.waitForExistence(timeout: UIWait.hang), "the composer has no note")
        note.tap()
        note.typeText("Ann\n")
        XCTAssertEqual((note.value as? String)?.lowercased(), "ann", "a trailing Return stayed in the field")
        note.typeText("bob")
        XCTAssertEqual((note.value as? String)?.lowercased(), "annbob")
        // A note long enough to wrap: its Return left the line break on screen.
        note.typeText(" sent a blue bubble mailer with no tracking number on it")
        let wrapped = note.value as? String
        note.typeText("\n")
        XCTAssertEqual(note.value as? String, wrapped, "Return added a line to a wrapped note")
    }

    func testEditingAnEnvelopeSaysSaveChanges() throws {
        let app = launch()
        openOrphaned(app)
        recordSaga(app)
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "orphaned-edit:")).firstMatch.tap()
        let save = el(app, "orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        XCTAssertEqual(save.label, "Save Changes")
    }

    /// Pictures for the design reviewer, at the default text size and at one accessibility size.
    func testComposerDesignShots() throws {
        for (size, tag) in [(nil, "default"), ("UICTContentSizeCategoryAccessibilityXL", "axl")] as [(String?, String)] {
            let app = XCUIApplication()
            app.launchArguments = ["-ManifestUITestSeed"] + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
            app.launch()
            openOrphaned(app)
            app.composerShots { ScreenKit.attach(app, "\(tag)-\($0)", to: self) }
            app.terminate()
        }
    }

    func testAccessibilityAuditOrphanedEnvelopeWithATie() throws {
        let app = launch()
        openOrphaned(app)
        recordTie(app)
        XCTAssertTrue(el(app, "assign:\(Self.a1)").waitForExistence(timeout: UIWait.hang), "the candidates did not show before the audit")
        continueAfterFailure = true  // the audit reports every issue it finds
        try app.auditSkippingTabBar(ruled: skipMeasuredContrastFlags)
    }

    /// Every control the owner taps has a hit region of at least 44pt, and the assign Undo too.
    func testOrphanedControlsHaveA44ptHitRegion() throws {
        let app = launch()
        openOrphaned(app)
        func check(_ id: String) { assertHitRegion(el(app, id), id) }
        check("orphaned-record")
        el(app, "orphaned-record").tap()
        XCTAssertTrue(el(app, "orphaned-save").waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        check("orphaned-save")
        check("orphaned-cancel")
        el(app, "orphaned-cancel").tap()
        recordSaga(app)
        check("assign:\(Self.d1)")
        el(app, "assign:\(Self.d1)").tap()
        XCTAssertTrue(el(app, "orphaned-undo").waitForExistence(timeout: UIWait.hang), "no Undo to measure")
        check("orphaned-undo")
        check("orphaned-undo-dismiss")
    }

    /// The hit region is the whole control, not the label inside it: a .frame after the button style leaves the
    /// tappable area at the label's size. Every control on an envelope card is measured here, and every candidate row.
    /// Edit and Discard must each be one element: the helpers read firstMatch, so a second element with the same id
    /// would pass unseen. The count assertions guard that.
    func testEnvelopeCardControlsHaveA44ptHitRegion() throws {
        let app = launch()
        openOrphaned(app)
        // Lightning Bolt and Urza's Saga: A, B, C and D each explain one card, so four rows and a "show 1 more".
        record(app, [("bolt", "Lightning Bolt"), ("urza", "Urza's Saga")])

        assertHitRegion(app.buttons["Edit"].firstMatch, "Edit")
        assertHitRegion(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "discard:")).firstMatch, "Discard")
        XCTAssertEqual(count(app, prefix: "orphaned-edit:"), 1, "Edit's id is on more than one element")
        XCTAssertEqual(count(app, prefix: "discard:"), 1, "Discard's id is on more than one element")
        assertHitRegion(app.buttons["Show 1 More Candidate"], "show more")
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "assign:"))
        XCTAssertEqual(rows.count, 3, "the card shows three candidate rows before show more")
        for i in 0..<rows.count { assertHitRegion(rows.element(boundBy: i), "assign row \(i)") }

        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "discard:")).firstMatch.tap()
        assertHitRegion(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tap Again to Discard")).firstMatch, "the discard ask")
        assertHitRegion(app.buttons["Cancel"].firstMatch, "the discard ask's Cancel")
    }

    // MARK: photos

    /// The composer offers "Photo of the Label", and a seed with no photos draws no tile or Remove mark in it. The control
    /// is read first, so a missing control fails on its own line and not on the empty counts.
    func testComposerOffersThePhotoControlAndShowsNoTileWithoutPhotos() throws {
        let app = launch()
        openOrphaned(app)
        el(app, "orphaned-record").tap()
        XCTAssertTrue(el(app, "orphaned-input").waitForExistence(timeout: UIWait.hang), "anchor: the composer did not open")
        let add = el(app, "orphaned-photo-add")
        XCTAssertTrue(add.waitForExistence(timeout: UIWait.hang), "the composer has no Photo of the Label control")
        XCTAssertEqual(add.label, "Photo of the Label", "the photo control reads a different label")
        XCTAssertEqual(count(app, prefix: "photo-tile:"), 0, "the composer with no photos shows a photo tile")
        XCTAssertEqual(count(app, prefix: "orphaned-photo-remove:"), 0, "the composer with no photos shows a Remove mark")
    }

    // MARK: tab badge

    /// The Orphaned tab carries the count of live envelopes as a system badge, and none at zero
    /// (phone-nav-is-bottom-bar). The tab is read while another tab is selected, so a selected-state
    /// value cannot stand in for a badge, and the count is 2, so a bare dot cannot pass.
    /// Unmeasured until a build draws one: that XCUI reports a system badge as the tab button's value,
    /// and in what format. The check is "contains" for that reason. The first green run settles it.
    func testTheOrphanedTabBadgeShowsTheLiveEnvelopeCount() throws {
        let app = launch()
        let orphaned = tab(app, "Orphaned")
        XCTAssertTrue(orphaned.waitForExistence(timeout: UIWait.hang), "the tab bar has no Orphaned tab")
        XCTAssertNil(badge(orphaned).rangeOfCharacter(from: .decimalDigits), "an empty pile shows a badge: \(badge(orphaned))")

        openOrphaned(app)
        recordSaga(app)
        recordSaga(app)
        tab(app, "Tally").tap()

        _ = UIWait.until { badge(orphaned).contains("2") }
        XCTAssertTrue(badge(orphaned).contains("2"), "two envelopes in the pile, and the Orphaned tab's value is '\(badge(orphaned))'")
    }

    /// The tab button's value: a system badge's text, empty when there is none.
    func badge(_ tab: XCUIElement) -> String { tab.value as? String ?? "" }
}
