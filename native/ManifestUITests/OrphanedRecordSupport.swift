import XCTest

// The Orphaned composer steps that OrphanedUITests and DuoSpreadUITests share (one home). The shared seed holds no
// envelope, so a test that needs one records it here, through the composer's own controls.

extension XCUIApplication {
    /// Types `typed` into the composer's one input and taps the suggestion named `name`.
    @MainActor func addEnvelopeCard(typed: String, name: String, file: StaticString = #filePath, line: UInt = #line) {
        let input = byID("orphaned-input")
        XCTAssertTrue(input.waitForExistence(timeout: UIWait.hang), "the composer has no input", file: file, line: line)
        if !keyboards.element.exists { input.tap() }
        input.typeText(typed)
        let row = byID("suggestion:\(name)")
        XCTAssertTrue(row.waitForExistence(timeout: UIWait.hang), "typing \(typed) did not suggest \(name)", file: file, line: line)
        row.tap()
    }

    /// Opens the composer, adds each card, taps Save, and waits for the pile to show an envelope.
    /// One page: the envelope card `envelope:<id>`. Two pages (duo-card-in-hand): the list cell `orphaned-cell:<id>`.
    @MainActor func recordEnvelope(_ cards: [(typed: String, name: String)], file: StaticString = #filePath, line: UInt = #line) {
        byID("orphaned-record").tap()
        for card in cards { addEnvelopeCard(typed: card.typed, name: card.name, file: file, line: line) }
        let save = byID("orphaned-save")
        XCTAssertTrue(save.waitForExistence(timeout: UIWait.hang), "the composer has no Save", file: file, line: line)
        save.tap()
        let pile = descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ OR identifier BEGINSWITH %@", "envelope:", "orphaned-cell:")).firstMatch
        XCTAssertTrue(pile.waitForExistence(timeout: UIWait.hang), "Save did not put an envelope in the pile", file: file, line: line)
    }

    /// Opens the composer and types `text` into its one input, with the keys up.
    @MainActor func typeInComposer(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        byID("orphaned-record").tap()
        let input = byID("orphaned-input")
        XCTAssertTrue(input.waitForExistence(timeout: UIWait.hang), "the composer has no input", file: file, line: line)
        if !keyboards.element.exists { input.tap() }
        input.typeText(text)
    }

    /// Drags down from above the keys, so the Orphaned page scrolls and the keys drop away. Card in Hand does the same
    /// (`scrollDismissesKeyboard(.interactively)` in HandScreen.swift). The drag runs from 20 % to 45 % of the window's
    /// height, which is above the keys when they are up.
    @MainActor func dragToHideKeys() {
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// Drags up the list, from 45 % to 20 % of the window's height. With the keys down it scrolls only a page that has room to
    /// scroll, so a frame that moves after it is room the page should not have.
    @MainActor func dragUpTheList() {
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// The composer's keys are up and whole inside the window, settled. Returns the keys' frame, or zero when no keyboard
    /// exists (the assertion has failed then). The keys draw a prediction strip 44 pt above their frame
    /// (DuoHandUITests.keyboardDrawnAbove, duo-fold-and-keyboard), so a Save row is read against that drawn top. A keyboard
    /// that is missing or off the window proves nothing about the space above it, so each of those fails.
    @MainActor func requireComposerKeysUp(file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        let keys = keyboards.firstMatch
        XCTAssertTrue(keys.waitForExistence(timeout: UIWait.hang), "the keys are not up, so the test proves nothing", file: file, line: line)
        guard keys.exists else { return .zero }
        let k = keys.settledFrame()
        let win = window.frame
        XCTAssertGreaterThan(k.height, 200, "the keyboard frame \(k) is too short to be the keys", file: file, line: line)
        XCTAssertLessThanOrEqual(k.maxY, win.maxY + DuoMetrics.tolerance,
                                 "the keyboard frame \(k) ends below the window \(win): the keys are not on screen", file: file, line: line)
        return k
    }
}

extension XCUIApplication {
    /// The composer states the design reviewer reads: an edit, a new one with a smart-quote name typed, and a new one with a
    /// wrapped note. Each is handed to `shot`. A step the screen cannot take is left out, so its picture is missing, not wrong.
    @MainActor func composerShots(shot: (String) -> Void) {
        byID("orphaned-record").tap()
        let input = byID("orphaned-input")
        XCTAssertTrue(input.waitForExistence(timeout: UIWait.hang), "the composer has no input")
        input.typeText("Urza's Saga\n")
        let first = byID("orphaned-save")
        XCTAssertTrue(first.waitForExistence(timeout: UIWait.hang), "the composer has no Save")
        reveal(first)
        first.tap()
        let edit = descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "orphaned-edit:")).firstMatch
        guard edit.waitForExistence(timeout: UIWait.hang) else { return XCTFail("the envelope has no Edit") }
        reveal(edit)
        edit.tap()
        XCTAssertTrue(byID("orphaned-save").waitForExistence(timeout: UIWait.hang), "Edit opened no composer")
        shot("composer-edit")
        byID("orphaned-cancel").tap()
        // At a large size on the closed Duo, closing the composer can leave the record button under the head.
        for _ in 0..<5 where !byID("orphaned-record").isHittable { swipeDown() }
        // At a large size on the closed Duo this tap opens no composer, so the two new-composer pictures are left out.
        byID("orphaned-record").tap()
        let again = byID("orphaned-input")
        guard again.exists else { return }  // the tap returns once the app is idle, so a composer that opens is up
        if !keyboards.element.exists { again.tap() }
        again.typeText("urza\u{2019}s saga")
        let row = byID("suggestion:Urza's Saga")
        XCTAssertTrue(row.waitForExistence(timeout: UIWait.hang), "the typed name suggests nothing")
        shot("composer-new-quote")
        row.tap()
        let note = byID("orphaned-note")
        guard note.exists, note.isHittable else { return }  // the composer is up: its row was just tapped
        note.tap()
        note.typeText("Ann sent a blue bubble mailer with no tracking number on it\n")
        shot("composer-new-note")
    }
}

extension XCUIElement {
    /// The element's frame once it has held for 3 reads, 0.2 s apart. A read never lands in a
    /// scroll or the keys' slide, and the hang bound ends a page that never settles.
    @MainActor func settledFrame() -> CGRect {
        var last = frame, held = 0
        _ = UIWait.until {
            Thread.sleep(forTimeInterval: 0.1)  // time-pinned-ok: one step between looks
            let now = frame
            held = now == last ? held + 1 : 0
            last = now
            return held >= 3
        }
        return last
    }
}
